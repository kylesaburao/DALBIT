// The export without a browser: runs harness.js (writing its usual output to <harness-out>), then writes
// <harness-out>/export/{gust,needle,gate,lit}.json in the spec's #export format from that run's Tower objects and LITGRID:
// towerJSON's records rounded as its r4 rounds them (html line 1768), its meta's counts, seeds and collarSeat (with the
// note from line 1796), and litJSON (lines 1817 to 1833) run verbatim. What needs three.js (the materials' looks) and the
// meta's fixed strings are carried from the committed fixtures, and SKY GATE's ceiling whole from its fixture, since no
// geometry the spec changes reaches them. Usage: node export.js <facade-3d.html> <harness-out> <crate>
'use strict';
const fs = require('fs'), path = require('path');
const [SRC, OUT, CRATE] = process.argv.slice(2);
process.argv = [process.argv[0], 'harness.js', SRC, OUT];
const rec = require('./recorder.js');
require('./harness.js');
const L = fs.readFileSync(SRC, 'utf8').split('\n');
const noteLine = L[1795];     // line 1796: towerJSON's collarSeat meta
const seatNote = /note: '((?:[^'\\]|\\.)*)'/.exec(noteLine)[1].replace(/\\'/g, "'");
const r4 = v => Math.round(v * 1e4) / 1e4;
const nums = a => a.map(r4);
const dir = path.join(OUT, 'export'); fs.mkdirSync(dir, { recursive: true });
['gust', 'needle', 'gate'].forEach(key => {
  const T = rec.towers[key], fx = JSON.parse(fs.readFileSync(path.join(CRATE, 'tests/fixtures', key + '.json'), 'utf8'));
  const m0 = fx.meta, needle = JSON.parse(fs.readFileSync(path.join(CRATE, 'tests/fixtures/needle.json'), 'utf8')).meta;
  const cnt = { boxes: {}, triangles: {}, blobs: {} }, mats = {}, boxes = {}, tris = {}, blobs = {};
  const used = m => { mats[m] = m0.materials[m] || needle.materials[m]; if (!mats[m]) throw new Error(key + ': no look for ' + m); };
  Object.keys(T.boxes).sort().forEach(m => { used(m); cnt.boxes[m] = T.boxes[m].length / 16; boxes[m] = nums(T.boxes[m]); });
  Object.keys(T.tris).sort().forEach(m => { used(m); cnt.triangles[m] = T.tris[m].pos.length / 9; tris[m] = { pos: nums(T.tris[m].pos), nor: nums(T.tris[m].nor), uv: nums(T.tris[m].uv) }; });
  Object.keys(T.blobs).sort().forEach(m => { used(m); cnt.blobs[m] = T.blobs[m].length / 6; blobs[m] = nums(T.blobs[m]); });
  const s = T.collarSeat;
  const meta = Object.assign({}, m0, { seedStart: rec.seedAt[key], seedEnd: rec.seedEnd[key], counts: cnt, materials: mats,
    collarSeat: { face: s.face, passage: s.passage, jamb: s.jamb, seam: s.seam, glass: s.glass, doors: s.doors, doorsPlan: s.doorsPlan, door: s.door, casings: s.casings, note: seatNote } });
  const exp = { meta, boxes, tris, blobs };
  if (fx.ceiling) exp.ceiling = fx.ceiling;
  fs.writeFileSync(path.join(dir, key + '.json'), JSON.stringify(exp));
});
// lit.json: the page's litJSON (lines 1817 to 1833) on the harness's LITGRID
const vm = require('vm');
const litSrc = L.slice(1816, 1833).join('\n');
const sb = { LITGRID: rec.litGrid, JSON };
vm.createContext(sb); vm.runInContext(litSrc + '\nvar __out = litJSON(LITGRID);', sb);
fs.writeFileSync(path.join(dir, 'lit.json'), sb.__out);
console.log('exports written to', dir);
