/**
 * Pure logic for the Osmi Lab email queue: no Apps Script services in here, so
 * it can be unit-tested in Node (see test/email_logic.test.js). Code.gs holds
 * everything that talks to Google services.
 *
 * Ported from the Flutter app:
 *   dilutionOf / dilutionLabel   <- lib/models/session_data.dart
 *   effective-gram percentages   <- SessionProvider.percentageOf
 *   buildEmailHtml               <- lib/utils/email_template.dart
 */

// ── Dilutions (mirror of kMaterialDilutions in session_data.dart) ───────────────
const MATERIAL_DILUTIONS = {
  'Bergamot EO': 0.10,
  'Methyl Anthranilate': 0.10,
  'Safraleine': 0.01,
  'Phenyl Ethyl Alcohol': 0.10,
  'Cedramber': 0.10,
  'Iso E Super': 0.10,
  'Habanolide': 0.10,
  'Bacdanol': 0.10,
  'Coumarin': 0.10,
  // Retired from the kit but kept: older sessions contain these (default would be 10%).
  'Labdanum Abs': 0.05,
  'Vanillin': 0.10,
  'Castoreum': 0.01,
  'Cassis Base 435B': 0.01,
  'Gamma Octalactone': 0.10,
  'Stemone': 0.01,
  'Cedarwood Texas EO': 0.10,
  'Ambroxan': 0.10,
  'Patchouli EO': 0.10,
};

/** Fraction of pure material in 1 g of the solution used for [material]. */
function dilutionOf(material) {
  // hasOwnProperty: a custom material called e.g. "constructor" must not hit
  // Object.prototype.
  if (Object.prototype.hasOwnProperty.call(MATERIAL_DILUTIONS, material)) {
    return MATERIAL_DILUTIONS[material];
  }
  // Custom material with a percentage in its name, e.g. "Rose Abs 5%" -> 0.05
  const m = /(\d+(?:[.,]\d+)?)\s*%/.exec(material);
  if (m) {
    const pct = parseFloat(m[1].replace(',', '.'));
    if (pct > 0 && pct <= 100) return pct / 100;
  }
  return 0.10;
}

/** Same rule as dilutionLabel() in Dart (including its float quirks). */
function dilutionLabel(material) {
  const pct = dilutionOf(material) * 100;
  return (pct % 1 === 0 ? pct.toFixed(0) : pct.toFixed(1)) + '%';
}

/**
 * Turns a {material: grams} map into display rows sorted by dilution-adjusted
 * percentage (highest first). Non-positive or non-numeric amounts are ignored.
 */
function computeFormula(formula) {
  const entries = Object.entries(formula || {})
    .map(([name, g]) => [name, Number(g)])
    .filter(([, g]) => Number.isFinite(g) && g > 0);

  let totalEffective = 0;
  let totalGrams = 0;
  const rows = entries.map(([name, grams]) => {
    const effective = grams * dilutionOf(name);
    totalEffective += effective;
    totalGrams += grams;
    return { name, grams, effective, pct: 0, dilution: dilutionLabel(name) };
  });
  for (const row of rows) {
    row.pct = totalEffective === 0 ? 0 : (row.effective / totalEffective) * 100;
  }
  rows.sort((a, b) => b.pct - a.pct); // stable in V8 and Node
  return { rows, totalGrams, totalEffective };
}

// ── Validation ──────────────────────────────────────────────────────────────────

/** Plausible single email address: one @, a dotted domain, no spaces, no
 *  characters that could add headers or extra recipients. */
