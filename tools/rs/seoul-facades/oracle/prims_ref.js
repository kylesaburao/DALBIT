// The primitives', shared pieces' and site's oracle (brief 64 package F2): runs the study's own sink, primitives, shared
// pieces and site functions on fixed inputs and writes tests/fixtures/prims_ref.json, which tests/prims_ref.rs reads.
// The study's code is read verbatim from the spec, sha256-checked, at its own lines 74-748: F, D2R, seed and rnd (74-77),
// the plan helpers and clipHP (79-142), the site data and functions (144-270: SITES 150, STADIUM 155, roofIn 202, roofS
// 209, envTop 214, envHits 219, siteEnv 224, stadiumBay 235), the sink and primitives (271-367: Tower 273, push 276, boxW
// 281, blob 284, tree 285, fbox 287, quad 296, prism 313, ring 335) and the shared pieces (369-748: eaveProf 370 to
// plantTerrace 738, collarSeat 539 among them). Matrix4 is a copy of oracle/harness.js's exact three.js r128 stand-in (harness.js runs when
// required, so it can't be imported).
// Each piece is recorded in draw order with the outermost helper on the stack, by this version's helper line ranges
// (HELPERS). Each case starts a new Tower; the cases share one random sequence from the study's start seed, and each
// records the seed it leaves. The study's SITES and STADIUM the cases run on are the crate's data/site.json, which the
// Rust test reads as its SiteData.
// Usage, from a scratch folder outside the repo, with no network (oracle/README.md "Rerun"):
//   node <crate>/oracle/prims_ref.js <scratch>/facade-3d.html <out-dir>
// then copy <out-dir>/prims_ref.json to <crate>/tests/fixtures/.
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm'), crypto = require('crypto');
// The line ranges below are this version's; another html is refused.
const SPEC_SHA256 = '35bffbaaa430f6580fa08fabdd7c3257cc20a5436f7187bdb788e01a2f121fa4';
const HTML = 'facade-3d.html';
const [SRC, OUT] = process.argv.slice(2);
if (!SRC || !OUT) { console.error('usage: node prims_ref.js <facade-3d.html> <out-dir>'); process.exit(2); }
const TEXT = fs.readFileSync(SRC);
const sha256 = crypto.createHash('sha256').update(TEXT).digest('hex');
if (sha256 !== SPEC_SHA256) { console.error('prims_ref: ' + SRC + ' has sha256 ' + sha256 + ', not the spec ' + SPEC_SHA256); process.exit(2); }
const L = TEXT.toString('utf8').split('\n');
const line = (a, b) => L.slice(a - 1, b).join('\n');
// The shared helpers' line ranges in this version (a piece's outermost helper names it).
const HELPERS = [[370, 372, 'eaveProf'], [373, 375, 'lipProf'], [376, 378, 'railProf'], [379, 383, 'band'], [384, 389, 'bracket'],
  [390, 390, 'hbar'], [391, 391, 'vbar'], [392, 392, 'vline'], [393, 396, 'frameBars'], [397, 407, 'diagBars'], [408, 413, 'gridBars'],
  [414, 422, 'ajaCell'], [423, 425, 'louvres'], [426, 435, 'loggia'], [436, 438, 'glassSlices'], [448, 468, 'collarGlass'],
  [472, 501, 'collar'], [502, 533, 'collarStop'], [539, 732, 'collarSeat'], [733, 737, 'seal'], [738, 748, 'plantTerrace'], [285, 285, 'tree']];

