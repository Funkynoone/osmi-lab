'use strict';
// Colour families and colour popularity (osmi_color_family.js + osmi_master.html).
// Run with:  cd web_tests && node --test
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const pureSource = fs.readFileSync(path.join(root, 'osmi_color_family.js'), 'utf8');
const html = fs.readFileSync(path.join(root, 'osmi_master.html'), 'utf8');
const F = require('../osmi_color_family.js');
const { colorFamily, colorToRgb, rgbToHsl, computeColorStats, COLOR_FAMILIES, FAMILY_COLORS } = F;

const MATERIALS = ['Bergamot EO', 'Ambroxan', 'Methyl Anthranilate', 'Gamma Octalactone'];
const hsl = (hex) => rgbToHsl(colorToRgb(hex));
const toHex = (r, g, b) => '#' + [r, g, b].map((v) => v.toString(16).padStart(2, '0')).join('').toUpperCase();

/** A colour whose whole-number H/S/L are exactly the ones asked for (searches near the ideal RGB). */
function findColor({ H, S, L }) {
  const c = (1 - Math.abs(2 * (L / 100) - 1)) * (S / 100);
  const x = c * (1 - Math.abs(((H / 60) % 2) - 1));
  const m = L / 100 - c / 2;
  const [r, g, b] = [[c, x, 0], [x, c, 0], [0, c, x], [0, x, c], [x, 0, c], [c, 0, x]][Math.floor(H / 60) % 6];
  const base = [r, g, b].map((v) => Math.round((v + m) * 255));
  for (let d = 0; d <= 4; d++) {
    for (let dr = -d; dr <= d; dr++) for (let dg = -d; dg <= d; dg++) for (let db = -d; db <= d; db++) {
      const rgb = [base[0] + dr, base[1] + dg, base[2] + db];
      if (rgb.some((v) => v < 0 || v > 255)) continue;
      const got = rgbToHsl({ r: rgb[0], g: rgb[1], b: rgb[2] });
      if (got.H === H && got.S === S && got.L === L) return toHex(...rgb);
    }
  }
  throw new Error(`no colour found for ${JSON.stringify({ H, S, L })}`);
}

// ── 30+ reference colours ─────────────────────────────────────────────────────

const REFERENCE = [
  ['#000000', 'black'], ['#0A0A0A', 'black'], ['#1C1C1C', 'black'],             // L 0, 4, 11 (boundary)
  ['#1F1F1F', 'grey'],                                                          // L 12: just over black
  ['#808080', 'grey'], ['#A0A0A5', 'grey'], ['#8C8577', 'grey'],                // incl. low-saturation stone
  ['#D4D4D4', 'grey'],                                                          // L 83
  ['#D9D9D9', 'white'], ['#E5E5E5', 'white'], ['#EDEDED', 'white'],             // L 85 (boundary), 90, 93
  ['#FFFFFF', 'white'], ['#E6E6FA', 'white'],                                   // pale lavender is very light
  ['#FF0000', 'red'], ['#8B0000', 'red'], ['#800000', 'red'], ['#DC143C', 'red'], ['#B22222', 'red'],
  ['#FFC0CB', 'pink'], ['#FFB6C1', 'pink'], ['#FF69B4', 'pink'], ['#C2185B', 'pink'], ['#FF00FF', 'pink'],
  ['#FFA500', 'orange'], ['#FF7F50', 'orange'], ['#D2691E', 'orange'], ['#EF6C00', 'orange'], ['#CD853F', 'orange'],
  ['#8B4513', 'brown'], ['#A0522D', 'brown'], ['#D2B48C', 'brown'], ['#5D4037', 'brown'], ['#A52A2A', 'brown'],
  ['#FFFF00', 'yellow'], ['#E6C84A', 'yellow'], ['#FFD700', 'yellow'], ['#808000', 'yellow'],
  ['#00FF00', 'green'], ['#228B22', 'green'], ['#ADFF2F', 'green'],
  ['#008080', 'blue'], ['#00FFFF', 'blue'], ['#40E0D0', 'blue'], ['#00CED1', 'blue'],   // blue-greens count as blue
  ['#00FA9A', 'green'], ['#7FFFD4', 'green'], ['#2E8B57', 'green'],                       // green-leaning stay green
  ['#0000FF', 'blue'], ['#000080', 'blue'], ['#87CEEB', 'blue'], ['#4A6FA5', 'blue'], ['#1976D2', 'blue'],
  ['#8A2BE2', 'purple'], ['#800080', 'purple'],                                 // dark magenta reads purple
];

