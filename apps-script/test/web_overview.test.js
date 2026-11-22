'use strict';
// Overview mode on osmi_master.html. Runs the page's own functions.
// Run with:  cd apps_script && node --test
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const html = fs.readFileSync(path.join(__dirname, '..', '..', 'web', 'osmi_master.html'), 'utf8');

const FIXED = ['Bergamot EO', 'Ambroxan', 'Methyl Anthranilate', 'Gamma Octalactone'];

/** Text of `function name(...) { ... }` including its braces. */
function fullFunction(text, marker) {
  const start = text.indexOf(marker);
  assert.notEqual(start, -1, `missing ${marker}`);
  const open = text.indexOf('{', start);
  let depth = 0;
  for (let i = open; i < text.length; i++) {
    if (text[i] === '{') depth++;
    else if (text[i] === '}' && --depth === 0) return text.slice(start, i + 1);
  }
  throw new Error('unbalanced braces in ' + marker);
}

const between = (text, a, b) => {
  const i = text.indexOf(a);
  assert.notEqual(i, -1, `missing ${a}`);
  const j = text.indexOf(b, i);
  assert.notEqual(j, -1, `missing ${b}`);
  return text.slice(i, j);
};

function loadPage() {
  const consts = [
    between(html, 'const ALL_MATS = [', '];') + '];',
    between(html, 'const ACCORDS = [', '\n  ];') + '\n  ];',
    /const COLOR_MATERIALS = \[[^\]]*\];/.exec(html)[0],
    'const OVERVIEW_MAX = 4;',
  ];
  const fns = ['esc', 'normalizeColor', 'orderedColorSlots', 'inferStage', 'ratingTiers',
    'accordViews', 'overviewOrder', 'overviewColumnHTML', 'buildOverview']
    .map((n) => fullFunction(html, `function ${n}(`));
  return new Function(`${consts.join('\n')}\n${fns.join('\n')}
    return { ratingTiers, accordViews, overviewOrder, overviewColumnHTML, buildOverview, orderedColorSlots };`)();
}
const page = loadPage();