// ---- three.js r128 Matrix4, as oracle/harness.js has it ----
class Matrix4 {
  constructor() { this.elements = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]; }
  set(n11, n12, n13, n14, n21, n22, n23, n24, n31, n32, n33, n34, n41, n42, n43, n44) {
    const t = this.elements;
    t[0] = n11; t[4] = n12; t[8] = n13; t[12] = n14; t[1] = n21; t[5] = n22; t[9] = n23; t[13] = n24;
    t[2] = n31; t[6] = n32; t[10] = n33; t[14] = n34; t[3] = n41; t[7] = n42; t[11] = n43; t[15] = n44; return this;
  }
  makeTranslation(x, y, z) { return this.set(1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z, 0, 0, 0, 1); }
  makeScale(x, y, z) { return this.set(x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1); }
  makeRotationX(t) { const c = Math.cos(t), s = Math.sin(t); return this.set(1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0, 0, 0, 0, 1); }
  makeRotationY(t) { const c = Math.cos(t), s = Math.sin(t); return this.set(c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, 0, 0, 0, 1); }
  makeRotationZ(t) { const c = Math.cos(t), s = Math.sin(t); return this.set(c, -s, 0, 0, s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1); }
  multiply(m) { return this.multiplyMatrices(this, m); }
  multiplyMatrices(a, b) {
    const ae = a.elements.slice(), be = b.elements.slice(), te = this.elements;
    for (let r = 0; r < 4; r++) for (let c = 0; c < 4; c++) {
      let s = 0; for (let k = 0; k < 4; k++) s += ae[k * 4 + r] * be[c * 4 + k]; te[c * 4 + r] = s;
    }
    return this;
  }
}

// ---- the study's code, padded so stack line numbers are the html's ----
const sb = { Math, console, THREE: { Matrix4 } };
vm.createContext(sb);
vm.runInContext('\n'.repeat(73) + line(74, 748), sb, { filename: HTML });

// The outermost helper on the stack, among the study's frames.
function helperNow() {
  const o = Error.prepareStackTrace, lim = Error.stackTraceLimit;
  Error.prepareStackTrace = (e, cs) => cs; Error.stackTraceLimit = 60;
  const e = {}; Error.captureStackTrace(e); const cs = e.stack;
  Error.prepareStackTrace = o; Error.stackTraceLimit = lim;
  let helper = 'inline';
  for (const c of cs) {
    if (c.getFileName() !== HTML) continue;
    const ln = c.getLineNumber(), h = HELPERS.find(r => ln >= r[0] && ln <= r[1]);
    if (h) helper = h[2];
  }
  return helper;
}
// The pieces in draw order: wrappers on push, blob and quad (the study calls them by name or through the prototype).
sb.__ev = null;
sb.__helper = helperNow;
vm.runInContext(`
var __push = Tower.prototype.push;
Tower.prototype.push = function (mat) { __ev.push({ k: 'box', mat: mat, m: _m.elements.slice(), h: __helper() }); return __push.call(this, mat); };
var __blob = Tower.prototype.blob;
Tower.prototype.blob = function (mat, x, y, z, sx, sy, sz) { __ev.push({ k: 'blob', mat: mat, v: [x, y, z, sx, sy, sz], h: __helper() }); return __blob.apply(this, arguments); };
var __quad = quad, __T = null;
quad = function (b) {
  var h = __helper(), np = b.pos.length, nu = b.uv.length, mat = Object.keys(__T.tris).find(function (k) { return __T.tris[k] === b; });
  __quad.apply(null, arguments);
  for (var t = 0; t < 2; t++) {
    var o = np + t * 9;
    __ev.push({ k: 'tri', mat: mat, p: b.pos.slice(o, o + 9), n: b.nor.slice(o, o + 3), uv: b.uv.length > nu ? b.uv.slice(nu + t * 6, nu + t * 6 + 6) : null, h: h });
  }
};
`, sb, { filename: 'prims_ref.js' });
const data = { sites: vm.runInContext('SITES', sb), stadium: vm.runInContext('STADIUM', sb) };

