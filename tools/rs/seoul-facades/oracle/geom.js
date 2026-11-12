// Prints the study's derived massing numbers (tiers, plant floors, polygons, edge lengths) from its own helpers.
// Usage: node geom.js <facade-3d.html>   (the spec at recorder.js's SPEC_SHA256; oracle/README.md)
'use strict';
const fs = require('fs'), vm = require('vm'), crypto = require('crypto');
const { SPEC_SHA256 } = require('./recorder.js');
const SRC = process.argv[2];
if (!SRC) { console.error('usage: node geom.js <facade-3d.html>'); process.exit(2); }
const TEXT = fs.readFileSync(SRC);
const sha256 = crypto.createHash('sha256').update(TEXT).digest('hex');
if (sha256 !== SPEC_SHA256) { console.error('geom: ' + SRC + ' has sha256 ' + sha256 + ', not the spec ' + SPEC_SHA256); process.exit(2); }
const L = TEXT.toString('utf8').split('\n');
// the plan helpers (F to clipHP) and glassSlices and stack
const helpers = L.slice(73, 142).join('\n') + '\n' + L.slice(435, 447).join('\n');   // lines 74-142, 436-447
const sb = { Math, console, JSON, THREE: { Matrix4: function () { } } };
vm.createContext(sb);
vm.runInContext(helpers + `
var r2 = function (v) { return Math.round(v * 100) / 100; };
function E(poly) { return edges(poly).map(function (f) { return f.tag + ':' + r2(f.L) + '@n(' + r2(f.n[0]) + ',' + r2(f.n[1]) + ')'; }).join(' '); }
function P(poly) { return poly.map(function (p) { return '(' + r2(p[0]) + ',' + r2(p[1]) + ')'; }).join(' '); }
function S(st) { return 'tiers ' + st.tiers.map(function (t) { return r2(t[0]) + '-' + r2(t[1]); }).join(', ') + ' | plants ' + st.plants.map(function (t) { return r2(t[0]) + '-' + r2(t[1]); }).join(', '); }
console.log('== GUST');
var B = [
  { w: 560, d: 430, y0: 0, y1: 680, rot: 0, tf: 12 }, { w: 530, d: 410, y0: 680, y1: 1340, rot: 30, tf: 11 },
  { w: 495, d: 385, y0: 1340, y1: 2000, rot: 60, tf: 9 }, { w: 445, d: 340, y0: 2092, y1: 3000, rot: 90, tf: 8, mid: 1 }];   // y0: buildGust's JT
B.forEach(function (b, k) {
  b.poly = chamferRect(b.w, b.d, 0.15, b.rot);
  var yb = k === 0 ? 130 : (k === 3 ? b.y0 + 6 : b.y0), top = b.y1, bandY = top - 30, plantY = bandY - (k === 3 ? 56 : 28);
  console.log('block', k, 'yb', yb, 'bandY', bandY, 'plantY', plantY, 'target', b.tf * F, S(stack(yb, plantY, b.tf * F, b.mid)));
  console.log('  poly', P(b.poly)); console.log('  edges', E(b.poly));
});
var J = offset(B[2].poly, -30); console.log('junction J', P(J)); console.log('  edges', E(J));
console.log('== NEEDLE');
var side = function (y) { return 550 - 120 * y / 3000; }, sh = function (y) { return 0.15 + 0.1429 * y / 3000; };
for (var k = 0; k < 20; k++) { var y0 = k * 150, poly = chamferRect(side(y0), side(y0), sh(y0), 0); console.log('course', k, y0 + '-' + (y0 + 150), 'side', r2(side(y0)), 'share', sh(y0).toFixed(4), 'edges', E(poly)); }
[[470, 3000, 3100], [400, 3100, 3200], [320, 3200, 3290]].forEach(function (c) { console.log('pagoda', c, E(chamferRect(c[0], c[0], 0.2929, 0))); });
console.log('== GATE');
var A = chamferRect(565, 395, 0.15, 0), Bp = chamferRect(540, 375, 0.15, 0);
console.log('A', P(A), E(A)); console.log('Bp', P(Bp), E(Bp));
var L1 = clipX(Bp, -162.5, true), L2 = clipX(Bp, 162.5, false);
console.log('leg -x', P(L1), L1.tags.join(''), E(L1)); console.log('leg +x', P(L2), L2.tags.join(''), E(L2));
[[130, 1000, 1], [1000, 1700, 1], [1700, 2560, 0, 1], [1700, 2560, 0, 1]].forEach(function (s, i) {
  var bandY = s[2] ? s[1] - 30 : s[1], plantY = bandY - 28;
  console.log('seg', i, 'bandY', bandY, 'plantY', plantY, S(stack(s[0], plantY, 10 * F, i !== 1)));
});
`, sb);
