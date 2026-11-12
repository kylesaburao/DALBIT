// Headless runner for facade-3d.html (the spec at recorder.js's SPEC_SHA256): runs the study's own geometry code (recorder.js's
// GEOMETRY lines verbatim, same line numbers), then the lit-room textures (LIT_DEFS and LIT_CALLS verbatim, which consume
// rnd()) and the towers in the study's build order, with an exact three.js r128 Matrix4 and stubs for the rest of
// three.js and the DOM.
// Usage: node harness.js <facade-3d.html> <out-dir>   (oracle/README.md)
'use strict';
const fs = require('fs'), vm = require('vm'), crypto = require('crypto');
// recorder.js holds the spec's sha256 and its line ranges; tris.js and rooms.js extend its report.
require('./tris.js'); require('./rooms.js'); const rec = require('./recorder.js');
const { SPEC_SHA256, GEOMETRY, LIT_DEFS, LIT_CALLS } = rec;
const [SRC, OUT] = process.argv.slice(2);
if (!SRC || !OUT) { console.error('usage: node harness.js <facade-3d.html> <out-dir>'); process.exit(2); }
const TEXT = fs.readFileSync(SRC);
const sha256 = crypto.createHash('sha256').update(TEXT).digest('hex');
if (sha256 !== SPEC_SHA256) { console.error('harness: ' + SRC + ' has sha256 ' + sha256 + ', not the spec ' + SPEC_SHA256); process.exit(2); }
const L = TEXT.toString('utf8').split('\n');
const line = (a, b) => L.slice(a - 1, b).join('\n');

// ---- minimal three.js r128 stand-ins (Matrix4 exact) ----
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
class Any { constructor() { } }
// ceilingArt (line 1034) writes its export data to the mesh's userData.
class Mesh { constructor() { this.userData = {}; } }
const THREE = {
  Matrix4, CanvasTexture: Any, BufferGeometry: class { setAttribute() { } }, Float32BufferAttribute: Any,
  MeshBasicMaterial: Any, Mesh, sRGBEncoding: 1, NearestFilter: 1, RepeatWrapping: 1
};
// One 2D context for every canvas: it counts fills and hands each fill, with its fill style, to rooms.js.
const ctx2d = {
  fills: 0, style: null, onFill: null,
  fillRect(x, y, w, h) { this.fills++; if (this.onFill) this.onFill(x, y, w, h, this.style); },
  set fillStyle(v) { this.style = v; }
};
const canv = [];
const document = {
  getElementById: () => ({ textContent: '' }),
  createElement: () => { canv.push(ctx2d.fills); return { width: 0, height: 0, getContext: () => ctx2d }; }
};
const sandbox = { THREE, document, window: { THREE }, Math, console, Object, Array, JSON, Float32Array, Int8Array, Uint8Array, Error };

// ---- the study's code, padded so stack line numbers are the html's ----
let code = '\n'.repeat(GEOMETRY[0] - 1) + line(...GEOMETRY) + '\n' + `
var renderer = { capabilities: { getMaxAnisotropy: function () { return 1; } } };
var REC = __rec;
REC.seedStart = seed;
REC.specData = { SITES: SITES, STADIUM: STADIUM };
var _push = Tower.prototype.push;
Tower.prototype.push = function (mat) { REC.box(this, mat, _m.elements.slice()); return _push.call(this, mat); };
var _blob = Tower.prototype.blob;
Tower.prototype.blob = function (mat, x, y, z, sx, sy, sz) { REC.blob(this, mat, [x, y, z, sx, sy, sz]); return _blob.apply(this, arguments); };
var _prism = Tower.prototype.prism;
Tower.prototype.prism = function (mat, pb, pt, y0, y1, opt) { REC.begin('prism', this, mat, { n: pb.length, per: pb.reduce(function (a, q, i) { var r = pb[(i + 1) % pb.length]; return a + Math.hypot(r[0] - q[0], r[1] - q[1]); }, 0), tapered: JSON.stringify(pb) !== JSON.stringify(pt), y0: y0, y1: y1, uv: opt && opt.uv }); var r = _prism.apply(this, arguments); REC.end(); return r; };
var _ring = Tower.prototype.ring;
Tower.prototype.ring = function (mat, poly, y, prof, liftLen) { REC.begin('ring', this, mat, { n: poly.length, y: y, liftLen: liftLen }); var r = _ring.apply(this, arguments); REC.end(); return r; };
var _rnd = rnd;
rnd = function () { REC.rnd(); return _rnd(); };
var _quad = quad;
quad = function (b, p0, p1, p2, p3, uvs) { REC.quad(b); var at = REC.triBegin(b); var r = _quad.apply(null, arguments); REC.triEnd(b, at, uvs); return r; };
var _tb = Tower.prototype.tb;
Tower.prototype.tb = function (mat) { var b = _tb.call(this, mat); REC.buffer(this, mat, b); return b; };
` + line(...LIT_DEFS) + `
var _lit = litTexture;
litTexture = function (base, span, tones) { REC.litBegin(base, span, tones); var t = _lit(base, span, tones); REC.litEnd(); return t; };
` + line(...LIT_CALLS) + `
REC.seedAfterLit = seed; REC.litFills = __ctx.fills; REC.litGrid = LITGRID;
var order = ['generic', 'gate', 'gust', 'needle'], builds = { generic: buildGeneric, gate: buildGate, gust: buildGust, needle: buildNeedle };
order.forEach(function (k) { var T = new Tower(); T.__name = k; REC.seedAt[k] = seed; builds[k](T); REC.towers[k] = T; REC.seedEnd[k] = seed; });
})();`;
rec.specSha256 = sha256;
sandbox.__rec = rec; sandbox.__ctx = ctx2d; rec.ctx2d = ctx2d;
vm.createContext(sandbox);
vm.runInContext(code, sandbox, { filename: 'facade-3d.html' });
rec.canv = canv; rec.report(OUT);