test(`reference colours (${REFERENCE.length}) land in the family a person would name`, () => {
  assert.ok(REFERENCE.length >= 25);
  for (const [hex, family] of REFERENCE) assert.equal(colorFamily(hex), family, hex);
});

test('every one of the 11 families is reachable and has a display colour; there is no teal', () => {
  const seen = new Set(REFERENCE.map(([, f]) => f));
  for (const f of COLOR_FAMILIES) {
    assert.ok(seen.has(f), `${f} appears in the reference list`);
    assert.match(FAMILY_COLORS[f], /^#[0-9A-F]{6}$/, `${f} display colour`);
    assert.equal(colorFamily(FAMILY_COLORS[f]), f, `the display colour of ${f} belongs to ${f}`);
  }
  assert.equal(COLOR_FAMILIES.length, 11);
  assert.ok(!COLOR_FAMILIES.includes('teal'));
  assert.ok(!('teal' in FAMILY_COLORS));
});

// ── Boundaries ────────────────────────────────────────────────────────────────

test('hue boundaries: all 360 hues at full saturation fall in the documented family', () => {
  const ranges = [['red', 345, 360], ['red', 0, 15], ['orange', 15, 45], ['yellow', 45, 70], ['green', 70, 165],
    ['blue', 165, 255], ['purple', 255, 300], ['pink', 300, 345]];
  for (let h = 0; h < 360; h++) {
    const hex = findColor({ H: h, S: 100, L: 50 });
    const want = ranges.find(([, lo, hi]) => h >= lo && h < hi)[0];
    assert.equal(colorFamily(hex), want, `hue ${h} (${hex})`);
  }
});

test('hue boundaries are half-open: the boundary hue belongs to the family that starts there', () => {
  const pairs = [[14, 'red', 15, 'orange'], [44, 'orange', 45, 'yellow'], [69, 'yellow', 70, 'green'],
    [164, 'green', 165, 'blue'], [254, 'blue', 255, 'purple'],
    [299, 'purple', 300, 'pink'], [344, 'pink', 345, 'red']];
  for (const [h1, f1, h2, f2] of pairs) {
    assert.equal(colorFamily(findColor({ H: h1, S: 100, L: 50 })), f1, `hue ${h1}`);
    assert.equal(colorFamily(findColor({ H: h2, S: 100, L: 50 })), f2, `hue ${h2}`);
  }
});

test('blue-green band: from hue 165 up to blue it all counts as blue, below 165 it is green', () => {
  for (let h = 165; h <= 200; h++) assert.equal(colorFamily(findColor({ H: h, S: 80, L: 45 })), 'blue', `hue ${h}`);
  for (let h = 140; h <= 164; h++) assert.equal(colorFamily(findColor({ H: h, S: 80, L: 45 })), 'green', `hue ${h}`);
  // greenish-blue and bluish-green examples
  assert.equal(colorFamily('#008080'), 'blue');   // teal
  assert.equal(colorFamily('#20B2AA'), 'blue');   // light sea green (hue 177)
  assert.equal(colorFamily('#3CB371'), 'green');  // medium sea green (hue 147)
});

test('lightness boundaries: black at L<=11, white at L>=93', () => {
  assert.equal(colorFamily(findColor({ H: 0, S: 100, L: 11 })), 'black');
  assert.equal(colorFamily(findColor({ H: 0, S: 100, L: 12 })), 'red');
  assert.equal(colorFamily(findColor({ H: 120, S: 100, L: 92 })), 'green');
  assert.equal(colorFamily(findColor({ H: 120, S: 100, L: 93 })), 'white');
});

test('very light and low saturation: white at L>=85 only when S<20', () => {
  assert.equal(colorFamily(findColor({ H: 200, S: 19, L: 85 })), 'white');
  assert.equal(colorFamily(findColor({ H: 200, S: 20, L: 85 })), 'blue');
  assert.equal(colorFamily(findColor({ H: 200, S: 19, L: 84 })), 'blue');
});

test('saturation boundary: grey below S=12', () => {
  assert.equal(colorFamily(findColor({ H: 120, S: 11, L: 50 })), 'grey');
  assert.equal(colorFamily(findColor({ H: 120, S: 12, L: 50 })), 'green');
});

test('brown boundaries (orange hues): dark, or muted and not too light', () => {
  assert.equal(colorFamily(findColor({ H: 30, S: 100, L: 44 })), 'brown');
  assert.equal(colorFamily(findColor({ H: 30, S: 100, L: 45 })), 'orange');
  assert.equal(colorFamily(findColor({ H: 30, S: 49, L: 69 })), 'brown');
  assert.equal(colorFamily(findColor({ H: 30, S: 50, L: 69 })), 'orange');
  assert.equal(colorFamily(findColor({ H: 30, S: 49, L: 70 })), 'orange');
  // hue 49 can still be brown (dark yellow-orange); hue 50 is plain yellow
  assert.equal(colorFamily(findColor({ H: 49, S: 100, L: 30 })), 'brown');
  assert.equal(colorFamily(findColor({ H: 50, S: 100, L: 30 })), 'yellow');
});

test('brown boundaries (red hues): muted and dark is brown, strongly saturated is red', () => {
  assert.equal(colorFamily(findColor({ H: 0, S: 64, L: 44 })), 'brown');
  assert.equal(colorFamily(findColor({ H: 0, S: 65, L: 44 })), 'red');
  assert.equal(colorFamily(findColor({ H: 0, S: 64, L: 45 })), 'red');
});

test('pastel red turns pink at L>=75', () => {
  assert.equal(colorFamily(findColor({ H: 0, S: 100, L: 74 })), 'red');
  assert.equal(colorFamily(findColor({ H: 0, S: 100, L: 75 })), 'pink');
});

test('dark magenta reads purple below L=35, pink from 35 up; from hue 330 it is always pink', () => {
  assert.equal(colorFamily(findColor({ H: 310, S: 100, L: 34 })), 'purple');
  assert.equal(colorFamily(findColor({ H: 310, S: 100, L: 35 })), 'pink');
  assert.equal(colorFamily(findColor({ H: 330, S: 100, L: 25 })), 'pink');
});

// ── Stored formats ────────────────────────────────────────────────────────────

test('every stored format gives the same family (#E6A699 sits on the red/pink lightness boundary)', () => {
  const dec = String(0xFFE6A699);
  const same = ['#E6A699', 'E6A699', 'e6a699', '#e6a699', '#FFE6A699', 'FFE6A699', dec, '#' + dec, 0xFFE6A699, ' #E6A699 '];
  for (const v of same) assert.equal(colorFamily(v), 'pink', String(v));
  const d = colorToRgb(dec);
  assert.deepEqual(d, { r: 0xE6, g: 0xA6, b: 0x99 });
});

test('a hex colour made only of digits is read as hex, not as a decimal number', () => {
  assert.equal(colorFamily('#808080'), 'grey');
  assert.deepEqual(colorToRgb('#123456'), { r: 0x12, g: 0x34, b: 0x56 });
  assert.equal(colorFamily('#123456'), 'blue');
});

test('unreadable values give null', () => {
  for (const v of [null, undefined, '', '   ', 'zzzzzz', '#12', '#1234567', 'not a colour', '#GGGGGG', NaN, {}]) {
    assert.equal(colorFamily(v), null, JSON.stringify(v));
  }
});

// ── Statistics ────────────────────────────────────────────────────────────────

const sess = (colors, extra = {}) => ({ colorAssociations: colors, ...extra });

test('statistics: counts, rankings and shares', () => {
  const st = computeColorStats([
    sess({ 'Bergamot EO': '#FFA500', 'Ambroxan': '#0000FF' }),
    sess({ 'Bergamot EO': '#FF7F50', 'Ambroxan': '#00FF00' }),
    sess({ 'Bergamot EO': '#FF0000' }),
    sess({}),
    sess({ 'Bergamot EO': '#FFFF00' }),
  ], MATERIALS);
  assert.equal(st.docsRead, 5);
  assert.equal(st.counted, 5);
  assert.equal(st.withColors, 4);
  const b = st.perMaterial['Bergamot EO'];
  assert.equal(b.n, 4);
  assert.deepEqual(b.ranking.map((r) => [r.family, r.count, r.pct]), [['orange', 2, 50], ['red', 1, 25], ['yellow', 1, 25]]);
  assert.equal(st.perMaterial['Ambroxan'].n, 2);
  assert.equal(st.perMaterial['Methyl Anthranilate'].n, 0);
  assert.deepEqual(st.perMaterial['Methyl Anthranilate'].ranking, []);
});

test('statistics: every session counts, including ones the master removed from the live board', () => {
  // active:false is what the Remove button sets after a workshop. The colours are still real data.
  const sessions = [
    sess({ Ambroxan: '#0000FF' }, { active: false }),
    sess({ Ambroxan: '#0000FF' }, { active: true }),
    sess({ Ambroxan: '#0000FF' }),
  ];
  const st = computeColorStats(sessions, MATERIALS);
  assert.equal(st.docsRead, 3);
  assert.equal(st.counted, 3);
  assert.equal(st.inactive, 1);
  assert.equal(st.perMaterial.Ambroxan.n, 3);
});

test('statistics: { activeOnly: true } still lets you count only sessions that were not removed', () => {
  const st = computeColorStats([
    sess({ Ambroxan: '#0000FF' }, { active: false }),
    sess({ Ambroxan: '#0000FF' }, { active: true }),
    sess({ Ambroxan: '#0000FF' }),
  ], MATERIALS, { activeOnly: true });
  assert.equal(st.counted, 2);
  assert.equal(st.inactive, 1);
  assert.equal(st.perMaterial.Ambroxan.n, 2);
});

test('statistics: with mostly removed sessions the sample is still the whole database', () => {
  // the real shape that exposed the bug: 49 removed, 2 active, 6 with no flag
  const sessions = [
    ...Array.from({ length: 49 }, () => sess({ 'Bergamot EO': '#FFA500' }, { active: false })),
    ...Array.from({ length: 2 }, () => sess({ 'Bergamot EO': '#FFA500' }, { active: true })),
    ...Array.from({ length: 6 }, () => sess({ Ambroxan: '#0000FF' })),
  ];
  assert.equal(computeColorStats(sessions, MATERIALS).perMaterial['Bergamot EO'].n, 51);
});

test('statistics: colours for other (older) materials are tallied, not analysed', () => {
  const st = computeColorStats([
    sess({ Geosmin: '#0A0B0C', Hedione: '#0D0E0F', 'Allyl Hexanoate': '#010203', Ambroxan: '#0000FF' }),
    sess({ Geosmin: '#0A0B0C' }),
  ], MATERIALS);
  assert.deepEqual(st.otherMaterials, { Geosmin: 2, Hedione: 1, 'Allyl Hexanoate': 1 });
  assert.ok(!('Geosmin' in st.perMaterial));
});

test('statistics: each session counts once per material, only for a readable colour', () => {
  const st = computeColorStats([
    sess({ Ambroxan: 'not a colour', 'Bergamot EO': '#FF0000', 'Geosmin': '#00FF00' }),
    sess({ Ambroxan: '' }),
    null,
  ], MATERIALS);
  assert.equal(st.perMaterial.Ambroxan.n, 0);
  assert.equal(st.perMaterial.Ambroxan.unreadable, 2);
  assert.equal(st.perMaterial['Bergamot EO'].n, 1);
  assert.equal(st.counted, 2);                    // null entries are read but never counted
  assert.ok(!('Geosmin' in st.perMaterial));      // only the four materials are analysed
});

test('statistics: old decimal colours are counted with the right family', () => {
  const st = computeColorStats([
    sess({ Ambroxan: '#' + 0xFF1976D2 }), sess({ Ambroxan: String(0xFF1976D2) }), sess({ Ambroxan: '#1976D2' }),
  ], MATERIALS);
  assert.deepEqual(st.perMaterial.Ambroxan.ranking.map((r) => [r.family, r.count]), [['blue', 3]]);
});

test('statistics: ties keep the fixed family order, so the ranking is deterministic', () => {
  const colors = [{ 'Bergamot EO': '#0000FF' }, { 'Bergamot EO': '#FF0000' }, { 'Bergamot EO': '#00FF00' }];
  const a = computeColorStats(colors.map((c) => sess(c)), MATERIALS).perMaterial['Bergamot EO'].ranking.map((r) => r.family);
  const b = computeColorStats([...colors].reverse().map((c) => sess(c)), MATERIALS).perMaterial['Bergamot EO'].ranking.map((r) => r.family);
  assert.deepEqual(a, ['red', 'green', 'blue']);
  assert.deepEqual(b, a);
});

// ── The page uses the same code ───────────────────────────────────────────────

function block(text) {
  const a = text.indexOf('// ── BEGIN color_family');
  const b = text.indexOf('// ── END color_family');
  assert.ok(a !== -1 && b !== -1, 'BEGIN/END markers present');
  return text.slice(a, b).split('\n').map((l) => l.trim()).filter(Boolean).join('\n');
}

test('osmi_master.html contains an identical copy of osmi_color_family.js', () => {
  assert.equal(block(html), block(pureSource));
});

// Runs the page's own popularity functions with injected data.
function pageStats() {
  const fn = (name) => {
    const start = html.indexOf(`function ${name}(`);
    assert.notEqual(start, -1, name);
    const open = html.indexOf('{', start);
    let depth = 0;
    for (let i = open; i < html.length; i++) {
      if (html[i] === '{') depth++;
      else if (html[i] === '}' && --depth === 0) return html.slice(start, i + 1);
    }
    throw new Error('unbalanced ' + name);
  };
  const code = `${pureSource.slice(pureSource.indexOf('const COLOR_FAMILIES'), pureSource.indexOf('// ── END'))}
    const COLOR_MATERIALS = ${JSON.stringify(MATERIALS)};
    const FEW_ANSWERS = 10;
    let _statsDocs = null, _statsCache = null, _statsDirty = true;
    const _sessions = new Map();
    ${fn('getColorStats')}
    ${fn('colorPopularity')}
    return {
      load(map) { _statsDocs = map; _statsDirty = true; },
      live: _sessions, dirty() { _statsDirty = true; },
      getColorStats, colorPopularity,
    };`;
  return new Function(code)();
}

test('page: nothing is shown before the statistics have loaded', () => {
  const p = pageStats();
  assert.equal(p.getColorStats(), null);
  assert.equal(p.colorPopularity('Ambroxan', '#0000FF'), null);
});

test('page: the share is for the same colour FAMILY, and the participant is included', () => {
  const p = pageStats();
  const docs = new Map();
  for (let i = 0; i < 9; i++) docs.set('d' + i, sess({ Ambroxan: i < 5 ? '#1976D2' : '#00FF00' }));   // 5 blue, 4 green
  p.load(docs);
  // a different blue shade is the same family; 5 of 9 sessions
  const pop = p.colorPopularity('Ambroxan', '#4A6FA5');
  assert.equal(pop.family, 'blue');
  assert.equal(pop.n, 9);
  assert.equal(pop.count, 5);
  assert.ok(Math.abs(pop.pct - (5 / 9) * 100) < 1e-9);
  assert.equal(pop.few, true);                    // fewer than 10 coloured sessions
});

test('page: a live participant overlays the cache, so their own choice counts at once', () => {
  const p = pageStats();
  const docs = new Map();
  for (let i = 0; i < 10; i++) docs.set('d' + i, sess({ Ambroxan: '#1976D2' }));
  p.load(docs);
  assert.equal(p.colorPopularity('Ambroxan', '#00FF00'), null);             // nobody chose green yet
  p.live.set('live1', sess({ Ambroxan: '#00FF00' }));                       // a new participant picks green
  p.dirty();
  const pop = p.colorPopularity('Ambroxan', '#00FF00');
  assert.equal(pop.n, 11);
  assert.equal(pop.count, 1);
  assert.equal(pop.few, false);
  // and a session already in the cache is replaced by its live version, not counted twice
  p.live.set('d0', sess({ Ambroxan: '#00FF00' }));
  p.dirty();
  assert.equal(p.getColorStats().perMaterial.Ambroxan.n, 11);
  assert.equal(p.colorPopularity('Ambroxan', '#00FF00').count, 2);
});

test('page: sessions removed from the live board keep counting (only active:true would be 2 of 57)', () => {
  const p = pageStats();
  const docs = new Map();
  for (let i = 0; i < 49; i++) docs.set('gone' + i, sess({ 'Bergamot EO': '#FFA500' }, { active: false }));
  p.load(docs);
  p.live.set('now1', sess({ 'Bergamot EO': '#0000FF' }));          // someone on the board right now
  p.dirty();
  assert.equal(p.getColorStats().perMaterial['Bergamot EO'].n, 50);
  assert.equal(p.colorPopularity('Bergamot EO', '#FF8800').count, 49);
});

test('page: only the four colour materials get a percentage', () => {
  const p = pageStats();
  p.load(new Map([['a', sess({ Geosmin: '#1976D2', Ambroxan: '#1976D2' })]]));
  assert.equal(p.colorPopularity('Geosmin', '#1976D2'), null);
  assert.ok(p.colorPopularity('Ambroxan', '#1976D2'));
});

// ── Reads, timing, and the panel ──────────────────────────────────────────────

test('exactly one getDocs of the sessions collection, repeated by a 5-minute timer, never per snapshot', () => {
  assert.equal((html.match(/getDocs\(/g) || []).length, 1);
  assert.match(html, /getDocs\(collection\(db, 'sessions'\)\)/);
  assert.match(html, /const STATS_REFRESH_MS = 5 \* 60 \* 1000;/);
  assert.match(html, /setInterval\(loadColorStats, STATS_REFRESH_MS\)/);
  // not called from the live listener
  const listener = html.slice(html.indexOf('onSnapshot(q, snap =>'), html.indexOf('// Colour popularity: one read now'));
  assert.ok(!listener.includes('loadColorStats'), 'the listener must not trigger a reload');
  assert.ok(!listener.includes('getDocs'), 'the listener must not read documents');
  assert.match(html, /collection, query, where, onSnapshot, getDocs,/, 'getDocs is imported');
});

test('the page no longer filters out removed sessions when counting', () => {
  assert.ok(!html.includes('markInactiveForStats'));
  assert.ok(!/computeColorStats\([^)]*activeOnly/.test(html), 'the page uses the default: count every session');
  assert.match(html, /that were removed from the live board \(active = false\)/);
});

test('the rest of the page is unchanged: one listener, the same three writes', () => {
  assert.equal((html.match(/onSnapshot\(/g) || []).length, 1);
  assert.equal((html.match(/updateDoc\(/g) || []).length, 3);
});

test('Data check panel is collapsible, closed by default, and the data is also logged', () => {
  assert.match(html, /let _dcOpen = false;/);
  assert.match(html, /<details class="dc" id="data-check"\$\{_dcOpen \? ' open' : ''\}>/);
  assert.match(html, /console\.log\('\[colour stats\] loaded', getColorStats\(\)\)/);
  for (const label of ['Sessions read from the database', 'With at least one colour', 'Coloured sessions', 'Families (count, share)']) {
    assert.ok(html.includes(label), label);
  }
});

test('the bottom panel lists the four materials in the fixed order, with n= and a "few answers" label', () => {
  assert.match(html, /COLOR_MATERIALS\.map\(mat => \{\s*const m = st\.perMaterial\[mat\];/);
  assert.match(html, /const FEW_ANSWERS\s*= 10;/);
  assert.match(html, /n=\$\{m\.n\}\$\{few \? ' · <span class="cp-few">few answers<\/span>' : ''\}/);
  assert.match(html, /then \$\{esc\(second\.family\)\} \$\{Math\.round\(second\.pct\)\}%/);
});

test('percentages appear above chosen colours in both the editor cards and the Overview', () => {
  assert.equal((html.match(/data-cp-mat="\$\{esc\(material\)\}"/g) || []).length, 2);
  assert.match(html, /applyColorPopularity\(gridEl\)/);
  assert.match(html, /if \(html === _overviewHtml\) \{ applyColorPopularity\(el\); return; \}/);
  assert.match(html, /body\.overview-on \.cp \{ flex: none;/, 'a compact strip in Overview mode');
});