// ---- the inputs ----
const P = p => ({ pts: p.map(q => [q[0], q[1]]), tags: p.tags ? p.tags.slice() : [] });
const polys = {};
polys.cham = sb.chamferRect(90, 70, 0.15, 30);
polys.inset = sb.offset(polys.cham, -12);
polys.rect = sb.rect(40, 30);
polys.big = sb.chamferRect(300, 220, 0.15, 0);
// the towers' collar outlines, with their keys and recesses (buildGust's B[0], buildNeedle's basePoly, buildGate's A)
const TOWER_BASES = { gust: [560, 430, 18], needle: [550, 550, 18], gate: [565, 395, 18] };
Object.entries(TOWER_BASES).forEach(([k, b]) => { polys[k] = sb.chamferRect(b[0], b[1], 0.15, 0); });
const bays = Object.fromEntries(Object.keys(TOWER_BASES).map(k => [k, sb.stadiumBay(k, polys[k])]));
polys.bayRing = bays.gust.ring;   // a ring with returns ('r') and an open run ('x')
const PROF = { eave: 'eaveProf', lip: 'lipProf', rail: 'railProf' };
const profOf = p => sb[PROF[p[0]]].apply(null, p.slice(1));
// Each case: the function (the study's name), its material, polygons by name, an edge of `cham` by index (or of a
// tower's collar outline, `bayEdge`), and the numeric arguments in the study's order. `every` keeps every n-th piece's
// numbers (and the last's); every piece's kind, key and helper are kept.
const CASES = [
  { fn: 'boxW', mat: 'stone', a: [1.5, 20, -3.25, 4, 5, 6] },
  { fn: 'blob', mat: 'canopy', a: [10, 30, -5, 9, 1.5, 9] },
  { fn: 'tree', a: [3, 40, 7, 6.5] },
  { fn: 'fbox', mat: 'oak', edge: 1, a: [12.5, 40, 3, 8, 5, 10, 0.3, -0.2, 0.15] },
  { fn: 'fbox', mat: 'bronze', edge: 0, a: [30, 80, 13, 36, 2.6, 4, 0, 0, 0] },
  { fn: 'fbox', mat: 'line', edge: 4, a: [5, 50, 11.8, 1.4, 70, 0.8, 0, 0.6, 0] },
  { fn: 'quad', mat: 'glassBox', q: [[0, 0, 0], [10, 0, 0], [10, 5, 2], [0, 5, 2]] },
  { fn: 'quad', mat: 'glassBox', q: [[0, 0, 0], [0, 0, 0], [10, 5, 2], [0, 5, 2]] },
  { fn: 'quad', mat: 'glassBox', q: [[1, 2, 3], [1, 2, 3], [1, 2, 3], [1, 2, 3]] },
  { fn: 'quad', mat: 'warm', q: [[0, 0, 0], [4, 0, 0], [4, 3, 0], [0, 3, 0]], uvs: [[0.1, 0.2], [0.3, 0.2], [0.3, 0.4], [0.1, 0.4]] },
  { fn: 'prism', mat: 'glass', pb: 'cham', pt: 'cham', a: [130, 1700], opt: { uv: 0 } },
  { fn: 'prism', mat: 'stone', pb: 'cham', pt: 'inset', a: [0, 12] },
  { fn: 'prism', mat: 'oak', pb: 'rect', pt: 'rect', a: [5, 9], opt: { caps: false } },
  { fn: 'prism', mat: 'warm', pb: 'rect', pt: 'rect', a: [2000, 2014], opt: { uv: 0.5 } },
  { fn: 'prism', mat: 'glass', pb: 'rect', pt: 'rect', a: [3000, 3014] },
  { fn: 'ring', mat: 'giwa', poly: 'cham', prof: ['eave', 10, 20, 15, 10, 30], a: [110, 80] },
  { fn: 'ring', mat: 'line', poly: 'rect', prof: ['lip', 6, 12, 8, 4], a: [300, 0] },
  { fn: 'ring', mat: 'rail', poly: 'inset', prof: ['rail', 5, 20, 15, 10], a: [650, 30], every: 3 },
  { fn: 'ring', mat: 'giwa', poly: 'bayRing', prof: ['eave', 10, 20, 15, 10, 30], a: [110, 80], every: 5 },
  { fn: 'band', poly: 'cham', a: [650, 14, 24, 18, 12, 90, 20], every: 3 },
  { fn: 'bracket', edge: 2, a: [20, 640, 1.2] },
  { fn: 'hbar', mat: 'bronze', edge: 0, a: [5, 40, 100, 2, 1.6, 1.2] },
  { fn: 'vbar', mat: 'oak', edge: 0, a: [20, 140, 100, 2, 1.6, 1.2] },
  { fn: 'vline', edge: 3, a: [7, 200, 260, 1.5] },
  { fn: 'frameBars', mat: 'dark', edge: 0, a: [2, 50, 300, 340, 1, 1.4, 1] },
  { fn: 'diagBars', mat: 'bronze', edge: 0, a: [4, 60, 400, 456, 9, 1.2, 1.1, 0.9] },
  { fn: 'gridBars', mat: 'oak', edge: 2, a: [3, 47, 500, 530, 8, 1, 0.9, 0.7] },
  { fn: 'ajaCell', mat: 'oak', edge: 0, a: [10, 600, 30, 28, 1.3, 0.8, 0.7] },
  { fn: 'louvres', edge: 0, a: [700, 728, 15, 0, 90] },
  { fn: 'loggia', edge: 0, a: [10, 70, 800, 900, 14] },
  { fn: 'glassSlices', poly: 'cham', ys: [130, 300, 300.3, 470, 650] },
  { fn: 'collarGlass', key: 'gate', a: [18] },
  { fn: 'collarStop', key: 'needle', a: [18] },
  { fn: 'collar', key: 'gust', a: [18], every: 10 },
  { fn: 'seal', edge: 0, a: [40, 2850, 2, 80] },
  { fn: 'plantTerrace', poly: 'cham', above: 'rect', a: [681, 12] },
  { fn: 'plantTerrace', poly: 'big', a: [1341, 8] }
];

