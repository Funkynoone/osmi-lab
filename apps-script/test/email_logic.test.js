'use strict';
// Run with:  cd apps_script && node --test
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const L = require('../EmailLogic.js');
const golden = require('./dart_golden.json');

const normalize = (html) =>
  html.replace(/\s+/g, ' ').replace(/> </g, '><').trim();

// ── Parity with the Dart app (golden file written by test/email_parity_test.dart) ──

test('parity: dilution-adjusted percentages equal Dart exactly (bit for bit)', () => {
  const { rows } = L.computeFormula(golden.input.formula);
  assert.equal(rows.length, Object.keys(golden.percentagesExact).length);
  for (const row of rows) {
    assert.equal(row.pct, golden.percentagesExact[row.name], `pct for ${row.name}`);
  }
});

test('parity: dilution factors and labels equal Dart', () => {
  for (const name of Object.keys(golden.input.formula)) {
    assert.equal(L.dilutionOf(name), golden.dilutions[name], `dilution ${name}`);
    assert.equal(L.dilutionLabel(name), golden.dilutionLabels[name], `label ${name}`);
  }
});

test('parity: row order and total grams equal Dart', () => {
  const { rows, totalGrams } = L.computeFormula(golden.input.formula);
  assert.deepEqual(rows.map((r) => r.name), golden.rowOrder);
  assert.equal(totalGrams, golden.totalGrams);
});

test('parity: subject line equals the Dart sender', () => {
  assert.equal(L.buildEmailSubject(golden.input.perfumeName), golden.subject);
});

test('parity: whole email HTML equals Dart output (whitespace-normalised)', () => {
  const html = L.buildEmailHtml(golden.input);
  assert.equal(normalize(html), golden.htmlNormalized);
});

test('parity: numbers shown in the email are the ones Dart shows', () => {
  const html = L.buildEmailHtml(golden.input);
  assert.match(html, /0\.13g/); // 0.125 g rounds half up in both languages
  assert.match(html, /7\.0%<\/span>/); // existing Dart label quirk, mirrored on purpose
});

// ── Dilution parsing ──────────────────────────────────────────────────────────

test('dilutionOf: kit materials and defaults', () => {
  assert.equal(L.dilutionOf('Safraleine'), 0.01);
  assert.equal(L.dilutionOf('Labdanum Abs'), 0.05);
  assert.equal(L.dilutionOf('Bergamot EO'), 0.1);
  assert.equal(L.dilutionOf('Something New'), 0.1);
});

test('dilutionOf: percentage parsed from custom names', () => {
  assert.equal(L.dilutionOf('Rose Abs 5%'), 0.05);
  assert.equal(L.dilutionOf('Rose Abs 5 %'), 0.05);
  assert.equal(L.dilutionOf('Oud 2,5%'), 0.025);
  assert.equal(L.dilutionOf('Oud 2.5%'), 0.025);
  assert.equal(L.dilutionOf('Pure 100%'), 1);
});

test('dilutionOf: out-of-range percentages fall back to 10%', () => {
  assert.equal(L.dilutionOf('Zero 0%'), 0.1);
  assert.equal(L.dilutionOf('Huge 150%'), 0.1);
});

test('dilutionOf: names that collide with Object.prototype are safe', () => {
  for (const name of ['constructor', 'toString', '__proto__', 'hasOwnProperty']) {
    assert.equal(L.dilutionOf(name), 0.1, name);
  }
});

// ── Formula maths ─────────────────────────────────────────────────────────────

test('computeFormula: percentages add up to 100 and sort high to low', () => {
  const { rows } = L.computeFormula({ 'Bergamot EO': 2, Safraleine: 1, 'Labdanum Abs': 1 });
  const sum = rows.reduce((a, r) => a + r.pct, 0);
  assert.ok(Math.abs(sum - 100) < 1e-9);
  assert.deepEqual(rows.map((r) => r.name), ['Bergamot EO', 'Labdanum Abs', 'Safraleine']);
});

