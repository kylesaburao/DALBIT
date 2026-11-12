// The kernel's oracle (brief 64 package F1): runs the study's own kernel code and writes the fixtures the kernel_*
// tests read: kernel_rng.json (the first draws of rnd), kernel_math.json (Math.round, Math.hypot and Math.pow cases),
// kernel_mat4.json (Matrix4 compositions as boxW and fbox make them) and kernel_poly.json (every plan polygon, edge
// list, offset, clip and stack the three towers' setup lines compute, with rot2, insidePoly and fpt cases).
// The study's code is read verbatim from the spec, sha256-checked, at its own lines: 74-77 (F, D2R, seed, rnd), 79-133
// (rot2 80, chamferRect 81, rect 88, edges 93, offset 103, clipX 113, insidePoly 128, fpt 133) and 411-419 (stack).
// Matrix4 is a copy of oracle/harness.js's exact three.js r128 stand-in (harness.js runs when required, so it can't
// be imported).
// Usage, from a scratch folder outside the repo, with no network (oracle/README.md "Rerun"):
//   node <crate>/oracle/kernel_ref.js <scratch>/facade-3d.html <out-dir>
// then copy <out-dir>/kernel_*.json to <crate>/tests/fixtures/.
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm'), crypto = require('crypto');
// The line ranges below are this version's; another html is refused.
const SPEC_SHA256 = '35bffbaaa430f6580fa08fabdd7c3257cc20a5436f7187bdb788e01a2f121fa4';
const [SRC, OUT] = process.argv.slice(2);
if (!SRC || !OUT) { console.error('usage: node kernel_ref.js <facade-3d.html> <out-dir>'); process.exit(2); }
const TEXT = fs.readFileSync(SRC);
const sha256 = crypto.createHash('sha256').update(TEXT).digest('hex');
if (sha256 !== SPEC_SHA256) { console.error('kernel_ref: ' + SRC + ' has sha256 ' + sha256 + ', not the spec ' + SPEC_SHA256); process.exit(2); }
const L = TEXT.toString('utf8').split('\n');
const line = (a, b) => L.slice(a - 1, b).join('\n');

const sb = { Math, console };
vm.createContext(sb);
const K = vm.runInContext(line(74, 133) + '\n' + line(439, 447) + `
;({ F: F, D2R: D2R, rnd: rnd, seed: function () { return seed; }, rot2: rot2, chamferRect: chamferRect, rect: rect,
   edges: edges, offset: offset, clipX: clipX, insidePoly: insidePoly, fpt: fpt, stack: stack })`, sb, { filename: 'facade-3d.html' });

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

const write = (name, obj) => fs.writeFileSync(path.join(OUT, name), JSON.stringify(obj) + '\n');
fs.mkdirSync(OUT, { recursive: true });

// ---- rnd: the first draws from the start seed ----
const DRAWS = 1000, seedStart = K.seed(), seeds = [], draws = [];
for (let i = 0; i < DRAWS; i++) { draws.push(K.rnd()); seeds.push(K.seed()); }
write('kernel_rng.json', { specSha256: sha256, seedStart, seeds, draws });

// ---- Math: round (halves, signed zeros' neighbours, the largest below a half, past 2^53's halves), hypot, pow ----
const round = [0.5, 1.5, 2.5, -0.5, -1.5, -2.5, -0.2, 0.2, -0.7, 0.7, 0.49999999999999994, -0.49999999999999994,
  4503599627370495.5, 4503599627370497, -4503599627370495.5, 9.5, -9.5, 1e300, -1e300, 2.4999, 1210.5, 13.000000001]
  .map(x => [x, Math.round(x)]);
const hypot = [[3, 4], [1e-3, 2e-3], [270.2, -12.75], [0, 0], [-58.5, 0], [1, 2, 2], [0.3, -0.4, 1.2], [412.5, 3.75], [5, 12, 0]]
  .map(a => [a, Math.hypot.apply(null, a)]);
const pow = [[0.5, 2.2], [0.25, 1.6], [0.999, 2.2], [1e-6, 1.6], [0.123456789, 2.2], [0.987654321, 1.6]].map(a => [a, Math.pow(a[0], a[1])]);
write('kernel_math.json', { specSha256: sha256, round, hypot, pow });

