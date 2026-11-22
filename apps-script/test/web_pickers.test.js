'use strict';
// Add-material pickers on the two web pages, checked against the app's list.
// Run with:  cd apps_script && node --test
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..', '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');

const dart = read('app/lib/models/session_data.dart');
const master = read('web/osmi_master.html');
const dashboard = read('web/osmi_dashboard.html');
const PAGES = { 'osmi_master.html': master, 'osmi_dashboard.html': dashboard };

/** Materials taken out of the kit. They must not be offered as a choice. */
const RETIRED = ['Eugenol', 'Dihydromyrcenol'];
/** Everything taken out of the kit so far: none of these may be offered as a choice. */
const RETIRED_FROM_LISTS = [...RETIRED, 'A-Iso Methyl Ionone', 'Stemone', 'Labdanum Abs'];
const NEW_MATERIALS = ['Heliotropex', 'Ethyl Maltol', 'Veramoss', 'Green Mandarin'];

function between(text, startMarker, endMarker) {
  const a = text.indexOf(startMarker);
  assert.notEqual(a, -1, `missing ${startMarker}`);
  const b = text.indexOf(endMarker, a);
  assert.notEqual(b, -1, `missing ${endMarker}`);
  return text.slice(a, b);
}

const quoted = (block) => [...block.matchAll(/'([^']+)'/g)].map((m) => m[1]);