test('computeFormula: dilution matters (1 g of a 1% material is not 1 g of a 10% one)', () => {
  const { rows } = L.computeFormula({ 'Bergamot EO': 1, Safraleine: 1 });
  assert.ok(Math.abs(rows[0].pct - (0.1 / 0.11) * 100) < 1e-9);
});

test('computeFormula: ignores zero, negative and non-numeric amounts', () => {
  const { rows, totalGrams } = L.computeFormula({ A: 1, B: 0, C: -2, D: 'x', E: null, F: '2' });
  assert.deepEqual(rows.map((r) => r.name).sort(), ['A', 'F']);
  assert.equal(totalGrams, 3);
});

test('computeFormula: equal percentages keep input order (stable)', () => {
  const { rows } = L.computeFormula({ B: 1, A: 1, C: 1 });
  assert.deepEqual(rows.map((r) => r.name), ['B', 'A', 'C']);
});

test('computeFormula: empty or missing formula gives no rows', () => {
  assert.equal(L.computeFormula({}).rows.length, 0);
  assert.equal(L.computeFormula(undefined).rows.length, 0);
});

test('pickFormula: formulaGrams wins, masterFormula is the fallback', () => {
  assert.deepEqual(L.pickFormula({ formulaGrams: { A: 1 }, masterFormula: { B: 2 } }), { A: 1 });
  assert.deepEqual(L.pickFormula({ formulaGrams: {}, masterFormula: { B: 2 } }), { B: 2 });
  assert.deepEqual(L.pickFormula({ masterFormula: { B: 2 } }), { B: 2 });
  assert.deepEqual(L.pickFormula({}), {});
});

// ── Validation and escaping ───────────────────────────────────────────────────

test('isPlausibleEmail: accepts normal addresses', () => {
  for (const ok of ['a@b.com', 'maya.jansen+osmi@gmail.com', 'x_y@sub.domain.nl', '  a@b.co  ']) {
    assert.equal(L.isPlausibleEmail(ok), true, ok);
  }
});

test('isPlausibleEmail: rejects junk and header-injection attempts', () => {
  const bad = [
    '', 'plain', 'a@b', 'a@@b.com', '@b.com', 'a@.com', 'a@b..com', '.a@b.com',
    'a b@c.com', 'a@b.com, c@d.com', 'a@b.com;c@d.com', '<a@b.com>',
    'a@b.com\nBcc: x@y.com', 'a@b.com\r\nSubject: hi', '"a"@b.com',
    'a@-b.com', 'a@b.c', 'a@b.com>', null, undefined, 42,
  ];
  for (const x of bad) assert.equal(L.isPlausibleEmail(x), false, JSON.stringify(x));
});

test('escapeHtml and names: markup in names cannot reach the email', () => {
  const html = L.buildEmailHtml({
    participantName: '<script>alert(1)</script>',
    perfumeName: 'A "quoted" & <b>bold</b>',
    date: '1 May 2026',
    formula: { 'Bergamot EO': 1 },
  });
  assert.ok(!html.includes('<script>'));
  assert.ok(!html.includes('<b>bold</b>'));
  assert.ok(html.includes('&lt;script&gt;'));
  assert.ok(html.includes('A &quot;quoted&quot; &amp; &lt;b&gt;bold&lt;/b&gt;'));
});

test('empty perfume name falls back to "My Perfume"', () => {
  assert.equal(L.buildEmailSubject(''), '✦ Osmi Lab — My Perfume ✦');
  assert.equal(L.buildEmailSubject('   '), '✦ Osmi Lab — My Perfume ✦');
});

test('formatDateLong', () => {
  assert.equal(L.formatDateLong('2026-04-12'), '12 April 2026');
  assert.equal(L.formatDateLong('2026-01-05T10:20:30Z'), '5 January 2026');
  assert.equal(L.formatDateLong(''), '');
  assert.equal(L.formatDateLong('not a date'), '');
  assert.equal(L.formatDateLong('2026-13-01'), '');
});