// ---- plan polygons (the towers' setup lines) ----
const P = p => ({ pts: p.map(q => [q[0], q[1]]), tags: p.tags ? p.tags.slice() : [] });
const E = p => K.edges(p).map(f => ({ i: f.i, a: f.a, b: f.b, e: f.e, n: f.n, L: f.L, tag: f.tag, prev: f.prev.i, next: f.next.i }));
const chamfers = [], offsets = [], clips = [], stacks = [], rects = [];
const cham = (w, d, share, rot, site) => { const p = K.chamferRect(w, d, share, rot); chamfers.push({ site, w, d, share, rot, poly: P(p), edges: E(p) }); return p; };
const off = (p, d, site) => { const o = K.offset(p, d); offsets.push({ site, poly: P(p), d, out: P(o) }); return o; };
const stk = (yb, yt, target, mid, site) => { const s = K.stack(yb, yt, target, mid); stacks.push({ site, yb, yt, target, plantMid: !!mid, tiers: s.tiers, plants: s.plants }); };
// GUST (lines 752-765, 817, 833 with plantTerrace's 741, stadiumBay's collar ring 261 on block 0)
const JT = 2092;
const B = [{ w: 560, d: 430, y0: 0, y1: 680, rot: 0, tf: 12, rec: 18 }, { w: 530, d: 410, y0: 680, y1: 1340, rot: 30, tf: 11, rec: 15 },
  { w: 495, d: 385, y0: 1340, y1: 2000, rot: 60, tf: 9, rec: 12 }, { w: 445, d: 340, y0: JT, y1: 3000, rot: 90, tf: 8, rec: 10, mid: 1 }];
B.forEach(b => { b.poly = cham(b.w, b.d, 0.15, b.rot, 759); });
const J = off(B[2].poly, -30, 760);
B.forEach((b, k) => {
  off(b.poly, -b.rec, 762);
  const yb = k === 0 ? 130 : (k === 3 ? b.y0 + 6 : b.y0), bandY = b.y1 - 30, plantY = bandY - (k === 3 ? 56 : 28);
  stk(yb, plantY, b.tf * K.F, b.mid, 765);
  if (k === 3) off(b.poly, -1, 817);
  if (k < 3) { off(b.poly, -10, 741); off(k < 2 ? B[k + 1].poly : J, 12, 741); }
});
off(B[0].poly, 25, 261);
// NEEDLE (lines 869-879, 999, 1018, 875 with stadiumBay's 261)
const side = y => 550 - 120 * y / 3000, sh = y => 0.15 + 0.1429 * y / 3000, REC = [18, 14, 11, 8];
for (let k = 0; k < 20; k++) { const y0 = k * 150; off(cham(side(y0), side(y0), sh(y0), 0, 877), -REC[Math.floor(k / 5)], 879); }
[470, 400, 320].forEach(w => off(cham(w, w, 0.2929, 0, 999), -8, 999));
cham(140, 140, 0.2929, 0, 1018); cham(170, 170, 0.2929, 0, 1018);
off(cham(550, 550, 0.15, 0, 875), 25, 261);
// SKY GATE (lines 1028-1038, 261 on A) and the park's roof (1204-1206, before its translation)
const A = cham(565, 395, 0.15, 0, 1028), Bp = cham(540, 375, 0.15, 0, 1028);
const segs = [{ poly: A, y0: 130, y1: 1000, rec: 18, mid: 1, band: 1 }, { poly: Bp, y0: 1000, y1: 1700, rec: 14, band: 1 },
  { x0: -162.5, keepLess: true, y0: 1700, y1: 2560, rec: 11, mid: 1 }, { x0: 162.5, keepLess: false, y0: 1700, y1: 2560, rec: 11, mid: 1 }];