const cham = sb.edges(polys.cham);
const seedStart = vm.runInContext('seed', sb);   // the study's start seed (html line 76)
const keys = o => Object.keys(o);
const cases = CASES.map(c => {
  const T = new sb.Tower(), a = c.a || [], f = c.edge === undefined ? null : cham[c.edge];
  sb.__ev = []; sb.__T = T;
  switch (c.fn) {
    case 'boxW': T.boxW.apply(T, [c.mat].concat(a)); break;
    case 'blob': T.blob.apply(T, [c.mat].concat(a)); break;
    case 'tree': T.tree.apply(T, a); break;
    case 'fbox': sb.fbox.apply(null, [T, c.mat, f].concat(a)); break;
    case 'quad': sb.quad.apply(null, [T.tb(c.mat)].concat(c.q, [c.uvs || null])); break;
    case 'prism': T.prism(c.mat, polys[c.pb], polys[c.pt], a[0], a[1], c.opt); break;
    case 'ring': T.ring(c.mat, polys[c.poly], a[0], profOf(c.prof), a[1]); break;
    case 'band': sb.band.apply(null, [T, polys[c.poly]].concat(a)); break;
    case 'bracket': case 'vline': case 'louvres': case 'loggia': case 'seal':
      sb[c.fn].apply(null, [T, f].concat(a)); break;
    case 'hbar': case 'vbar': case 'frameBars': case 'diagBars': case 'gridBars': case 'ajaCell':
      sb[c.fn].apply(null, [T, c.mat, f].concat(a)); break;
    case 'glassSlices': sb.glassSlices(T, polys[c.poly], c.ys); break;
    case 'collarGlass': sb.collarGlass(T, polys[c.key], bays[c.key], a[0]); break;
    case 'collarStop': sb.collarStop(T, sb.edges(polys[c.key])[bays[c.key].i], bays[c.key], a[0]); break;
    case 'collar': sb.collar(T, polys[c.key], c.key, a[0]); break;
    case 'plantTerrace': sb.plantTerrace(T, polys[c.poly], c.above ? polys[c.above] : null, a[0], a[1]); break;
    default: throw new Error('no case ' + c.fn);
  }
  const every = c.every || 1, last = sb.__ev.length - 1;
  const pieces = sb.__ev.map((e, i) => (i % every === 0 || i === last) ? e : { k: e.k, mat: e.mat, h: e.h });
  return Object.assign({}, c, { pieces, seed: vm.runInContext('seed', sb), count: T.count,
    keys: { boxes: keys(T.boxes), tris: keys(T.tris), blobs: keys(T.blobs) } });
});