test('shortError: short, one line, and free of secrets', () => {
  const token = 'ya29.' + 'A'.repeat(60);
  const msg = L.shortError(new Error(`bad\nthing Bearer ${token} here ${'x'.repeat(300)}`));
  assert.ok(msg.length <= 140);
  assert.ok(!msg.includes('\n'));
  assert.ok(!msg.includes(token));
  assert.match(msg, /redacted/);
  assert.equal(L.shortError(undefined), 'Unknown error');
});

test('plain-text alternative lists every material', () => {
  const text = L.buildPlainText({
    participantName: 'Maya', perfumeName: 'Golden Hour', formula: { 'Bergamot EO': 2 },
  });
  assert.match(text, /Dear Maya,/);
  assert.match(text, /Bergamot EO \(10%\): 2\.00 g, 100\.0%/);
  assert.match(text, /Total: 2\.00 g/);
});

// ── Queue decisions ───────────────────────────────────────────────────────────

const NOW = Date.parse('2026-05-01T12:00:00Z');
const base = () => ({
  id: 's1', participantName: 'Maya', perfumeName: 'Golden Hour',
  participantEmail: 'maya@example.com', emailRequested: true, requestId: 'req-1',
  emailStatus: 'queued', emailAttempts: 0, masterFormula: { 'Bergamot EO': 2 },
});
const plan = (over) => L.planSession({ ...base(), ...over }, NOW);

test('planSession: a valid request is sent', () => {
  assert.equal(plan({}).action, 'send');
  assert.equal(plan({ masterFormula: undefined, formulaGrams: { A: 1 } }).action, 'send');
});

test('planSession: not requested -> skip', () => {
  assert.equal(plan({ emailRequested: false }).action, 'skip');
  assert.equal(plan({ emailRequested: undefined }).action, 'skip');
});

test('planSession: a request is only processed once (requestId already done)', () => {
  const p = plan({ emailProcessedRequestId: 'req-1' });
  assert.equal(p.action, 'cleanup');
  assert.deepEqual(p.patch, { emailRequested: false });
  assert.equal(plan({ emailStatus: 'sent' }).action, 'cleanup');
});

test('planSession: a NEW requestId after a sent one is processed again', () => {
  assert.equal(plan({ emailProcessedRequestId: 'req-0', emailStatus: 'queued' }).action, 'send');
});

test('planSession: skips sessions with 5 or more attempts', () => {
  assert.equal(plan({ emailAttempts: 5 }).action, 'skip');
  assert.equal(plan({ emailAttempts: 9 }).action, 'skip');
  assert.equal(plan({ emailAttempts: 4 }).action, 'send');
});

test('planSession: retries after a transient error while attempts remain', () => {
  assert.equal(plan({ emailStatus: 'error', emailAttempts: 2 }).action, 'send');
});

test('planSession: invalid recipient fails permanently and counts an attempt', () => {
  for (const email of ['', 'nope', 'a@b', 'a@b.com, c@d.com', undefined]) {
    const p = plan({ participantEmail: email, emailAttempts: 1 });
    assert.equal(p.action, 'fail', String(email));
    assert.equal(p.patch.emailStatus, 'error');
    assert.equal(p.patch.emailError, 'Invalid email address');
    assert.equal(p.patch.emailRequested, false);
    assert.equal(p.patch.emailAttempts, 2);
  }
});

test('planSession: the recipient is only ever taken from participantEmail', () => {
  // Anything else on the document is irrelevant to who receives the mail.
  const p = plan({ to: 'evil@example.com', recipient: 'evil@example.com', email: 'evil@example.com' });
  assert.equal(p.action, 'send');
  assert.equal(p.patch, undefined);
});

test('planSession: no formula -> permanent failure', () => {
  const p = plan({ masterFormula: {}, formulaGrams: {} });
  assert.equal(p.action, 'fail');
  assert.equal(p.patch.emailError, 'No formula to send');
});

