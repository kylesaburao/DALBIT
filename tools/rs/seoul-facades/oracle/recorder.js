'use strict';
const fs = require('fs'), path = require('path');
// The spec these line ranges are to: harness.js and geom.js refuse any other html.
const SPEC_SHA256 = '9f20ee01b690bd9960dbb43ab03876ed846f279a8a53bf15f8f33836a5a491c4';
// html line ranges (facade-3d.html at SPEC_SHA256): the geometry block harness.js runs (from the script's
// IIFE to the end of buildGeneric), then the lit-room textures' definitions (LITGRID, litCells, litTexture) and calls (LIT)
const GEOMETRY = [69, 1048], LIT_DEFS = [1063, 1093], LIT_CALLS = [1094, 1098];
// the shared helpers, by their functions' lines (the outermost one a piece is drawn through tags it); gX, gZ, gbox and gblob (931-936) are in neither table, so a park piece's
// site is its buildPark line
const HELPERS = [[134, 142, 'clipHP'], [196, 205, 'siteEnv'], [207, 241, 'stadiumBay'], [342, 344, 'eaveProf'], [345, 347, 'lipProf'],
  [348, 350, 'railProf'], [351, 355, 'band'], [356, 361, 'bracket'], [362, 362, 'hbar'], [363, 363, 'vbar'], [364, 364, 'vline'],
  [365, 368, 'frameBars'], [369, 379, 'diagBars'], [380, 385, 'gridBars'], [386, 394, 'ajaCell'], [395, 397, 'louvres'], [398, 407, 'loggia'],
  [408, 410, 'glassSlices'], [420, 440, 'collarGlass'], [444, 473, 'collar'], [474, 505, 'collarStop'], [506, 510, 'seal'],
  [511, 520, 'plantTerrace'], [257, 257, 'tree']];
const BUILDERS = [[523, 638, 'gust'], [639, 796, 'needle'], [797, 924, 'gate'], [937, 1012, 'park'], [1013, 1038, 'ceiling'], [1039, 1047, 'generic']];
// the scalar fields of a tower's collar bay (stadiumBay's result, which collar keeps as T.collarBay)
const BAY_FIELDS = ['i', 'n', 'j0', 'ja', 'jb', 'j1', 'h0', 'h1', 'ur0', 'ur1', 'r0', 'r1'];
const inR = (ln, R) => R.find(r => ln >= r[0] && ln <= r[1]);
// a triangle's corners or normals (3 x 3 floats) and its texture coordinates (3 x 2), as the study's quad pushes them
const TRI_FLOATS = 9, UV_FLOATS = 6;

