/**
 * Osmi Lab email queue.
 *
 * A time-driven trigger runs processEmailQueue() every minute. It looks in
 * Firestore for sessions where emailRequested == true, and sends each one's
 * formula email from this script owner's Gmail account to the participantEmail
 * stored on that session.
 *
 * There is deliberately NO doGet() / doPost() and this project is never
 * deployed as a web app: nothing outside Google can call it, and nobody can
 * choose a recipient or content. See README.md for setup.
 *
 * Pure logic (percentages, template, validation, decisions) lives in
 * EmailLogic.js so it can be tested in Node.
 */

const BATCH_SIZE = 10;        // sessions handled per run
const QUERY_LIMIT = 50;       // candidates fetched per run
const TOKEN_CACHE_KEY = 'firestore_access_token';
const SA_PROPERTY = 'FIRESTORE_SA_KEY';

// ── Entry point (run by the 1-minute trigger) ───────────────────────────────────

function processEmailQueue() {
  // Only one run at a time, so the same email can never be sent twice by two
  // overlapping runs.
  const lock = LockService.getScriptLock();
  if (!lock.tryLock(10000)) {
    console.log('Another run is still in progress; skipping this one.');
    return;
  }
  try {
    const token = getFirestoreToken();
    const candidates = queryRequestedSessions(token);
    let handled = 0;

    for (const session of candidates) {
      if (handled >= BATCH_SIZE) break;
      try {
        if (processSession(token, session)) handled++;
      } catch (e) {
        // One bad session must not stop the rest of the batch.
        console.error('Session ' + session.id + ': ' + shortError(e));
      }
    }
    console.log('Run finished. Candidates: ' + candidates.length + ', handled: ' + handled);
  } finally {
    lock.releaseLock();
  }
}

/** Returns true if the session counted against this run's batch. */
function processSession(token, session) {
  const now = Date.now();
  const plan = planSession(session, now);

  if (plan.action === 'skip') {
    console.log('Skip ' + session.id + ': ' + plan.reason);
    return false;
  }
  if (plan.action === 'cleanup' || plan.action === 'fail') {
    patchSession(token, session.id, plan.patch, null);
    console.log((plan.action === 'fail' ? 'Failed ' : 'Cleaned up ') + session.id + ': ' + plan.reason);
    return plan.action === 'fail';
  }

  // action === 'send'. Claim the session first. The updateTime precondition
  // makes this fail if anyone changed the document since we read it (a newer
  // request, a resend, another run), in which case we leave it for next time.
  const attempts = (Number(session.emailAttempts) || 0) + 1;
  const claim = patchSession(token, session.id, {
    emailStatus: 'sending',
    emailSendingAt: timestamp(new Date(now).toISOString()),
    emailAttempts: attempts,
    emailError: '',
  }, session.updateTime);
  if (!claim.ok) {
    console.log('Skip ' + session.id + ': document changed before it could be claimed.');
    return false;
  }

  const formula = pickFormula(session);
  const to = session.participantEmail.trim(); // always the address stored on the session
  const date = formatDateLong(session.date) || formatDateLong(session.timestamp) ||
    formatDateLong(new Date(now).toISOString());

  try {
    GmailApp.sendEmail(to, buildEmailSubject(session.perfumeName),
      buildPlainText({
        participantName: session.participantName, perfumeName: session.perfumeName, formula: formula,
      }), {
        htmlBody: buildEmailHtml({
          participantName: session.participantName, perfumeName: session.perfumeName,
          date: date, formula: formula,
        }),
        name: 'Osmi Lab',
      });
  } catch (e) {
    patchWithRetry(token, session.id, {
      emailStatus: 'error',
      emailError: shortError(e),
      // Keep trying on the next runs until the attempt limit is reached.
      emailRequested: attempts < MAX_ATTEMPTS,
    });
    console.error('Send failed for ' + session.id + ': ' + shortError(e));
    return true;
  }

  patchWithRetry(token, session.id, {
    emailStatus: 'sent',
    emailSent: true,
    emailSentAt: timestamp(new Date().toISOString()),
    emailProcessedRequestId: session.requestId,
    emailRequested: false,
    emailError: '',
  });
  console.log('Sent ' + session.id);
  return true;
}

// ── Firestore access (REST API, service account) ────────────────────────────────

function firestoreBaseUrl() {
  const key = readServiceAccountKey();
  return 'https://firestore.googleapis.com/v1/projects/' +
    encodeURIComponent(key.project_id) + '/databases/(default)/documents';
}

function readServiceAccountKey() {
  const raw = PropertiesService.getScriptProperties().getProperty(SA_PROPERTY);
  if (!raw) {
    throw new Error('Script property ' + SA_PROPERTY + ' is not set. See README step 5.');
  }
  try {
    return JSON.parse(raw);
  } catch (e) {
    throw new Error(SA_PROPERTY + ' is not valid JSON. Paste the whole downloaded key file.');
  }
}

/**
 * Returns a Firestore access token for the service account. Creates a signed
 * JWT, exchanges it at Google's token endpoint, and caches the result until
 * shortly before it expires.
 */