test('planSession: missing requestId -> permanent failure', () => {
  const p = plan({ requestId: undefined });
  assert.equal(p.action, 'fail');
  assert.equal(p.patch.emailError, 'Missing request id');
});

test('planSession: a fresh "sending" claim is left alone, a stale one is not resent', () => {
  const fresh = plan({ emailStatus: 'sending', emailSendingAt: new Date(NOW - 60e3).toISOString() });
  assert.equal(fresh.action, 'skip');
  const stale = plan({ emailStatus: 'sending', emailSendingAt: new Date(NOW - 11 * 60e3).toISOString() });
  assert.equal(stale.action, 'fail');
  assert.equal(stale.patch.emailRequested, false);
  assert.match(stale.patch.emailError, /Please resend/);
  assert.equal(plan({ emailStatus: 'sending' }).action, 'fail'); // no timestamp: treat as stale
});

// ── Firestore REST encoding ───────────────────────────────────────────────────

test('decodeDocument: reads ids, scalars, maps and arrays', () => {
  const doc = L.decodeDocument({
    name: 'projects/p/databases/(default)/documents/sessions/abc123',
    updateTime: '2026-05-01T10:00:00.123456Z',
    fields: {
      participantName: { stringValue: 'Maya' },
      emailRequested: { booleanValue: true },
      emailAttempts: { integerValue: '2' },
      ratio: { doubleValue: 0.5 },
      gone: { nullValue: null },
      timestamp: { timestampValue: '2026-05-01T09:00:00Z' },
      masterFormula: { mapValue: { fields: {
        'Bergamot EO': { doubleValue: 2.1 }, Vanillin: { integerValue: '1' } } } },
      empty: { mapValue: {} },
      tags: { arrayValue: { values: [{ stringValue: 'a' }, { integerValue: '3' }] } },
    },
  });
  assert.deepEqual(doc, {
    participantName: 'Maya', emailRequested: true, emailAttempts: 2, ratio: 0.5,
    gone: null, timestamp: '2026-05-01T09:00:00Z',
    masterFormula: { 'Bergamot EO': 2.1, Vanillin: 1 }, empty: {}, tags: ['a', 3],
    id: 'abc123', updateTime: '2026-05-01T10:00:00.123456Z',
  });
});

test('encodeFields: types, integers vs doubles, timestamps', () => {
  assert.deepEqual(L.encodeFields({
    s: 'x', b: false, i: 3, d: 1.5, n: null, t: L.timestamp('2026-05-01T10:00:00.000Z'),
  }), {
    s: { stringValue: 'x' }, b: { booleanValue: false }, i: { integerValue: '3' },
    d: { doubleValue: 1.5 }, n: { nullValue: null },
    t: { timestampValue: '2026-05-01T10:00:00.000Z' },
  });
});

test('buildJwtClaims', () => {
  assert.deepEqual(L.buildJwtClaims('sa@p.iam.gserviceaccount.com', undefined, 1000), {
    iss: 'sa@p.iam.gserviceaccount.com',
    scope: 'https://www.googleapis.com/auth/datastore',
    aud: 'https://oauth2.googleapis.com/token',
    iat: 1000, exp: 4600,
  });
});

// ── Materials list stays in step with the app ─────────────────────────────────

const dartSource = fs.readFileSync(
  path.join(__dirname, '..', '..', 'app', 'lib', 'models', 'session_data.dart'), 'utf8');