// The profiles themselves, at the lifts the study gives them.
const profiles = [['eave', 10, 20, 15, 10, 30], ['lip', 10, 20, 15, 10], ['rail', 5, 20, 15, 10], ['eave', 14, 24, 18, 12, 20]]
  .map(p => ({ prof: p, at: [0, 0.25, 1, 1.35].map(lift => [lift, profOf(p)(lift)]) }));

// clipHP on the chamfered outline, each way through its middle and off it.
const clips = [[0, 0, 1, 0], [10, -5, 0, -1], [0, 0, 0.6, 0.8], [200, 0, 1, 0], [-200, 0, 1, 0]]
  .map(h => ({ h, out: P(sb.clipHP(polys.cham, h[0], h[1], h[2], h[3])) }));
// The envelope over plan points about the stadium (a grid round its root, past its roof and drum), and each tower's
// site map on study points at its base.
const G = data.stadium, env = [];
for (let x = G.root[0] - 360; x <= G.root[0] + 360; x += 60) for (let y = G.root[1] - 360; y <= G.root[1] + 360; y += 60) {
  env.push({ p: [x, y], roofIn: sb.roofIn(x, y), roofS: sb.roofS(x, y), envTop: sb.envTop(x, y), hits: [[0, 146], [100, 200], [60, 70]].map(r => sb.envHits(x, y, r[0], r[1])) });
}
const sites = Object.keys(TOWER_BASES).map(k => {
  const E = sb.siteEnv(k);
  const pts = [[0, 0], [300, -200], [-280, 215], [150, 400], [-400, -50]];
  return { key: k, pts: pts.map(q => ({ q, plan: E.plan(q[0], q[1]), local: E.local(E.plan(q[0], q[1])), top: E.top(q[0], q[1]), hits: E.hits(q[0], q[1], 0, 146) })) };
});
const bayOut = Object.entries(bays).map(([k, b]) => ({ key: k, i: b.i, n: b.n, j0: b.j0, j1: b.j1, ja: b.ja, jb: b.jb, h0: b.h0, h1: b.h1,
  ur0: b.ur0, ur1: b.ur1, r0: b.r0, r1: b.r1, ring: P(b.ring), o: P(b.O) }));

fs.mkdirSync(OUT, { recursive: true });
// The pieces' numbers at 6 decimals (the test's bound is 1e-4); the inputs stay exact. Infinities (an empty stretch,
// no envelope) are written as null.
const r6 = v => +v.toFixed(6);
cases.forEach(c => c.pieces.forEach(e => ['m', 'v', 'p', 'n', 'uv'].forEach(k => { if (e[k]) e[k] = e[k].map(r6); })));
profiles.forEach(p => p.at.forEach(a => { a[1] = a[1].map(q => q.map(r6)); }));
const out = { specSha256: sha256, seedStart, polys: Object.fromEntries(Object.entries(polys).map(([k, p]) => [k, P(p)])),
  towerBases: TOWER_BASES, profiles, clips, env, sites, bays: bayOut, cases };
fs.writeFileSync(path.join(OUT, 'prims_ref.json'), JSON.stringify(out, (k, v) => (typeof v === 'number' && !isFinite(v)) ? null : v) + '\n');
console.log('prims_ref', JSON.stringify(cases.map(c => [c.fn, c.pieces.length, c.seed])));
console.log('bays', JSON.stringify(bayOut.map(b => [b.key, b.i, b.n, b.j0, b.j1, b.ja, b.jb, b.h0, b.h1])));
