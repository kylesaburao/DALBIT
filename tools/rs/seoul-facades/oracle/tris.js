const rec = require('./recorder.js');
const orig = rec.report;
rec.report = function (dir) {
  orig.call(rec, dir);
  for (const [k, T] of Object.entries(rec.towers)) {
    const per = {}; let tot = 0, deg = 0;
    for (const [m, b] of Object.entries(T.tris)) { const n = b.pos.length / 9; per[m] = n; tot += n;
      for (let i = 0; i < b.pos.length; i += 9) { const p = b.pos; const ax = p[i+3]-p[i], ay = p[i+4]-p[i+1], az = p[i+5]-p[i+2], bx = p[i+6]-p[i], by = p[i+7]-p[i+1], bz = p[i+8]-p[i+2]; if (Math.hypot(ay*bz-az*by, az*bx-ax*bz, ax*by-ay*bx) < 1e-9) deg++; } }
    console.log('tris', k, 'total', tot, 'degenerate', deg, JSON.stringify(per));
    console.log('boxes', k, Object.values(T.boxes).reduce((a, v) => a + v.length / 16, 0), 'blobs', Object.values(T.blobs).reduce((a, v) => a + v.length / 6, 0), 'meshes', T.meshes.length);
  }
};