function dartMaterialNames() {
  const block = dartSource.slice(
    dartSource.indexOf('const List<MaterialData> kAllMaterials'),
    dartSource.indexOf('const List<String> kCategories'));
  return [...block.matchAll(/MaterialData\(name: '([^']+)'/g)].map((m) => m[1]);
}

function dartDilutionTable() {
  const block = dartSource.slice(
    dartSource.indexOf('const Map<String, double> kMaterialDilutions'),
    dartSource.indexOf('double dilutionOf'));
  return Object.fromEntries(
    [...block.matchAll(/'([^']+)':\s*([0-9.]+)/g)].map((m) => [m[1], Number(m[2])]));
}

test('every material in the app has the same dilution here as in Dart', () => {
  const names = dartMaterialNames();
  assert.ok(names.length >= 20, 'parsed the material list from session_data.dart');
  const table = dartDilutionTable();
  for (const name of names) {
    const dart = Object.prototype.hasOwnProperty.call(table, name) ? table[name] : 0.1;
    assert.equal(L.dilutionOf(name), dart, name);
  }
});

test('the two JS and Dart dilution tables list the same materials', () => {
  assert.deepEqual(Object.keys(L.MATERIAL_DILUTIONS).sort(), Object.keys(dartDilutionTable()).sort());
});

test('new materials use the 10% default; removed ones are no longer listed', () => {
  for (const name of ['Heliotropex', 'Ethyl Maltol', 'Veramoss']) {
    assert.ok(dartMaterialNames().includes(name), `${name} is in the app list`);
    assert.equal(L.dilutionOf(name), 0.1, name);
  }
  for (const name of ['Eugenol', 'Dihydromyrcenol']) {
    assert.ok(!dartMaterialNames().includes(name), `${name} is out of the app list`);
  }
});

test('old sessions: removed materials still work in emails (10%, same maths as before)', () => {
  const formula = { 'Bergamot EO': 2.1, Eugenol: 0.5, Dihydromyrcenol: 3.5, Safraleine: 0.2 };
  const { rows } = L.computeFormula(formula);
  const byName = Object.fromEntries(rows.map((r) => [r.name, r]));
  assert.equal(byName.Eugenol.dilution, '10%');
  assert.equal(byName.Dihydromyrcenol.dilution, '10%');
  const total = 2.1 * 0.1 + 0.5 * 0.1 + 3.5 * 0.1 + 0.2 * 0.01;
  assert.ok(Math.abs(byName.Eugenol.pct - (0.5 * 0.1 / total) * 100) < 1e-9);
  const html = L.buildEmailHtml({ participantName: 'Old Customer', perfumeName: 'Vintage',
    date: '1 May 2026', formula });
  assert.match(html, />\s*Eugenol\s*<span/);
  assert.match(html, />\s*Dihydromyrcenol\s*<span/);
  assert.equal(L.planSession({
    emailRequested: true, requestId: 'r1', participantEmail: 'a@b.com',
    formulaGrams: formula,
  }, Date.now()).action, 'send');
});

// ── Nothing can call the script from outside ──────────────────────────────────

test('Code.gs exposes no web entry point and takes no input from callers', () => {
  const code = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');
  assert.ok(!/function\s+doGet\b/.test(code), 'doGet must not exist');
  assert.ok(!/function\s+doPost\b/.test(code), 'doPost must not exist');
  assert.ok(!/\be\.parameter\b|\bpostData\b/.test(code), 'no request parameters');
  assert.ok(/LockService\.getScriptLock\(\)/.test(code), 'uses a script lock');
  assert.ok(/GmailApp\.sendEmail\(to,/.test(code), 'sends to the computed recipient');
  assert.ok(/const to = session\.participantEmail\.trim\(\)/.test(code),
    'recipient comes only from the session document');
});

test('manifest is not deployed as a web app', () => {
  const manifest = JSON.parse(
    fs.readFileSync(path.join(__dirname, '..', 'appsscript.json'), 'utf8'));
  assert.equal(manifest.webapp, undefined);
  assert.equal(manifest.executionApi, undefined);
});

test('the service account key is never written into the repo files', () => {
  for (const file of ['Code.gs', 'EmailLogic.js', 'README.md', 'appsscript.json']) {
    const text = fs.readFileSync(path.join(__dirname, '..', file), 'utf8');
    assert.ok(!/BEGIN (RSA )?PRIVATE KEY/.test(text), `${file} must not contain a private key`);
  }
});
