// The three lit-room textures (litCells and litTexture, html lines 1064-1092, called at 1095-1097) as cell grids, written
// to rooms.json; sample_oracle checks them against the study's own grids (its export's lit.json) cell for cell.
// harness.js wraps each litTexture call in litBegin/litEnd; every fillRect inside it arrives here with its fill style.
// A grid is N rows of N cells, row r and column c as litTexture draws them. Each row is one string, one character a
// cell: '.' unlit; else the letter 'a' + tone * 4 + slot, where tone is the index into that call's tones and slot is 0
// for no blind, else blind - 1 (blind 2, 3 or 4 of the cell's px pixels). Letters 'a' to 't' cover the five tones.
'use strict';
const fs = require('fs'), path = require('path');
const rec = require('./recorder.js');

// litTexture's grid and cell size (html line 1078: `var N = 256, px = 8`).
const N = 256, PX = 8;
// The first lit letter, and the letters per tone (no blind, then blinds 2, 3 and 4).
const FIRST = 'a'.charCodeAt(0), SLOTS = 4;
const UNLIT = '.';

let cur = null;
rec.grids = [];
rec.litBegin = function (base, span, tones) {
  cur = { base, span, tones: tones.slice(), lit: 0, blinded: 0, draws: 0, rows: [] };
  for (let r = 0; r < N; r++) cur.rows.push(new Array(N).fill(UNLIT));
  rec.ctx2d.onFill = function (x, y, w, h, style) {
    if (w === N * PX) return;                                   // the black ground under the cells
    const c = (x - 1) / PX, r = Math.floor((y - 1) / PX), blind = y - 1 - r * PX, tone = cur.tones.indexOf(style);
    if (!Number.isInteger(c) || w !== PX - 1 || h !== PX - 2 - blind || tone < 0 || cur.rows[r][c] !== UNLIT) {
      throw new Error('rooms: unexpected fill ' + JSON.stringify([x, y, w, h, style]));
    }
    cur.rows[r][c] = String.fromCharCode(FIRST + tone * SLOTS + (blind === 0 ? 0 : blind - 1));
    cur.lit++; if (blind) cur.blinded++;
  };
};
rec.litEnd = function () { rec.ctx2d.onFill = null; rec.grids.push(cur); cur = null; };
const rnd = rec.rnd;
rec.rnd = function () { if (cur) cur.draws++; return rnd.apply(rec, arguments); };

const report = rec.report;
rec.report = function (dir) {
  report.call(rec, dir);
  const grid = g => '  {"base": ' + g.base + ', "span": ' + g.span + ', "tones": ' + JSON.stringify(g.tones) + ', "lit": ' + g.lit +
    ', "blinded": ' + g.blinded + ', "draws": ' + g.draws + ', "rows": [\n' + g.rows.map(r => '   "' + r.join('') + '"').join(',\n') + '\n  ]}';
  const head = {
    note: 'litTexture\'s three cell grids (harness.js, rooms.js): rows[r][c] is \'' + UNLIT + '\' unlit, else the letter \'a\' + tone * ' +
      SLOTS + ' + slot (tone indexes tones; slot 0 no blind, else blind - 1, blind being 2, 3 or 4 of ' + PX + ' pixels)',
    specSha256: rec.specSha256, n: N, px: PX, seedStart: rec.seedStart, seedAfter: rec.seedAfterLit
  };
  const text = JSON.stringify(head).slice(0, -1) + ', "grids": [\n' + rec.grids.map(grid).join(',\n') + '\n]}\n';
  fs.writeFileSync(path.join(dir, 'rooms.json'), text);
  console.log('rooms', JSON.stringify(rec.grids.map(g => ({ lit: g.lit, blinded: g.blinded, draws: g.draws }))));
};
