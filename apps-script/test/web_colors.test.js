'use strict';
// Colour associations on the two web pages: fixed order, nothing hidden, every
// stored format readable. Runs each page's own functions.
// Run with:  cd apps_script && node --test
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..', '..');
const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
const PAGES = { 'osmi_master.html': read('web/osmi_master.html'), 'osmi_dashboard.html': read('web/osmi_dashboard.html') };
const dart = read('app/lib/models/session_data.dart');

const FIXED = ['Bergamot EO', 'Ambroxan', 'Methyl Anthranilate', 'Gamma Octalactone'];
const DECIMAL = String(0xFFE6A699); // "4293306009": an old-format colour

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

function load(html) {
  const consts = /const COLOR_MATERIALS = \[[^\]]*\];/.exec(html);
  assert.ok(consts, 'COLOR_MATERIALS declared');
  const src = [consts[0], fullFunction(html, 'function normalizeColor('),
    fullFunction(html, 'function orderedColorSlots(')].join('\n');
  return new Function(`${src}\nreturn { COLOR_MATERIALS, normalizeColor, orderedColorSlots };`)();
}

// What a page shows as the colour of a slot, whichever field it names it in.
const shown = (slot) => {
  const v = 'hex' in slot ? slot.hex : slot.css;
  return v ? v.toLowerCase() : null;
};

for (const [file, html] of Object.entries(PAGES)) {
  const page = load(html);

  test(`${file}: COLOR_MATERIALS is the app's four colour materials, in order`, () => {
    assert.deepEqual(page.COLOR_MATERIALS, FIXED);
    const dartList = [...dart.slice(dart.indexOf('const List<String> kColorMaterials'))
      .split('];')[0].matchAll(/'([^']+)'/g)].map((m) => m[1]);
    assert.deepEqual(page.COLOR_MATERIALS, dartList);
  });

  test(`${file}: the order never depends on how Firestore returns the map`, () => {
    // Firestore hands maps back sorted by key: Ambroxan, Bergamot, Gamma, Methyl.
    const alphabetical = { 'Ambroxan': '#111111', 'Bergamot EO': '#222222',
      'Gamma Octalactone': '#333333', 'Methyl Anthranilate': '#444444' };
    const reversed = Object.fromEntries(Object.entries(alphabetical).reverse());
    for (const input of [alphabetical, reversed]) {
      const slots = page.orderedColorSlots(input);
      assert.deepEqual(slots.map((s) => s.material), FIXED);
      assert.deepEqual(slots.map(shown), ['#222222', '#111111', '#444444', '#333333']);
    }
  });

  test(`${file}: a missing colour leaves an empty slot, the order stays fixed`, () => {
    const slots = page.orderedColorSlots({ 'Gamma Octalactone': '#333333', 'Ambroxan': '#111111' });
    assert.deepEqual(slots.map((s) => s.material), FIXED);
    assert.deepEqual(slots.map(shown), [null, '#111111', null, '#333333']);
  });

  test(`${file}: old colour entries are shown after the four, not hidden`, () => {
    const slots = page.orderedColorSlots({
      'Geosmin': '#0A0B0C', 'Ambroxan': '#111111', 'Hedione': '#0D0E0F',
      'Allyl Hexanoate': '#010203',
    });
    assert.deepEqual(slots.map((s) => s.material),
      [...FIXED, 'Geosmin', 'Hedione', 'Allyl Hexanoate']);
    assert.deepEqual(slots.map(shown).slice(4), ['#0a0b0c', '#0d0e0f', '#010203']);
    assert.equal(shown(slots[1]), '#111111');
  });

  test(`${file}: only old entries still gives the four empty slots then the old ones`, () => {
    const slots = page.orderedColorSlots({ Geosmin: '#0A0B0C' });
    assert.deepEqual(slots.map((s) => s.material), [...FIXED, 'Geosmin']);
    assert.deepEqual(slots.map(shown), [null, null, null, null, '#0a0b0c']);
  });

  test(`${file}: nothing recorded gives four empty slots (the page shows "none" instead)`, () => {
    for (const input of [undefined, null, {}]) {
      const slots = page.orderedColorSlots(input);
      assert.deepEqual(slots.map((s) => s.material), FIXED);
      assert.ok(slots.every((s) => shown(s) === null));
    }
  });

  test(`${file}: an unreadable value keeps its slot, shown empty`, () => {
    const slots = page.orderedColorSlots({ Ambroxan: 'not a colour', 'Bergamot EO': '' });
    assert.deepEqual(slots.map((s) => s.material), FIXED);
    assert.deepEqual(slots.map(shown), [null, null, null, null]);
  });

  test(`${file}: every stored colour format renders the same colour`, () => {
    const expected = '#e6a699';
    for (const v of ['#E6A699', 'E6A699', 'e6a699', '#FFE6A699', 'FFE6A699', DECIMAL, '#' + DECIMAL]) {
      const slots = page.orderedColorSlots({ Ambroxan: v });
      assert.equal(shown(slots[1]), expected, `format ${v}`);
    }
  });

  test(`${file}: a hex colour made only of digits is not mistaken for a decimal`, () => {
    for (const hex of ['808080', '123456', '404040', '000000', '999999']) {
      for (const v of [hex, '#' + hex]) {
        const slots = page.orderedColorSlots({ Ambroxan: v });
        assert.equal(shown(slots[1]), '#' + hex, `value ${v}`);
      }
    }
  });

  test(`${file}: the real card code loops over the fixed slots, never the session's keys`, () => {
    assert.match(html, /orderedColorSlots\((colors|colorMap)\)/);
    assert.ok(!/Object\.entries\((colors|s\.colorAssociations)/.test(html),
      'no loop over the session colour keys');
    for (const stale of ['Geosmin', 'Hedione', 'Allyl Hexanoate']) {
      assert.ok(!html.includes(stale), `${stale} must not be hard-coded`);
    }
  });
}

test('dashboard statistics list the colours in the fixed order too', () => {
  const html = PAGES['osmi_dashboard.html'];
  assert.match(html, /stats-colors'\)\.innerHTML = COLOR_MATERIALS\.map/);
});