const sessionMap = (list) => new Map(list.map((d, i) => [`s${i}`, d]));
const labelsOf = (col) => [...col.matchAll(/class="ov-color-label[^"]*">([^<]*)</g)].map((m) => m[1]);
const columnsOf = (out) => out.html.split('<article').slice(1);

// ── Layout: up to 4 equal columns ─────────────────────────────────────────────

test('one column per participant, 1 to 4, and an empty state for none', () => {
  for (const n of [1, 2, 3, 4]) {
    const out = page.buildOverview(sessionMap(Array.from({ length: n }, (_, i) =>
      ({ participantName: `P${i}`, timestamp: { seconds: i } }))));
    assert.equal(out.cols, n);
    assert.equal(out.shown, n);
    assert.equal(columnsOf(out).length, n);
    assert.ok(!out.html.includes('ov-more'));
  }
  const none = page.buildOverview(new Map());
  assert.equal(none.cols, 1);
  assert.equal(none.shown, 0);
  assert.match(none.html, /Waiting for participants/);
});

test('more than 4 participants: the first 4 by registration time, plus a note', () => {
  const list = [5, 3, 1, 4, 2, 0].map((t) => ({ participantName: `T${t}`, timestamp: { seconds: t } }));
  const out = page.buildOverview(sessionMap(list));
  assert.equal(out.shown, 4);
  assert.equal(out.total, 6);
  assert.deepEqual(columnsOf(out).map((c) => /ov-name"[^>]*>([^<]*)</.exec(c)[1]), ['T0', 'T1', 'T2', 'T3']);
  assert.match(out.html, /Showing 4 of 6/);
});

test('column order is stable; a participant without a server timestamp yet goes last', () => {
  const m = sessionMap([
    { participantName: 'NoTimeYet', timestamp: null },
    { participantName: 'Second', timestamp: { seconds: 20 } },
    { participantName: 'First', timestamp: { seconds: 10 } },
  ]);
  assert.deepEqual(page.overviewOrder(m).map((e) => e.d.participantName), ['First', 'Second', 'NoTimeYet']);
  assert.deepEqual(page.overviewOrder(m).map((e) => e.d.participantName),
    page.overviewOrder(m).map((e) => e.d.participantName));
});

// ── Colours ───────────────────────────────────────────────────────────────────

test('colours: always the four in the fixed order, however Firestore sorts the map', () => {
  const html1 = page.overviewColumnHTML('a', { participantName: 'X', colorAssociations: {
    'Ambroxan': '#111111', 'Bergamot EO': '#222222', 'Gamma Octalactone': '#333333', 'Methyl Anthranilate': '#444444' } });
  assert.deepEqual(labelsOf(html1), FIXED);
  assert.deepEqual([...html1.matchAll(/class="ov-swatch" style="background:(#[0-9a-f]{6})"/g)].map((m) => m[1]),
    ['#222222', '#111111', '#444444', '#333333']);
});

test('colours: nothing chosen yet shows four empty placeholders', () => {
  const col = page.overviewColumnHTML('a', { participantName: 'X' });
  assert.deepEqual(labelsOf(col), FIXED);
  assert.equal((col.match(/class="ov-swatch empty"/g) || []).length, 4);
});

test('colours: a missing one keeps its slot as a placeholder', () => {
  const col = page.overviewColumnHTML('a', { participantName: 'X', colorAssociations: { Ambroxan: '#111111' } });
  assert.deepEqual(labelsOf(col), FIXED);
  assert.equal((col.match(/class="ov-swatch empty"/g) || []).length, 3);
});

test('colours: old materials still show, after the four', () => {
  const col = page.overviewColumnHTML('a', { participantName: 'X',
    colorAssociations: { Geosmin: '#0A0B0C', Ambroxan: '#111111', Hedione: '#0D0E0F' } });
  assert.deepEqual(labelsOf(col), [...FIXED, 'Geosmin', 'Hedione']);
});

test('colours: both stored formats render the same colour', () => {
  const dec = String(0xFFE6A699);
  for (const v of ['#E6A699', dec, '#' + dec, 'E6A699']) {
    const col = page.overviewColumnHTML('a', { participantName: 'X', colorAssociations: { Ambroxan: v } });
    assert.match(col, /class="ov-swatch" style="background:#e6a699"/, `format ${v}`);
  }
});

// ── Accords and ratings: same data as the editor cards ────────────────────────

test('accords: four slots in the fixed order, showing the chosen answer and whether it is right', () => {
  const col = page.overviewColumnHTML('a', { participantName: 'X',
    accordAnswers: { 'Wild Strawberry': 'strawberry', 'Pineapple': 'mango' } });
  const rows = [...col.matchAll(/<div class="ov-accord">([\s\S]*?)<\/div>/g)].map((m) => m[1]);
  assert.equal(rows.length, 4);
  assert.match(rows[0], /accord-ok[\s\S]*✓[\s\S]*Wild Strawberry/);
  assert.match(rows[1], /accord-bad[\s\S]*✗[\s\S]*Mango/);
  assert.match(rows[2], /ov-pill-empty/);
  assert.match(rows[3], /ov-pill-empty/);
});

test('accordViews matches what the editor cards show', () => {
  const v = page.accordViews({ 'Coca Cola': 'cocacola', 'Melon': 'fig', 'Unknown Accord': 'x' });
  assert.deepEqual(v.map((x) => [x.name, x.answered, x.ok, x.label]), [
    ['Wild Strawberry', false, false, ''], ['Pineapple', false, false, ''],
    ['Melon', true, false, 'Fig'], ['Coca Cola', true, true, 'Coca Cola'],
  ]);
});

test('ratings: same tiers and materials as the editor cards, old materials included', () => {
  const ratings = { 'Bergamot EO': 3, 'Ambroxan': 3, 'Veramoss': 2, 'Vanillin': 1, 'Eugenol': 3, 'Coumarin': 0 };
  const t = page.ratingTiers(ratings);
  assert.deepEqual(t.tier3, ['Bergamot EO', 'Ambroxan', 'Eugenol']);
  assert.deepEqual(t.tier2, ['Veramoss']);
  assert.deepEqual(t.tier1, ['Vanillin']);
  const col = page.overviewColumnHTML('a', { participantName: 'X', materialRatings: ratings });
  assert.match(col, /★★★<\/span>\s*<span class="r-mats">Bergamot EO, Ambroxan, Eugenol</);
  assert.match(col, /★★<\/span>\s*<span class="r-mats">Veramoss</);
  assert.match(col, /★<\/span>\s*<span class="r-mats">Vanillin</);
  // the editor card is built from the very same helper
  assert.match(html, /const \{ tier3, tier2, tier1 \} = ratingTiers\(ratings\);/);
  assert.match(html, /accordViews\(accords\)\.filter\(v => v\.answered\)/);
});

test('ratings: nothing rated yet says so; no tier is shown empty', () => {
  const col = page.overviewColumnHTML('a', { participantName: 'X', materialRatings: { 'Veramoss': 1 } });
  assert.ok(!col.includes('★★★'));
  assert.match(page.overviewColumnHTML('a', { participantName: 'X' }), /None rated yet/);
});

test('name, stage and perfume are shown, and everything is escaped', () => {
  const col = page.overviewColumnHTML('a<b', { participantName: '<img src=x onerror=alert(1)>',
    perfumeName: 'A "quoted" <b>', accordAnswers: { 'Wild Strawberry': 'strawberry' } });
  assert.ok(!col.includes('<img'));
  assert.ok(!col.includes('<b>'));
  assert.match(col, /&lt;img src=x/);
  assert.match(col, /ov-stage s-accords">Accords</);
});

test('the overview is read-only: no buttons, inputs or selects', () => {
  const col = page.overviewColumnHTML('a', { participantName: 'X', masterFormula: { 'Bergamot EO': 2 } });
  for (const tag of ['<button', '<input', '<select', 'contenteditable', 'onclick']) {
    assert.ok(!col.includes(tag), `${tag} must not be in the overview`);
  }
});

// ── No new Firestore traffic; full screen and memory behave ───────────────────

test('overview code reads and writes nothing in Firestore', () => {
  const code = between(html, '// ── Overview mode', '// ── Firestore real-time listener');
  for (const call of ['updateDoc', 'setDoc', 'addDoc', 'deleteDoc', 'getDoc', 'getDocs',
    'onSnapshot', 'collection(', 'query(', 'doc(', 'fetch(']) {
    assert.ok(!code.includes(call), `overview code must not use ${call}`);
  }
  assert.equal((html.match(/onSnapshot\(/g) || []).length, 1, 'still exactly one listener');
  assert.equal((html.match(/updateDoc\(/g) || []).length, 3, 'same three writes as before (save, finish, remove)');
});

test('the overview is redrawn from the existing listener', () => {
  const listener = html.slice(html.indexOf('onSnapshot(q, snap =>'));
  assert.equal((listener.match(/renderOverview\(\)/g) || []).length, 2, 'both the empty and the normal path');
});

test('Full screen is only requested from a click, never automatically', () => {
  const total = (html.match(/requestFullscreen\(/g) || []).length;
  assert.ok(total >= 1);
  const handler = fullFunction(html, "btnFullscreen.addEventListener('click', async () =>");
  assert.equal((handler.match(/requestFullscreen\(/g) || []).length, total,
    'every requestFullscreen call is inside the click handler');
  assert.match(html, /F11/, 'F11 is mentioned as the fallback');
  assert.match(html, /Press F11 instead/);
});

test('the Overview choice is remembered in localStorage, safely', () => {
  assert.match(html, /const OVERVIEW_KEY = 'osmiMasterOverview'/);
  assert.match(html, /try \{ localStorage\.setItem\(OVERVIEW_KEY/);
  assert.match(html, /try \{ setOverview\(localStorage\.getItem\(OVERVIEW_KEY\) === '1', false\)/);
});

test('the editor is untouched: normal view still builds the same cards', () => {
  assert.match(html, /function buildCardHTML\(id, d\)/);
  for (const marker of ['data-fsec', 'btn-finish', 'btn-remove', 'add-custom', 'btn-add']) {
    assert.ok(html.includes(marker), marker);
  }
  assert.match(html, /body\.overview-on \.grid\s*\{ display: none; \}/);
});