const dartMaterials = [...between(dart, 'const List<MaterialData> kAllMaterials',
  'const List<String> kCategories').matchAll(/MaterialData\(name: '([^']+)'/g)].map((m) => m[1]);
const dartColorMaterials = quoted(between(dart, 'const List<String> kColorMaterials', '];'));

function allMats(html) {
  return quoted(between(html, 'const ALL_MATS = [', '];'));
}

/** Source of a `{ ... }` block starting at the first "{" after `marker`. */
function blockAfter(text, marker) {
  const start = text.indexOf(marker);
  assert.notEqual(start, -1, `missing ${marker}`);
  const open = text.indexOf('{', start + marker.length - 1);
  let depth = 0;
  for (let i = open; i < text.length; i++) {
    if (text[i] === '{') depth++;
    else if (text[i] === '}' && --depth === 0) return text.slice(open, i + 1);
  }
  throw new Error('unbalanced braces after ' + marker);
}

// ── The lists ─────────────────────────────────────────────────────────────────

test('app list parsed: 20 current materials', () => {
  assert.equal(dartMaterials.length, 20);
  for (const m of NEW_MATERIALS) assert.ok(dartMaterials.includes(m), m);
  for (const m of RETIRED_FROM_LISTS) assert.ok(!dartMaterials.includes(m), m);
});

for (const [file, html] of Object.entries(PAGES)) {
  test(`${file}: ALL_MATS is exactly the app's 20 materials`, () => {
    const mats = allMats(html);
    assert.equal(mats.length, 20);
    assert.equal(new Set(mats).size, mats.length, 'no duplicates');
    assert.deepEqual([...mats].sort(), [...dartMaterials].sort());
  });

  test(`${file}: no retired material is in ALL_MATS, all new ones are`, () => {
    const mats = allMats(html);
    for (const m of RETIRED_FROM_LISTS) assert.ok(!mats.includes(m), `${m} must not be offered`);
    for (const m of NEW_MATERIALS) assert.ok(mats.includes(m), `${m} must be offered`);
  });

  test(`${file}: the add-material dropdown is built from ALL_MATS only`, () => {
    // master: ALL_MATS.map(m => `<option value="${m}">...`)
    // dashboard: ALL_MATS.map(m => `<option value="${esc(m)}">...`)
    assert.match(html, /ALL_MATS\s*\.map\(m => `<option value="\$\{(esc\(m\)|m)\}">/);
    assert.ok(!/<option value="[^"$]+">/.test(html.replace('<option value="">', '')
      .replace(/<option value="(lemale|4160tuesdays|finished|email)">/g, '')),
    'no hard-coded <option> for a material');
  });

  test(`${file}: retired names appear only where old sessions need them`, () => {
    const lines = html.split('\n').filter((l) => RETIRED.some((r) => l.includes(r)));
    for (const line of lines) {
      const ok = /^\s*\/\//.test(line) ||                       // a comment
        /'Dihydromyrcenol', 'Coumarin'/.test(line) ||          // dashboard: old Le Male base set
        /'Dihydromyrcenol': 3\.5/.test(line);                  // master: old Le Male base
      assert.ok(ok, `unexpected use of a retired material: ${line.trim()}`);
    }
  });

  test(`${file}: the colour materials list matches the app`, () => {
    const m = /const COLOR_MATERIALS = \[([^\]]*)\]/.exec(html);
    assert.ok(m, 'COLOR_MATERIALS present');
    assert.deepEqual(quoted(m[1]).sort(), [...dartColorMaterials].sort());
  });
}

// ── Custom materials still work (runs the pages' own handlers) ────────────────

function el(value = '') {
  return { value, style: {}, focused: false, focus() { this.focused = true; } };
}

function dashboardAdd() {
  const src = blockAfter(dashboard, 'window.osmiAddFormulaRow = function(id)');
  const header = 'function(id) ' + src;
  return (els, formulas) => {
    let refreshed = 0;
    const document = { getElementById: (id) => els[id] };
    const fn = new Function('document', '_dashFormulas', 'refreshFormulaPanel',
      `return (${header});`)(document, formulas, () => { refreshed++; });
    return { call: (id) => fn(id), refreshed: () => refreshed };
  };
}

test('dashboard add-material: a custom name works and beats the dropdown', () => {
  const formulas = new Map([['s1', {}]]);
  const els = { 'fsel-s1': el('Bergamot EO'), 'fcustom-s1': el('  Rose Abs 5%  '), 'fgrams-s1': el('0.4') };
  const h = dashboardAdd()(els, formulas);
  h.call('s1');
  assert.deepEqual(formulas.get('s1'), { 'Rose Abs 5%': 0.4 });
  assert.equal(els['fcustom-s1'].value, '');
  assert.equal(els['fsel-s1'].value, '');
  assert.equal(h.refreshed(), 1);
});

test('dashboard add-material: a new kit material works, and amounts accumulate', () => {
  const formulas = new Map([['s1', {}]]);
  const els = { 'fsel-s1': el('Veramoss'), 'fcustom-s1': el(''), 'fgrams-s1': el('0.7') };
  const h = dashboardAdd()(els, formulas);
  h.call('s1');
  els['fsel-s1'].value = 'Veramoss';
  els['fgrams-s1'].value = '0.3';
  h.call('s1');
  assert.equal(formulas.get('s1').Veramoss, 1);
});

test('dashboard add-material: nothing chosen, placeholder, or 0 g adds nothing', () => {
  for (const [sel, custom, grams] of [['', '', '1'], ['— kit material —', '', '1'], ['Veramoss', '', '0']]) {
    const formulas = new Map([['s1', {}]]);
    const els = { 'fsel-s1': el(sel), 'fcustom-s1': el(custom), 'fgrams-s1': el(grams) };
    dashboardAdd()(els, formulas).call('s1');
    assert.deepEqual(formulas.get('s1'), {}, JSON.stringify([sel, custom, grams]));
  }
  const els = { 'fsel-s1': el('Veramoss'), 'fcustom-s1': el(''), 'fgrams-s1': el('0') };
  dashboardAdd()(els, new Map([['s1', {}]])).call('s1');
  assert.equal(els['fgrams-s1'].focused, true, 'asks for an amount');
});

test('dashboard: the percentage in a custom name is used for dilution', () => {
  const dil = between(dashboard, 'const DILUTIONS = {', 'function dilutionLabel');
  const eff = blockAfter(dashboard, 'function effectivePercentages(gramsMap)');
  const run = new Function(`${dil}\nconst effectivePercentages = function(gramsMap) ${eff};
    return { dilutionOf, effectivePercentages };`)();
  assert.equal(run.dilutionOf('Rose Abs 5%'), 0.05);
  assert.equal(run.dilutionOf('Veramoss'), 0.1);
  const pct = run.effectivePercentages({ 'Bergamot EO': 1, 'Rose Abs 5%': 1 });
  assert.ok(Math.abs(pct['Rose Abs 5%'] - (0.05 / 0.15) * 100) < 1e-9);
});

function masterAdd() {
  const block = between(master, "if (e.target.classList.contains('btn-add')) {",
    '// ── Finish formula');
  return (els, formulas) => {
    const calls = { refreshed: [], saved: [] };
    const fsec = { querySelector: (s) => ({ '.add-select': els.sel, '.add-custom': els.custom, '.add-g': els.g })[s] };
    const document = { querySelector: () => fsec };
    const e = { target: { classList: { contains: (c) => c === 'btn-add' }, dataset: { id: 's1' } } };
    new Function('e', 'document', 'getFormula', 'refreshFormulaSection', 'scheduleSave', block)(
      e, document, (id) => formulas[id] ||= {},
      (id) => calls.refreshed.push(id), (id) => calls.saved.push(id));
    return calls;
  };
}

test('master add-material: a custom name works, beats the dropdown, and is saved', () => {
  const els = { sel: el('Bergamot EO'), custom: el(' Rose Abs 5% '), g: el('0.5') };
  const formulas = {};
  const calls = masterAdd()(els, formulas);
  assert.deepEqual(formulas.s1, { 'Rose Abs 5%': 0.5 });
  assert.equal(els.custom.value, '');
  assert.deepEqual(calls.refreshed, ['s1']);
  assert.deepEqual(calls.saved, ['s1']);
});

test('master add-material: a new kit material works and amounts accumulate', () => {
  const formulas = { s1: { 'Ethyl Maltol': 0.25 } };
  masterAdd()({ sel: el('Ethyl Maltol'), custom: el(''), g: el('0.5') }, formulas);
  assert.equal(formulas.s1['Ethyl Maltol'], 0.75);
});

test('master add-material: nothing chosen highlights the fields and adds nothing', () => {
  const els = { sel: el(''), custom: el('   '), g: el('0.5') };
  const formulas = {};
  const calls = masterAdd()(els, formulas);
  assert.deepEqual(formulas, {});
  assert.equal(els.sel.style.borderColor, 'var(--red)');
  assert.equal(els.custom.style.borderColor, 'var(--red)');
  assert.deepEqual(calls.saved, []);
});

test('master: the percentage in a custom name is shown as its dilution', () => {
  const dil = between(master, 'const DIL_MAP = {', 'const BASES');
  const { dilOf } = new Function(`${dil}\nreturn { dilOf };`)();
  assert.equal(dilOf('Rose Abs 5%'), '5%');
  assert.equal(dilOf('Oud 2,5%'), '2.5%');
  assert.equal(dilOf('Veramoss'), '10%');
});
