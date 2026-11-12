// The lit rooms on the glass faces' oracle (brief 64 package F8): runs the study's own lit-room textures and glass
// prisms on a few fixed polygons and writes tests/fixtures/rooms_faces.json, which tests/rooms_faces.rs reads.
// The study's code is read verbatim from the spec, sha256-checked, at its own lines: F, D2R, seed and rnd (74-77), rot2,
// chamferRect and rect (80-92), the sink's Tower and tb (245, 247), quad, UVU, UVV and prism (268-305), and LITGRID,
// litCells, litTexture and LIT (1063-1098), with stand-ins for the canvas, THREE.CanvasTexture and the renderer.
// The lit rectangles are the ones litTexture paints (each fillRect on a texture's canvas but the black ground) and each
// face's texture coordinates are the ones quad writes into the glass buffers; only the texture sampling is this file's:
// with flipY a canvas pixel (x, y) is texture (x / W, 1 - y / W), W the canvas side, and RepeatWrapping repeats the
// texture every whole unit. A lit rectangle on a face is the face's points whose coordinates fall in a repeat of a
// painted rectangle, clipped to the face; one with no area is not a room.
// Each glass face's four draws (its texture pick, uo, the room width's draw and vo's draw) are recorded through a
// wrapped rnd, and the face's uo, us and vo rebuilt from them by the study's own expressions are checked to give the
// buffer's texture coordinates exactly, with its run (the bottom edge lengths before it).
// Usage, from a scratch folder outside the repo, with no network (oracle/README.md "Rerun"):
//   node <crate>/oracle/rooms_ref.js <scratch>/facade-3d.html <out-dir>
// then copy <out-dir>/rooms_faces.json to <crate>/tests/fixtures/.
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm'), crypto = require('crypto');
// The line ranges below are this version's (main b6a96f5a4); another html is refused.
const SPEC_SHA256 = '35bffbaaa430f6580fa08fabdd7c3257cc20a5436f7187bdb788e01a2f121fa4';
const HTML = 'facade-3d.html';
const [SRC, OUT] = process.argv.slice(2);
if (!SRC || !OUT) { console.error('usage: node rooms_ref.js <facade-3d.html> <out-dir>'); process.exit(2); }
const TEXT = fs.readFileSync(SRC);
const sha256 = crypto.createHash('sha256').update(TEXT).digest('hex');
if (sha256 !== SPEC_SHA256) { console.error('rooms_ref: ' + SRC + ' has sha256 ' + sha256 + ', not the spec ' + SPEC_SHA256); process.exit(2); }
const L = TEXT.toString('utf8').split('\n');
const line = (a, b) => L.slice(a - 1, b).join('\n');

// ---- stand-ins: a canvas whose context keeps each fill with its style, and the three.js pieces litTexture touches ----
const canvases = [];
const document = {
  createElement() {
    const fills = [];
    const cv = { width: 0, height: 0, fills };
    let style = null;
    const g = { set fillStyle(v) { style = v; }, get fillStyle() { return style; }, fillRect(x, y, w, h) { fills.push({ x, y, w, h, style }); } };
    cv.getContext = () => g;
    canvases.push(cv);
    return cv;
  }
};
class CanvasTexture { constructor(cv) { this.image = cv; } }
const sb = { Math, console, document, THREE: { CanvasTexture, RepeatWrapping: 1000, sRGBEncoding: 3001 },
  renderer: { capabilities: { getMaxAnisotropy: () => 1 } } };
vm.createContext(sb);
const SRC_LINES = [[74, 77], [80, 92], [273, 273], [275, 275], [296, 333], [1293, 1328]];
vm.runInContext(SRC_LINES.map(([a, b]) => line(a, b)).join('\n'), sb, { filename: HTML });
const S = vm.runInContext('({ seed: function () { return seed; }, F: F, UVU: UVU, UVV: UVV, LIT: LIT, LITGRID: LITGRID, Tower: Tower, ' +
  'chamferRect: chamferRect, rect: rect })', sb);
const seedAfterLit = S.seed();