segs.forEach(s => {
  if (!s.poly) { s.poly = K.clipX(Bp, s.x0, s.keepLess); clips.push({ site: 1032, poly: P(Bp), x0: s.x0, keepLess: s.keepLess, out: P(s.poly), edges: E(s.poly) }); }
  off(s.poly, K.edges(s.poly).map(f => f.tag === 'i' ? -1.5 : -s.rec), 1037);
  const bandY = s.band ? s.y1 - 30 : s.y1;
  stk(s.y0, bandY - 28, 10 * K.F, s.mid, 1038);
});
off(A, 25, 261);
off(cham(13.5, 13.5, 0.14, 0, 1204), -1.2, 1206);
// buildGeneric (line 1270)
[[420, 420]].forEach(([w, d]) => { const p = K.rect(w, d); rects.push({ site: 1270, w, d, poly: P(p), edges: E(p) }); });
// rot2, and insidePoly and fpt on four of the polygons (`polys`), on points drawn from the sequence (after the draws above)
const rot2 = [], inside = [], fpt = [];
for (let i = 0; i < 12; i++) { const p = [K.rnd() * 600 - 300, K.rnd() * 600 - 300], a = (K.rnd() * 360 - 180) * K.D2R; rot2.push({ p, a, out: K.rot2(p, a) }); }
[B[1].poly, J, A, segs[2].poly].forEach((p, pi) => {
  for (let i = 0; i < 16; i++) { const x = K.rnd() * 700 - 350, z = K.rnd() * 700 - 350; inside.push({ poly: pi, x, z, inside: K.insidePoly(p, x, z) }); }
  K.edges(p).forEach(f => { const u = K.rnd() * f.L, d = K.rnd() * 40 - 20; fpt.push({ poly: pi, edge: f.i, u, d, out: K.fpt(f, u, d) }); });
});
write('kernel_poly.json', { specSha256: sha256, F: K.F, D2R: K.D2R, chamfers, rects, offsets, clips, stacks, rot2, inside,
  polys: [B[1].poly, J, A, segs[2].poly].map(P), fpt });

// ---- Matrix4: boxW's T·S (line 282) and fbox's basis·T·[Rx]·[Rz]·[Ry]·S (lines 288-293) on the towers' edges ----
const mats = [];
const angles = [0, 0.12, -0.3, 0.5 * Math.PI, 1.1];
const pick = arr => arr[Math.floor(K.rnd() * arr.length)];
[B[0].poly, B[1].poly, Bp, segs[3].poly].forEach(p => K.edges(p).forEach(f => {
  const basis = [f.e[0], 0, f.n[0], f.a[0], 0, 1, 0, 0, f.e[1], 0, f.n[1], f.a[1], 0, 0, 0, 1];
  const t = [K.rnd() * f.L, K.rnd() * 3000, K.rnd() * 30 - 15], pitch = pick(angles), lean = pick(angles), yaw = pick(angles);
  const s = [K.rnd() * 20 + 0.5, K.rnd() * 200 + 1, K.rnd() * 5 + 0.2];
  const m = new Matrix4(), q = new Matrix4();
  m.set.apply(m, basis);
  m.multiply(q.makeTranslation(t[0], t[1], t[2]));
  if (pitch) m.multiply(q.makeRotationX(pitch));
  if (lean) m.multiply(q.makeRotationZ(lean));
  if (yaw) m.multiply(q.makeRotationY(yaw));
  m.multiply(q.makeScale(s[0], s[1], s[2]));
  mats.push({ kind: 'fbox', basis, t, pitch, lean, yaw, s, m: m.elements.slice() });
}));
for (let i = 0; i < 8; i++) {
  const t = [K.rnd() * 400 - 200, K.rnd() * 3000, K.rnd() * 400 - 200], s = [K.rnd() * 50 + 1, K.rnd() * 10 + 1, K.rnd() * 50 + 1];
  const m = new Matrix4(), q = new Matrix4();
  m.makeTranslation(t[0], t[1], t[2]); m.multiply(q.makeScale(s[0], s[1], s[2]));
  mats.push({ kind: 'boxW', basis: null, t, pitch: 0, lean: 0, yaw: 0, s, m: m.elements.slice() });
}
write('kernel_mat4.json', { specSha256: sha256, mats });
console.log('kernel_ref', JSON.stringify({ draws: seeds.length, round: round.length, hypot: hypot.length, pow: pow.length,
  chamfers: chamfers.length, offsets: offsets.length, clips: clips.length, stacks: stacks.length, mats: mats.length, seedEnd: K.seed() }));
