// The sky car bays' table (data/skycar_pieces.json, game::skycar::table) from the accepted bays page's model, so the data
// file is made, never hand-edited (brief 68 items 77 to 80; docs/detail-notes/68/bays/). It runs the page's own model,
// bays.js, verbatim and writes what the build reads: the car's and the pad's dimensions, the page's named constants (K),
// and each bay's option and new parts as the page draws them (its context parts, drawn for context and not counted, and
// its zero-count stand-ins left out), each part one line, its fields as bays.js gives them, a text plate's index (the
// part drawn just before it, its plate) added as `plate`. The bays the user accepted: MOONLIGHT's pad set U with the
// 36-tall lobby (SkyBays.moonlight('U', false)), the Sky Garden's ledge deck (SkyBays.skyGarden('ledge')).
// The same model always gives the same bytes, so a rerun followed by `git diff --exit-code` proves the committed file.
// `source` names the page by its git blob id (SHA-1 over "blob <byte length>\0" and the bytes, as `git hash-object`
// gives it), which a rebase leaves alone; tests/game_skycar_table.rs hashes the page on disk and asks for that id.
// Usage, from a scratch folder outside the repo:
//   cp <repo>/docs/detail-notes/68/bays/bays.js <scratch>/bays.js
//   node <crate>/oracle/skycar_bays.js <scratch>/bays.js <crate>/data/skycar_pieces.json
'use strict';
const crypto = require('crypto'), fs = require('fs'), path = require('path');
const [SRC, OUT] = process.argv.slice(2);
if (!SRC || !OUT) throw new Error('usage: node skycar_bays.js <bays.js> <out>');
const PAGE = fs.readFileSync(SRC);
const BLOB = crypto.createHash('sha1').update('blob ' + PAGE.length + '\0').update(PAGE).digest('hex');
const B = require(path.resolve(SRC));
// The accepted options (brief 68 items 77 to 79).
const ML_KEY = 'U', ML_TALL = false, SG_KEY = 'ledge';

function partsOf(m) {
  const out = [];
  m.parts.forEach(p => {
    if (p.ctx || (p.n === 0 && p.t !== 'text')) return;
    const q = {};
    Object.keys(p).sort().forEach(k => { if (k !== 'ctx') q[k] = p[k]; });
    if (p.t === 'text') q.plate = out.length - 1;
    out.push(q);
  });
  return out;
}
function bay(opt, m) { return { opt: opt, info: m.info, parts: partsOf(m) }; }

const ml = B.moonlight(ML_KEY, ML_TALL), sg = B.skyGarden(SG_KEY);
const head = {
  source: 'docs/detail-notes/68/bays/bays.js blob ' + BLOB + ": SkyBays.moonlight('" + ML_KEY + "', " + ML_TALL +
    ") and SkyBays.skyGarden('" + SG_KEY + "'), every counted part as the model gives it (made by oracle/skycar_bays.js)",
  CAR: B.CAR, PAD: B.PAD, K: B.K,
};
const lines = ['{'];
Object.keys(head).forEach(k => lines.push(JSON.stringify(k) + ':' + JSON.stringify(head[k]) + ','));
[['moonlight', bay(B.ML_OPT[ML_KEY], ml)], ['skyGarden', bay(B.SG_OPT[SG_KEY], sg)]].forEach(([k, b], i, all) => {
  lines.push(JSON.stringify(k) + ':{"opt":' + JSON.stringify(b.opt) + ',"info":' + JSON.stringify(b.info) + ',"parts":[');
  b.parts.forEach((p, j) => lines.push(JSON.stringify(p) + (j < b.parts.length - 1 ? ',' : '')));
  lines.push(']}' + (i < all.length - 1 ? ',' : ''));
});
lines.push('}');
fs.writeFileSync(OUT, lines.join('\n') + '\n');
console.log('moonlight', B.count(ml).total, 'parts;', 'skyGarden', B.count(sg).total, 'parts');