// ---- the draws: rnd wrapped so each glass face's four are kept ----
const draws = [];
vm.runInContext('var __rnd = rnd; rnd = function () { var x = __rnd(); __draw(x); return x; };', Object.assign(sb, { __draw: x => draws.push(x) }));

// A texture's painted lit rectangles: every fill but the black ground (the first, the whole canvas).
const W = S.LIT[0].image.width;
const lit = S.LIT.map((t, k) => {
  const fills = t.image.fills;
  if (fills[0].w !== W || fills[0].h !== W || fills[0].style !== '#000') throw new Error('texture ' + k + ': no black ground first');
  const grid = S.LITGRID[k];
  return fills.slice(1).map(f => {
    const tone = grid.tones.indexOf(f.style);
    if (tone < 0) throw new Error('texture ' + k + ': a fill in no tone ' + f.style);
    return { x0: f.x, x1: f.x + f.w, y0: f.y, y1: f.y + f.h, tone };
  });
});
// A painted rectangle's cell (its column and row on the grid) and blind, for the record.
const PX = W / 256;
const cellOf = (f, k) => { const c = Math.floor(f.x0 / PX), r = Math.floor(f.y0 / PX), g = S.LITGRID[k]; return { c, r, blind: g.blind[r * 256 + c], tone: g.tone[r * 256 + c] }; };

// ---- the cases: glass prisms on fixed polygons, one Tower, one random sequence after the textures ----
const CASES = [
  { poly: S.chamferRect(560, 430, 0.15, 0), y0: 130.5, y1: 228.3 },
  { poly: S.chamferRect(445, 340, 0.15, 90), y0: 2045, y1: 2101 },
  { poly: S.rect(30, 20), y0: 0, y1: 3000 },
  { poly: S.chamferRect(140, 140, 0.2929, 45), y0: 1490, y1: 1560.7 },
  { poly: S.chamferRect(320, 260, 0.2, -30), y0: 700.2, y1: 790 }
];
const T = new S.Tower();
const faces = [];
CASES.forEach((cs, ci) => {
  const before = {};
  ['glass0', 'glass1', 'glass2'].forEach(k => { before[k] = T.tris[k] ? T.tris[k].pos.length : 0; });
  draws.length = 0;
  T.prism('glass', cs.poly, cs.poly, cs.y0, cs.y1, { uv: 0 });
  const n = cs.poly.length;
  if (draws.length !== 4 * n) throw new Error('case ' + ci + ': ' + draws.length + ' draws for ' + n + ' faces');
  // the faces in draw order: each face's quad is the next 18 positions of the key its first draw picked
  const at = Object.assign({}, before);
  let run = 0;
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n, a = cs.poly[i], b = cs.poly[j], Lf = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const [d0, d1, d2, d3] = draws.slice(4 * i, 4 * i + 4);
    const tex = Math.max(0, Math.min(2, Math.round(cs.y1 / 1500 + (d0 - 0.5) * 1.3)));
    const uo = d1, us = S.UVU * (0.8 + d2 * 0.5), vo = Math.floor(d3 * 256) / 256;
    const key = 'glass' + tex, buf = T.tris[key], p = at[key];
    const pos = buf.pos.slice(p, p + 18), uv = buf.uv.slice(p / 3 * 2, p / 3 * 2 + 12);
    at[key] = p + 18;
    // quad's six corners are 0, 1, 2, 0, 2, 3 of [a y0, b y0, b y1, a y1]
    const want = [[uo + run * us, cs.y0 * S.UVV + vo], [uo + (run + Lf) * us, cs.y0 * S.UVV + vo], [uo + (run + Lf) * us, cs.y1 * S.UVV + vo], [uo + run * us, cs.y1 * S.UVV + vo]];
    [0, 1, 2, 0, 2, 3].forEach((q, v) => {
      if (uv[2 * v] !== want[q][0] || uv[2 * v + 1] !== want[q][1]) throw new Error('case ' + ci + ' face ' + i + ': uv ' + v + ' is not the rebuilt one');
    });
    if (pos[0] !== a[0] || pos[1] !== cs.y0 || pos[2] !== a[1] || pos[3] !== b[0] || pos[5] !== b[1] || pos[7] !== cs.y1) {
      throw new Error('case ' + ci + ' face ' + i + ': the quad is not the face');
    }
    faces.push({ ci, i, tex, a, b, y0: cs.y0, y1: cs.y1, uo, us, vo, run, L: Lf, uv: [uv[0], uv[1], uv[2], uv[3], uv[4], uv[5], uv[10], uv[11]] });
    run += Lf;
  }
});
const seedEnd = S.seed();