function frames() {
  const o = Error.prepareStackTrace, lim = Error.stackTraceLimit;
  Error.prepareStackTrace = (e, cs) => cs; Error.stackTraceLimit = 40;
  const e = {}; Error.captureStackTrace(e); const cs = e.stack;
  Error.prepareStackTrace = o; Error.stackTraceLimit = lim;
  return cs.filter(c => c.getFileName() === 'facade-3d.html').map(c => c.getLineNumber()).filter(l => l <= GEOMETRY[1]);
}
function attrib() {
  const fr = frames();          // innermost first
  let helper = null, site = null, builder = null;
  for (const ln of fr) {
    const h = inR(ln, HELPERS);
    if (h) { helper = h[2]; continue; }            // keep going: the outermost helper wins
    const b = inR(ln, BUILDERS);
    if (b && site === null) { site = ln; builder = b[2]; }
  }
  return { helper: helper || 'inline', site, builder };
}
const R = module.exports = {
  SPEC_SHA256, GEOMETRY, LIT_DEFS, LIT_CALLS,
  seedAt: {}, seedEnd: {}, towers: {}, groups: new Map(), ctx: [], boxes: [], prims: [], blobsAll: [], directQuads: 0,
  // each triangle buffer (Tower.tb) with its tower and material, and every triangle as a tagged row
  buffers: new Map(), trisAll: [],
  key(tower, a, prim, mat) { return [tower, a.builder, a.site, a.helper, prim, mat].join('|'); },
  add(k, extra) {
    let g = R.groups.get(k); if (!g) { g = { n: 0, quads: 0, minDim: Infinity, maxDim: 0, info: [] }; R.groups.set(k, g); }
    g.n++; if (extra) Object.assign(g, extra(g)); return g;
  },
  box(T, mat, e) {
    if (R.ctx.length) return;   // boxes are never made inside prism/ring
    const a = attrib(), sx = Math.hypot(e[0], e[1], e[2]), sy = Math.hypot(e[4], e[5], e[6]), sz = Math.hypot(e[8], e[9], e[10]);
    const det = e[0] * (e[5] * e[10] - e[6] * e[9]) - e[4] * (e[1] * e[10] - e[2] * e[9]) + e[8] * (e[1] * e[6] - e[2] * e[5]);
    const g = R.add(R.key(T.__name, a, 'box', mat));
    const mn = Math.min(sx, sy, sz), mx = Math.max(sx, sy, sz);
    g.minDim = Math.min(g.minDim, mn); g.maxDim = Math.max(g.maxDim, mx);
    if (det <= 0) g.negDet = (g.negDet || 0) + 1;
    // axis-aligned? (each column has one non-zero component)
    const aligned = [0, 4, 8].every(c => [e[c], e[c + 1], e[c + 2]].filter(v => Math.abs(v) > 1e-9).length === 1);
    if (!aligned) g.rotated = (g.rotated || 0) + 1;
    R.boxes.push([T.__name, a.builder, a.site, a.helper, mat, e[12], e[13], e[14], sx, sy, sz, e[0] / sx, e[1] / sx, e[2] / sx, e[4] / sy, e[5] / sy, e[6] / sy, e[8] / sz, e[9] / sz, e[10] / sz]);
  },
  blob(T, mat, v) {
    const a = attrib(); R.add(R.key(T.__name, a, 'blob', mat));
    R.blobsAll.push([T.__name, a.builder, a.site, a.helper, mat].concat(v));
  },
  buffer(T, mat, b) { if (!R.buffers.has(b)) R.buffers.set(b, { tower: T.__name, mat }); },
  // quad pushes two triangles (6 corners) into its buffer: their positions, normals and, with uvs, texture coordinates
  triBegin(b) { return { pos: b.pos.length, uv: b.uv.length }; },
  triEnd(b, at, uvs) {
    const owner = R.buffers.get(b);
    if (!owner) throw new Error('recorder: a quad into a buffer no Tower.tb returned');
    const a = attrib();
    if (b.pos.length - at.pos !== 2 * TRI_FLOATS || (uvs ? b.uv.length - at.uv !== 2 * UV_FLOATS : b.uv.length !== at.uv)) {
      throw new Error('recorder: a quad pushed ' + (b.pos.length - at.pos) + ' position floats');
    }
    for (let k = 0; k < 2; k++) {
      const p = at.pos + k * TRI_FLOATS, u = at.uv + k * UV_FLOATS;
      R.trisAll.push([owner.tower, a.builder, a.site, a.helper, owner.mat].concat(b.pos.slice(p, p + TRI_FLOATS), b.nor.slice(p, p + TRI_FLOATS),
        uvs ? b.uv.slice(u, u + UV_FLOATS) : new Array(UV_FLOATS).fill('')));
    }
  },
  begin(kind, T, mat, info) {
    const a = attrib(); const g = R.add(R.key(T.__name, a, kind, mat)); g.info.push(info); R.ctx.push(g);
  },
  end() { R.ctx.pop(); },
  rnds: new Map(),
  rnd() { const fr = frames(); const ln = fr[0]; const a = attrib(); const k = (a.builder || 'lit') + '|' + (a.site || '') + '|' + a.helper + '|' + ln; R.rnds.set(k, (R.rnds.get(k) || 0) + 1); },
  // a quad outside prism and ring (NEEDLE's fin flanks, collarGlass), grouped under its buffer's tower and material
  quad(b) {
    if (R.ctx.length) { R.ctx[R.ctx.length - 1].quads++; return; }
    const owner = R.buffers.get(b);
    if (!owner) throw new Error('recorder: a quad into a buffer no Tower.tb returned');
    const a = attrib(); R.add(R.key(owner.tower, a, 'quad', owner.mat)); R.directQuads++;
  },
  report(dir) {
    fs.mkdirSync(dir, { recursive: true });
    const rows = [...R.groups.entries()].map(([k, g]) => { const [tower, builder, site, helper, prim, mat] = k.split('|'); return { tower, builder, site: +site, helper, prim, mat, n: g.n, quads: g.quads, minDim: g.minDim, maxDim: g.maxDim, rotated: g.rotated || 0, negDet: g.negDet || 0, info: g.info }; });
    rows.sort((a, b) => a.tower.localeCompare(b.tower) || a.site - b.site || a.helper.localeCompare(b.helper) || a.mat.localeCompare(b.mat));
    const per = f => Object.fromEntries(Object.entries(R.towers).map(([k, T]) => [k, f(T)]));
    const bay = T => T.collarBay ? Object.fromEntries(BAY_FIELDS.map(k => [k, T.collarBay[k]])) : null;
    fs.writeFileSync(path.join(dir, 'groups.json'), JSON.stringify({ specSha256: R.specSha256, seedStart: R.seedStart, seedAfterLit: R.seedAfterLit, seedAt: R.seedAt, seedEnd: R.seedEnd,
      counts: per(T => T.count), collarBay: per(bay), finFoot: per(T => T.finFoot || null), rows }, null, 1));
    // the spec's data blocks the geometry reads besides PARK and CEIL, as the study's own objects (extract_spec_data copies them)
    fs.writeFileSync(path.join(dir, 'spec-data.json'), JSON.stringify(Object.assign({ specSha256: R.specSha256 }, R.specData)) + '\n');
    const f6 = v => typeof v === 'number' ? +v.toFixed(6) : v;
    fs.writeFileSync(path.join(dir, 'boxes.csv'), 'tower,builder,site,helper,mat,cx,cy,cz,sx,sy,sz,r00,r10,r20,r01,r11,r21,r02,r12,r22\n' + R.boxes.map(r => r.map(f6).join(',')).join('\n') + '\n');
    const cols = (c, n) => Array.from({ length: n }, (_, i) => c + i).join(',');
    fs.writeFileSync(path.join(dir, 'tris.csv'), 'tower,builder,site,helper,mat,' + cols('p', TRI_FLOATS) + ',' + cols('n', TRI_FLOATS) + ',' + cols('u', UV_FLOATS) + '\n' + R.trisAll.map(r => r.map(f6).join(',')).join('\n') + '\n');
    fs.writeFileSync(path.join(dir, 'blobs.csv'), 'tower,builder,site,helper,mat,x,y,z,sx,sy,sz\n' + R.blobsAll.map(r => r.map(f6).join(',')).join('\n') + '\n');
    fs.writeFileSync(path.join(dir, 'rnd.txt'), [...R.rnds.entries()].map(e => e[0] + ' ' + e[1]).join('\n') + '\n');
    console.log('canvas fills at createElement', JSON.stringify(R.canv), 'total', R.litFills);
    const area = {}; for (const [k, g] of R.groups) { const [t, b, site, h, prim, mat] = k.split('|'); if (prim === 'prism') for (const i of g.info) if (i.uv !== undefined) { const kk = b + ' ' + mat + ' L' + site; area[kk] = (area[kk] || 0) + i.per * (i.y1 - i.y0); } }
    console.log('glass shell area (perimeter x height)', JSON.stringify(area));
    console.log('seedStart', R.seedStart, 'afterLit', R.seedAfterLit, JSON.stringify(R.seedAt), JSON.stringify(R.seedEnd));
    console.log('Tower.count', JSON.stringify(Object.fromEntries(Object.entries(R.towers).map(([k, T]) => [k, T.count]))));
    console.log('boxes', R.boxes.length, 'tris', R.trisAll.length, 'blobs', R.blobsAll.length, 'directQuads', R.directQuads);
  }
};