function isPlausibleEmail(value) {
  if (typeof value !== 'string') return false;
  const s = value.trim();
  if (s.length < 6 || s.length > 254) return false;
  if (/[\s,;<>()[\]\\":]/.test(s)) return false;
  const parts = s.split('@');
  if (parts.length !== 2) return false;
  const [local, domain] = parts;
  if (!local || local.length > 64 || local.startsWith('.') || local.endsWith('.')) {
    return false;
  }
  if (local.includes('..') || domain.includes('..')) return false;
  if (!/^[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(domain)) return false;
  if (domain.startsWith('-') || domain.startsWith('.') || domain.endsWith('-')) {
    return false;
  }
  return true;
}

function escapeHtml(text) {
  return String(text == null ? '' : text)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

/** Short, secret-free error text for the emailError field. */
function shortError(err) {
  let msg = String((err && err.message) || err || 'Unknown error');
  msg = msg.replace(/\s+/g, ' ');
  msg = msg.replace(/Bearer\s+\S+/gi, 'Bearer [redacted]');
  msg = msg.replace(/[A-Za-z0-9_\-]{30,}/g, '[redacted]');
  return msg.length > 140 ? msg.slice(0, 137) + '...' : msg;
}

// ── Dates ───────────────────────────────────────────────────────────────────────

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'];

/** "2026-04-12" or an ISO timestamp -> "12 April 2026". Empty if unparseable. */
function formatDateLong(value) {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(value || ''));
  if (!m) return '';
  const month = Number(m[2]);
  if (month < 1 || month > 12) return '';
  return Number(m[3]) + ' ' + MONTHS[month - 1] + ' ' + m[1];
}

// ── Email content ───────────────────────────────────────────────────────────────

function displayNameOf(perfumeName) {
  return perfumeName && String(perfumeName).trim() ? String(perfumeName) : 'My Perfume';
}

function buildEmailSubject(perfumeName) {
  return '✦ Osmi Lab — ' + displayNameOf(perfumeName) + ' ✦';
}

/** Plain-text alternative shown by clients that do not render HTML. */
function buildPlainText({ participantName, perfumeName, formula }) {
  const { rows, totalGrams } = computeFormula(formula);
  const lines = [
    'Dear ' + (participantName || 'there') + ',',
    '',
    'Thank you for joining us at Osmi Lab. Here is the formula you created for',
    displayNameOf(perfumeName) + ':',
    '',
  ];
  for (const r of rows) {
    lines.push('  ' + r.name + ' (' + r.dilution + '): ' + r.grams.toFixed(2) +
      ' g, ' + r.pct.toFixed(1) + '%');
  }
  lines.push('  Total: ' + totalGrams.toFixed(2) + ' g');
  lines.push('', 'Want more of your perfume? Just reply to this email.',
    '', 'Osmi Lab', 'osmilabworkshop@gmail.com');
  return lines.join('\n');
}

/**
 * Full inline-CSS HTML email, ported from buildEmailHtml in email_template.dart
 * using dilution-adjusted percentages. Unlike the Dart version, participant and
 * perfume names are HTML-escaped.
 */
function buildEmailHtml({ participantName, perfumeName, date, formula }) {
  const { rows, totalGrams } = computeFormula(formula);
  const displayName = escapeHtml(displayNameOf(perfumeName));
  const who = escapeHtml(participantName);
  const when = escapeHtml(date);

  const rowsHtml = rows.map((r) => `
      <tr>
        <td style="
          padding: 10px 16px;
          font-family: Georgia, 'Times New Roman', serif;
          font-size: 14px;
          color: #2C2C2C;
          border-bottom: 1px solid #F0EBE1;
        ">
          ${escapeHtml(r.name)}
          ${r.dilution ? `<span style="
            display: inline-block;
            margin-left: 7px;
            font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
            font-size: 10px;
            font-weight: 700;
            color: #8A7E72;
            background: #F0EBE1;
            border-radius: 4px;
            padding: 1px 5px;
            letter-spacing: 0.3px;
            vertical-align: middle;
          ">${r.dilution}</span>` : ''}
        </td>
        <td style="
          padding: 10px 16px;
          font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
          font-size: 13px;
          color: #8A7E72;
          text-align: right;
          border-bottom: 1px solid #F0EBE1;
        ">
          ${r.grams.toFixed(2)}g
        </td>
        <td style="
          padding: 10px 16px;
          font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
          font-size: 14px;
          font-weight: 700;
          color: #C9963A;
          text-align: right;
          border-bottom: 1px solid #F0EBE1;
        ">
          ${r.pct.toFixed(1)}%
        </td>
      </tr>
`).join('');

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Your Osmi Lab Formula — ${displayName}</title>
</head>
<body style="
  margin: 0;
  padding: 0;
  background-color: #F5F0E8;
  font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
  -webkit-font-smoothing: antialiased;
">
  <!-- Outer wrapper -->
  <table width="100%" cellpadding="0" cellspacing="0" border="0"
         style="background-color: #F5F0E8; padding: 40px 0;">
    <tr>
      <td align="center">

        <!-- Card container -->
        <table width="600" cellpadding="0" cellspacing="0" border="0"
               style="
                 max-width: 600px;
                 width: 100%;
                 background-color: #FFFFFF;
                 border-radius: 16px;
                 overflow: hidden;
                 box-shadow: 0 4px 24px rgba(0,0,0,0.10);
               ">

          <!-- ── DARK HEADER ── -->
          <tr>
            <td style="
              background-color: #1E1C18;
              padding: 40px 48px 36px;
              text-align: center;
            ">
              <!-- Gold star ornament -->
              <div style="
                font-size: 22px;
                color: #C9963A;
                letter-spacing: 12px;
                margin-bottom: 12px;
              ">✦ ✦ ✦</div>

              <!-- Brand name -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 13px;
                color: #C9963A;
                letter-spacing: 5px;
                text-transform: uppercase;
                margin-bottom: 6px;
              ">Osmi Lab</div>

              <!-- Tagline -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 11px;
                color: #8A7E72;
                letter-spacing: 3px;
                text-transform: uppercase;
              ">Essence &amp; Workshops</div>

              <!-- Gold divider -->
              <div style="
                width: 60px;
                height: 1px;
                background-color: #C9963A;
                margin: 20px auto 0;
                opacity: 0.6;
              "></div>
            </td>
          </tr>

          <!-- ── PERFUME NAME SECTION ── -->
          <tr>
            <td style="
              background-color: #1E1C18;
              padding: 0 48px 44px;
              text-align: center;
            ">
              <!-- Perfume name -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 36px;
                font-weight: normal;
                color: #C9963A;
                letter-spacing: 1px;
                line-height: 1.2;
                margin-bottom: 10px;
              ">${displayName}</div>

              <!-- By participant -->
              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 15px;
                color: #A89880;
                font-style: italic;
                margin-bottom: 4px;
              ">by ${who}</div>

              <!-- Date -->
              <div style="
                font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                font-size: 11px;
                color: #6B6055;
                letter-spacing: 1px;
              ">${when}</div>
            </td>
          </tr>

          <!-- ── WHITE BODY ── -->
          <!-- Greeting -->
          <tr>
            <td style="padding: 40px 48px 0;">
              <p style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 16px;
                color: #2C2C2C;
                line-height: 1.7;
                margin: 0 0 16px;
              ">Dear ${who},</p>
              <p style="
                font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                font-size: 14px;
                color: #6B6055;
                line-height: 1.8;
                margin: 0;
              ">
                Thank you for joining us at Osmi Lab. It was a pleasure sharing the
                world of scent with you. Below you'll find the formula you created —
                your very own signature scent.
              </p>
            </td>
          </tr>

          <!-- ── FORMULA CARD ── -->
          <tr>
            <td style="padding: 32px 48px 0;">

              <!-- Card -->
              <table width="100%" cellpadding="0" cellspacing="0" border="0"
                     style="
                       background-color: #FAFAF8;
                       border-radius: 12px;
                       border: 1px solid #EDE8DC;
                       overflow: hidden;
                     ">

                <!-- Card header -->
                <tr>
                  <td colspan="3" style="
                    padding: 16px 16px 12px;
                    border-bottom: 2px solid #EDE8DC;
                  ">
                    <span style="
                      font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                      font-size: 10px;
                      font-weight: 700;
                      color: #8A7E72;
                      letter-spacing: 2px;
                      text-transform: uppercase;
                    ">Your Formula</span>
                  </td>
                </tr>

                <!-- Column headers -->
                <tr style="background-color: #F5F0E8;">
                  <td style="
                    padding: 8px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 9px;
                    font-weight: 700;
                    color: #8A7E72;
                    letter-spacing: 2px;
                    text-transform: uppercase;
                  ">Material</td>
                  <td style="
                    padding: 8px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 9px;
                    font-weight: 700;
                    color: #8A7E72;
                    letter-spacing: 2px;
                    text-transform: uppercase;
                    text-align: right;
                  ">Grams</td>
                  <td style="
                    padding: 8px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 9px;
                    font-weight: 700;
                    color: #8A7E72;
                    letter-spacing: 2px;
                    text-transform: uppercase;
                    text-align: right;
                  ">%</td>
                </tr>

                <!-- Formula rows -->
                ${rowsHtml}

                <!-- Total row -->
                <tr style="background-color: #F5F0E8;">
                  <td style="
                    padding: 12px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 13px;
                    font-weight: 700;
                    color: #2C2C2C;
                  ">Total</td>
                  <td style="
                    padding: 12px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 13px;
                    font-weight: 700;
                    color: #2C2C2C;
                    text-align: right;
                  ">
                    ${totalGrams.toFixed(2)}g
                  </td>
                  <td style="
                    padding: 12px 16px;
                    font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                    font-size: 14px;
                    font-weight: 700;
                    color: #C9963A;
                    text-align: right;
                  ">100%</td>
                </tr>

              </table>
            </td>
          </tr>

          <!-- ── REORDER SECTION ── -->
          <tr>
            <td style="padding: 32px 48px 0;">
              <table width="100%" cellpadding="0" cellspacing="0" border="0"
                     style="
                       background-color: #FBF8F2;
                       border-radius: 12px;
                       border: 1px solid #EDE8DC;
                       padding: 24px;
                     ">
                <tr>
                  <td style="padding: 24px;">
                    <div style="
                      font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                      font-size: 10px;
                      font-weight: 700;
                      color: #C9963A;
                      letter-spacing: 2px;
                      text-transform: uppercase;
                      margin-bottom: 10px;
                    ">Want more of your perfume?</div>
                    <p style="
                      font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                      font-size: 13px;
                      color: #6B6055;
                      line-height: 1.7;
                      margin: 0;
                    ">
                      If you'd like to order more of <strong style="color: #2C2C2C;">${displayName}</strong>,
                      simply reply to this email and we'll be happy to discuss
                      quantities and pricing for you.
                    </p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>

          <!-- ── FOOTER ── -->
          <tr>
            <td style="
              padding: 40px 48px 48px;
              text-align: center;
            ">
              <!-- Divider -->
              <div style="
                width: 60px;
                height: 1px;
                background-color: #C9963A;
                margin: 0 auto 24px;
                opacity: 0.4;
              "></div>

              <div style="
                font-family: Georgia, 'Times New Roman', serif;
                font-size: 13px;
                color: #8A7E72;
                letter-spacing: 3px;
                text-transform: uppercase;
                margin-bottom: 6px;
              ">Osmi Lab</div>

              <div style="
                font-family: 'Helvetica Neue', Helvetica, Arial, sans-serif;
                font-size: 12px;
                color: #A89880;
                margin-bottom: 4px;
              ">osmilabworkshop@gmail.com</div>

              <div style="
                font-size: 18px;
                color: #C9963A;
                letter-spacing: 8px;
                margin-top: 16px;
                opacity: 0.5;
              ">✦</div>
            </td>
          </tr>

        </table>
        <!-- /Card container -->

      </td>
    </tr>
  </table>
</body>
</html>`;
}

// ── Which formula to send ───────────────────────────────────────────────────────

function nonEmptyMap(m) {
  return m && typeof m === 'object' && Object.keys(m).length > 0 ? m : null;
}

/** formulaGrams (final) if present, else masterFormula. */
function pickFormula(session) {
  return nonEmptyMap(session.formulaGrams) || nonEmptyMap(session.masterFormula) || {};
}

// ── Queue decisions ─────────────────────────────────────────────────────────────

const MAX_ATTEMPTS = 5;
const STALE_SENDING_MS = 10 * 60 * 1000;

/**
 * Decides what to do with one session that has emailRequested == true.
 * Returns { action, reason, patch? } where action is one of:
 *   'send'    - go ahead and send (caller claims the session first)
 *   'skip'    - leave it alone
 *   'cleanup' - nothing to send, just clear emailRequested
 *   'fail'    - permanent problem: write `patch`, do not retry
 * The recipient is always session.participantEmail.
 */
function planSession(session, nowMs) {
  const attempts = Number(session.emailAttempts) || 0;
  const status = session.emailStatus || '';
  const requestId = session.requestId || '';

  if (session.emailRequested !== true) return { action: 'skip', reason: 'not requested' };

  if (!requestId) {
    return fail('Missing request id', attempts, false);
  }
  if (session.emailProcessedRequestId === requestId || status === 'sent') {
    return { action: 'cleanup', reason: 'already sent',
      patch: { emailRequested: false } };
  }
  if (attempts >= MAX_ATTEMPTS) return { action: 'skip', reason: 'max attempts reached' };

  if (status === 'sending') {
    const since = Date.parse(session.emailSendingAt || '');
    if (Number.isFinite(since) && nowMs - since < STALE_SENDING_MS) {
      return { action: 'skip', reason: 'send in progress' };
    }
    // A run died after claiming this session: we cannot know whether the email
    // went out, so never auto-resend. Ask a human to press resend.
    return {
      action: 'fail', reason: 'interrupted',
      patch: { emailStatus: 'error', emailRequested: false,
        emailError: 'Interrupted while sending. Please resend.' },
    };
  }

  if (!isPlausibleEmail(session.participantEmail)) {
    return fail('Invalid email address', attempts, true);
  }
  if (computeFormula(pickFormula(session)).rows.length === 0) {
    return fail('No formula to send', attempts, true);
  }
  return { action: 'send', reason: 'ok' };
}

function fail(message, attempts, countAttempt) {
  return {
    action: 'fail', reason: message,
    patch: {
      emailStatus: 'error', emailError: message, emailRequested: false,
      emailAttempts: countAttempt ? attempts + 1 : attempts,
    },
  };
}

// ── Firestore REST encoding ─────────────────────────────────────────────────────

function decodeValue(v) {
  if (v == null) return null;
  if ('stringValue' in v) return v.stringValue;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('doubleValue' in v) return Number(v.doubleValue);
  if ('booleanValue' in v) return v.booleanValue;
  if ('timestampValue' in v) return v.timestampValue;
  if ('nullValue' in v) return null;
  if ('mapValue' in v) return decodeFields(v.mapValue.fields || {});
  if ('arrayValue' in v) return (v.arrayValue.values || []).map(decodeValue);
  return null;
}

function decodeFields(fields) {
  const out = {};
  for (const k of Object.keys(fields || {})) out[k] = decodeValue(fields[k]);
  return out;
}

/** Firestore REST document -> plain object with id and updateTime. */
function decodeDocument(doc) {
  const name = doc.name || '';
  return Object.assign(decodeFields(doc.fields || {}), {
    id: name.slice(name.lastIndexOf('/') + 1),
    updateTime: doc.updateTime || '',
  });
}

/** Wrap an ISO string so encodeFields writes it as a Firestore timestamp. */
function timestamp(iso) {
  return { timestampValue: iso };
}

function encodeValue(x) {
  if (x === null || x === undefined) return { nullValue: null };
  if (typeof x === 'object' && 'timestampValue' in x) return x;
  if (typeof x === 'boolean') return { booleanValue: x };
  if (typeof x === 'number') {
    return Number.isInteger(x) ? { integerValue: String(x) } : { doubleValue: x };
  }
  return { stringValue: String(x) };
}

function encodeFields(obj) {
  const fields = {};
  for (const k of Object.keys(obj)) fields[k] = encodeValue(obj[k]);
  return fields;
}

// ── Service-account JWT claims ──────────────────────────────────────────────────

function buildJwtClaims(clientEmail, tokenUri, nowSeconds) {
  return {
    iss: clientEmail,
    scope: 'https://www.googleapis.com/auth/datastore',
    aud: tokenUri || 'https://oauth2.googleapis.com/token',
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  };
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = {
    MATERIAL_DILUTIONS, MAX_ATTEMPTS, STALE_SENDING_MS,
    dilutionOf, dilutionLabel, computeFormula, isPlausibleEmail, escapeHtml,
    shortError, formatDateLong, buildEmailSubject, buildPlainText, buildEmailHtml,
    pickFormula, planSession, decodeValue, decodeFields, decodeDocument,
    timestamp, encodeValue, encodeFields, buildJwtClaims, displayNameOf,
  };
}