// ---- the lookup: each painted rectangle's repeats that meet the face, mapped back through the face's texture coordinates ----
const cover = { uWrap: 0, vWrap: 0, tex: [0, 0, 0], blinded: 0, cutLeft: 0, cutRight: 0, cutBottom: 0, cutTop: 0 };
faces.forEach(f => {
  // the face's texture coordinates are affine in (s, y): u from the bottom corners, v from the left ones
  const [ua, va, ub, , , vt] = f.uv;
  const sOf = u => (u - ua) / (ub - ua) * f.L, yOf = v => f.y0 + (v - va) / (vt - va) * (f.y1 - f.y0);
  const uLo = Math.min(ua, ub), uHi = Math.max(ua, ub), vLo = Math.min(va, vt), vHi = Math.max(va, vt);
  if (Math.floor(uLo) !== Math.floor(uHi)) cover.uWrap++;
  if (Math.floor(vLo) !== Math.floor(vHi)) cover.vWrap++;
  cover.tex[f.tex]++;
  const rooms = [];
  lit[f.tex].forEach(p => {
    const pu0 = p.x0 / W, pu1 = p.x1 / W, pv0 = 1 - p.y1 / W, pv1 = 1 - p.y0 / W;   // flipY: the canvas top is v = 1
    for (let m = Math.floor(uLo - pu1); m <= Math.ceil(uHi - pu0); m++) {
      for (let k = Math.floor(vLo - pv1); k <= Math.ceil(vHi - pv0); k++) {
        const sa = Math.max(0, sOf(pu0 + m)), sb2 = Math.min(f.L, sOf(pu1 + m));
        const ya = Math.max(f.y0, yOf(pv0 + k)), yb = Math.min(f.y1, yOf(pv1 + k));
        if (!(sb2 > sa && yb > ya)) continue;
        const cell = cellOf(p, f.tex);
        if (cell.tone !== p.tone) throw new Error('a fill not on its cell');
        if (sa === 0) cover.cutLeft++;
        if (sb2 === f.L) cover.cutRight++;
        if (ya === f.y0) cover.cutBottom++;
        if (yb === f.y1) cover.cutTop++;
        if (cell.blind) cover.blinded++;
        const at = s => [f.a[0] + (f.b[0] - f.a[0]) * s / f.L, f.a[1] + (f.b[1] - f.a[1]) * s / f.L];
        rooms.push({ tone: p.tone, blind: cell.blind, s: [sa, sb2], y: [ya, yb], p0: at(sa), p1: at(sb2) });
      }
    }
  });
  rooms.sort((x, y) => x.y[0] - y.y[0] || x.s[0] - y.s[0]);
  f.rooms = rooms;
});

const out = {
  note: 'rooms_ref.js: per glass face (prism faces in draw order) its inputs and its lit rooms, bottom row first and along the bottom edge within a row; ' +
    's along the bottom edge from a, y up; p0 and p1 the plan points at s[0] and s[1]',
  specSha256: sha256, seedStart: 20261111, seedAfterLit, seedEnd,
  faces: faces.map(f => ({ tex: f.tex, a: f.a, b: f.b, y0: f.y0, y1: f.y1, uo: f.uo, us: f.us, vo: f.vo, run: f.run, rooms: f.rooms }))
};
fs.mkdirSync(OUT, { recursive: true });
fs.writeFileSync(path.join(OUT, 'rooms_faces.json'), JSON.stringify(out) + '\n');
console.log('rooms_ref', JSON.stringify({ faces: faces.length, rooms: faces.reduce((n, f) => n + f.rooms.length, 0), seedAfterLit, seedEnd, cover }));
