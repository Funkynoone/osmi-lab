// Colour families and colour popularity, as pure functions.
//
// The page osmi_master.html contains an IDENTICAL copy of the block below (between
// the BEGIN/END markers); web_tests/color_family.test.js fails if the two differ.
// Edit both together.

// ── BEGIN color_family ──────────────────────────────────────────────────────────
// Colour families.
//
// A stored colour is read as RGB, converted to HSL, and then everything is
// compared as WHOLE numbers: hue in whole degrees (0-359), saturation S and
// lightness L in whole percent. Rounding first means a colour that sits on a
// boundary is always decided the same way, whatever tiny float differences the
// conversion produces. Boundaries are half-open: a hue exactly on a boundary
// belongs to the family that STARTS there (hue 45 is yellow, hue 44 is orange).
// The red range wraps round (345-359 and 0-14).
//
// Checked in this order, the first match wins:
//   1. black   L <= 11                                  (very dark)
//   2. white   L >= 93, or (L >= 85 and S < 20)         (very light)
//   3. grey    S < 12                                   (very low saturation)
//   4. brown   hue 15-49 (orange / yellow-orange) and (L < 45, or (S < 50 and L < 70)),
//              or a red hue (345-359, 0-14) that is both muted and dark:
//              S < 65 and L < 45                        (dark or muted orange / red)
//   5. otherwise by hue:
//        red     hue 345-359 or 0-14  (but L >= 75 gives pink: pastel red)
//        orange  hue 15-44
//        yellow  hue 45-69
//        green   hue 70-164
//        blue    hue 165-254          (no separate teal family: the blue-green band,
//                                      hue 165-189 - turquoise, teal, cyan - counts as
//                                      blue; only green-leaning hues below 165 stay green)
//        purple  hue 255-299          (and hue 300-329 when L < 35: dark magenta)
//        pink    hue 300-344
//
// Stored formats read: "#RRGGBB" (current), "RRGGBB", "#AARRGGBB" (alpha ignored),
// and decimal ARGB integers with or without a leading "#" (older app versions).
// Decimal is only recognised at 9-10 digits, so an all-digit hex colour such as
// #808080 is read as hex. Anything unreadable gives null.
const COLOR_FAMILIES = ['red', 'orange', 'yellow', 'green', 'blue',
  'purple', 'pink', 'brown', 'grey', 'black', 'white'];

// One representative display colour per family.
const FAMILY_COLORS = {
  red: '#D32F2F', orange: '#F57C00', yellow: '#FDD835', green: '#388E3C',
  blue: '#1976D2', purple: '#7B1FA2', pink: '#EC407A',
  brown: '#795548', grey: '#9E9E9E', black: '#111111', white: '#F5F5F5',
};

function colorToRgb(value) {
  if (value === null || value === undefined) return null;
  let s = String(value).trim();
  if (s.startsWith('#')) s = s.slice(1);
  let n;
  if (/^\d{9,10}$/.test(s))              n = parseInt(s, 10) & 0xFFFFFF;  // decimal ARGB
  else if (/^[0-9a-fA-F]{8}$/.test(s))   n = parseInt(s, 16) & 0xFFFFFF;  // AARRGGBB
  else if (/^[0-9a-fA-F]{6}$/.test(s))   n = parseInt(s, 16);             // RRGGBB
  else return null;
  return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
}

// -> { H: 0-359, S: 0-100, L: 0-100 }, all whole numbers.
function rgbToHsl(rgb) {
  const R = rgb.r / 255, G = rgb.g / 255, B = rgb.b / 255;
  const max = Math.max(R, G, B), min = Math.min(R, G, B), d = max - min;
  const l = (max + min) / 2;
  let h = 0, s = 0;
  if (d !== 0) {
    s = d / (1 - Math.abs(2 * l - 1));
    if (max === R)      h = ((G - B) / d) % 6;
    else if (max === G) h = (B - R) / d + 2;
    else                h = (R - G) / d + 4;
    h *= 60;
    if (h < 0) h += 360;
  }
  return { H: Math.round(h) % 360, S: Math.round(s * 100), L: Math.round(l * 100) };
}

function colorFamily(value) {
  const rgb = colorToRgb(value);
  if (!rgb) return null;
  const { H, S, L } = rgbToHsl(rgb);
  if (L <= 11) return 'black';
  if (L >= 93 || (L >= 85 && S < 20)) return 'white';
  if (S < 12) return 'grey';
  const redHue = H >= 345 || H < 15;
  if (H >= 15 && H < 50 && (L < 45 || (S < 50 && L < 70))) return 'brown';
  if (redHue && S < 65 && L < 45) return 'brown';
  if (redHue) return L >= 75 ? 'pink' : 'red';
  if (H < 45)  return 'orange';
  if (H < 70)  return 'yellow';
  if (H < 165) return 'green';
  if (H < 255) return 'blue';
  if (H < 300) return 'purple';
  if (H < 330 && L < 35) return 'purple';
  return 'pink';
}

// Colour popularity per material. `sessions` is a list of session documents.
// By default EVERY session counts: `active: false` only means the master removed the
// participant from the live board after a workshop, the colours are still real data.
// Pass { activeOnly: true } to count only sessions that were not removed.
// A session counts once per material, and only when it has a readable colour for that
// material (unreadable values are counted separately). Colours stored for other
// materials (older app versions) are tallied in `otherMaterials`. `ranking` is most
// chosen first; ties keep the order of COLOR_FAMILIES.
function computeColorStats(sessions, materials, opts) {
  const activeOnly = !!(opts && opts.activeOnly);
  const perMaterial = {};
  for (const m of materials) perMaterial[m] = { n: 0, unreadable: 0, families: {} };
  const otherMaterials = {};
  let docsRead = 0, counted = 0, inactive = 0, withColors = 0;
  for (const s of sessions) {
    docsRead++;
    if (!s) continue;
    if (s.active === false) {
      inactive++;
      if (activeOnly) continue;
    }
    counted++;
    const colors = s.colorAssociations || {};
    for (const k of Object.keys(colors)) {
      if (!materials.includes(k)) otherMaterials[k] = (otherMaterials[k] || 0) + 1;
    }
    let any = false;
    for (const m of materials) {
      if (!Object.prototype.hasOwnProperty.call(colors, m)) continue;
      const fam = colorFamily(colors[m]);
      if (!fam) { perMaterial[m].unreadable++; continue; }
      perMaterial[m].n++;
      perMaterial[m].families[fam] = (perMaterial[m].families[fam] || 0) + 1;
      any = true;
    }
    if (any) withColors++;
  }
  for (const m of materials) {
    const p = perMaterial[m];
    p.ranking = COLOR_FAMILIES
      .filter((f) => p.families[f])
      .map((f) => ({ family: f, count: p.families[f], pct: (p.families[f] / p.n) * 100 }))
      .sort((a, b) => b.count - a.count);
  }
  return { docsRead, counted, inactive, withColors, otherMaterials, perMaterial };
}
// ── END color_family ────────────────────────────────────────────────────────────

if (typeof module !== 'undefined' && module.exports) {
  module.exports = { COLOR_FAMILIES, FAMILY_COLORS, colorToRgb, rgbToHsl, colorFamily, computeColorStats };
}