function getFirestoreToken() {
  const cache = CacheService.getScriptCache();
  const cached = cache.get(TOKEN_CACHE_KEY);
  if (cached) return cached;

  const key = readServiceAccountKey();
  const tokenUri = key.token_uri || 'https://oauth2.googleapis.com/token';
  const claims = buildJwtClaims(key.client_email, tokenUri, Math.floor(Date.now() / 1000));
  const unsigned = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' })) + '.' +
    base64Url(JSON.stringify(claims));
  const signature = Utilities.base64EncodeWebSafe(
    Utilities.computeRsaSha256Signature(unsigned, key.private_key)).replace(/=+$/, '');

  const response = UrlFetchApp.fetch(tokenUri, {
    method: 'post',
    payload: {
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: unsigned + '.' + signature,
    },
    muteHttpExceptions: true,
  });
  if (response.getResponseCode() !== 200) {
    // Report Google's reason, never the key or the assertion.
    throw new Error('Token request failed (HTTP ' + response.getResponseCode() + '): ' +
      shortError(response.getContentText()));
  }
  const body = JSON.parse(response.getContentText());
  // Cache for a little less than the token's lifetime.
  cache.put(TOKEN_CACHE_KEY, body.access_token,
    Math.max(60, Math.min(21600, (body.expires_in || 3600) - 300)));
  return body.access_token;
}

function base64Url(text) {
  return Utilities.base64EncodeWebSafe(text, Utilities.Charset.UTF_8).replace(/=+$/, '');
}

/** All sessions with emailRequested == true (a small set: sent ones are cleared). */
function queryRequestedSessions(token) {
  const response = firestoreFetch(token, 'post', firestoreBaseUrl() + ':runQuery', {
    structuredQuery: {
      from: [{ collectionId: 'sessions' }],
      where: {
        fieldFilter: {
          field: { fieldPath: 'emailRequested' },
          op: 'EQUAL',
          value: { booleanValue: true },
        },
      },
      limit: QUERY_LIMIT,
    },
  });
  return JSON.parse(response.getContentText())
    .filter(function (row) { return row.document; })
    .map(function (row) { return decodeDocument(row.document); });
}

/**
 * Updates only the given fields of sessions/{id}. If updateTime is given, the
 * write only succeeds when the document has not changed since that time.
 * Returns { ok: true } or { ok: false, conflict: true } on a precondition miss.
 */
function patchSession(token, id, fields, updateTime) {
  const mask = Object.keys(fields)
    .map(function (f) { return 'updateMask.fieldPaths=' + encodeURIComponent(f); })
    .join('&');
  let url = firestoreBaseUrl() + '/sessions/' + encodeURIComponent(id) + '?' + mask;
  if (updateTime) url += '&currentDocument.updateTime=' + encodeURIComponent(updateTime);

  const response = firestoreFetch(token, 'patch', url, { fields: encodeFields(fields) }, true);
  const code = response.getResponseCode();
  if (code === 200) return { ok: true };
  if (updateTime && (code === 400 || code === 404 || code === 409 || code === 412)) {
    return { ok: false, conflict: true };
  }
  throw new Error('Firestore write failed (HTTP ' + code + '): ' + shortError(response.getContentText()));
}

/** Final status writes matter most (the email is already out), so retry them. */
function patchWithRetry(token, id, fields) {
  let lastError;
  for (let i = 0; i < 3; i++) {
    try {
      patchSession(token, id, fields, null);
      return;
    } catch (e) {
      lastError = e;
      Utilities.sleep(500 * (i + 1));
    }
  }
  console.error('Could not record status for ' + id + ': ' + shortError(lastError));
}

function firestoreFetch(token, method, url, payload, allowErrorResponse) {
  let response;
  for (let i = 0; i < 3; i++) {
    response = UrlFetchApp.fetch(url, {
      method: method,
      contentType: 'application/json',
      headers: { Authorization: 'Bearer ' + token },
      payload: JSON.stringify(payload),
      muteHttpExceptions: true,
    });
    const code = response.getResponseCode();
    if (code !== 429 && code < 500) break;
    Utilities.sleep(1000 * (i + 1)); // brief back-off on throttling / server errors
  }
  if (!allowErrorResponse && response.getResponseCode() >= 300) {
    throw new Error('Firestore request failed (HTTP ' + response.getResponseCode() + '): ' +
      shortError(response.getContentText()));
  }
  return response;
}

// ── Setup helpers (run by hand from the editor, see README) ────────────────────

/** Safe check: confirms the key works and shows what the queue would do. Sends nothing. */
function checkSetup() {
  const token = getFirestoreToken();
  console.log('Service account key OK, Firestore token obtained.');
  const sessions = queryRequestedSessions(token);
  console.log('Sessions waiting for email: ' + sessions.length);
  const now = Date.now();
  sessions.forEach(function (s) {
    const plan = planSession(s, now);
    console.log(s.id + ' (' + (s.participantName || 'no name') + '): would ' + plan.action +
      ' (' + plan.reason + ')');
  });
}

/** Creates the every-minute trigger (and removes duplicates). Run once. */
function installTrigger() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'processEmailQueue') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('processEmailQueue').timeBased().everyMinutes(1).create();
  console.log('Trigger installed: processEmailQueue every 1 minute.');
}
