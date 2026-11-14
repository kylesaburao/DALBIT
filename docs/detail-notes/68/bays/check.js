const S = require('./bays.js'), K = S.K, P = S.PAD, C = S.CAR;
let fails = 0; const ok = (c, s) => { if (!c) { fails++; console.log('FAIL', s); } };
for (const h of [false, true]) for (const k of ['A', 'U', 'B']) {
  const m = S.moonlight(k, h), c = S.count(m), o = S.ML_OPT[k];
  console.log('MOONLIGHT', k, h ? '48' : '36', c.total, JSON.stringify(c.by));
  for (const p of m.parts) { const v = [].concat(p.c || [], p.s || []); ok(v.every(Number.isFinite), 'NaN in ' + p.g + ' ' + p.t); if (p.t === 'box') ok(p.s.every(x => x > 0) || p.n === 0, 'zero box ' + p.g + ' ' + JSON.stringify(p.s)); }
  o.pads.forEach((p, i) => {
    const zx0 = p[0] - P.ZONE_W / 2, zx1 = p[0] + P.ZONE_W / 2, zz0 = p[1] - P.ZONE_L / 2, zz1 = p[1] + P.ZONE_L / 2;
    ok(zx0 - o.x0 >= 6 && o.x1 - zx1 >= 6, k + ' pad ' + (i + 1) + ' side clear to the guard under 6');
    ok(o.z1 - zz1 >= 4, k + ' pad ' + (i + 1) + ' end clear under 4'); ok(zz0 - K.SLAB_Z >= 12, k + ' pad ' + (i + 1) + ' within 12 of the lobby');
    if (i) ok(p[0] - o.pads[i - 1][0] - P.ZONE_W >= 12, k + ' walk between clear zones under 12');
    K.POSTS.forEach(px => ok(!(px + 1.5 > zx0 && px - 1.5 < zx1 && K.POST_Z + 1.5 > zz0), k + ' post in pad zone'));
  });
  ok(K.EXIT_X - K.DOOR_W / 2 >= o.x0 + 1 && K.EXIT_X + K.DOOR_W / 2 <= o.x1 - 1, k + ' exit door does not open onto the deck');
}
// the exit door clears the x 126.5 post's shoe; the door-to-door route keeps 6 either side of its centre line
ok(K.EXIT_X - K.DOOR_W / 2 - 128.7 >= 6, 'exit door within 6 of the post shoe');
const a = [K.DOOR_X, K.FACE + 3.6], b = [K.EXIT_X, K.FRONT - 2.8];
const dist = (p) => { const dx = b[0] - a[0], dz = b[1] - a[1], t = Math.max(0, Math.min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dz) / (dx * dx + dz * dz))); return Math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dz); };
[['host stand', [[152, 167.6], [156, 167.6], [152, 169.6], [156, 169.6]]], ['bar stools', [[166.6, 169.4], [166.6, 175.2]]], ['lounge', [[113.8, 173.9], [113.8, 176.9], [111.2, 179.6]]]].forEach(([n, pts]) => {
  const d = Math.min(...pts.map(dist)); console.log('route clearance to', n, d.toFixed(2)); ok(d >= 6, n + ' within 6 of the door-to-door route');
});
for (const k of ['ledge', 'face']) { const m = S.skyGarden(k), c = S.count(m); console.log('SKY GARDEN', k, c.total, JSON.stringify(c.by)); }
console.log('route radius', P.ROUTE_R.toFixed(2), 'leg circle', (Math.hypot(C.LEG_ALONG, C.LEG_ACROSS) + C.LEG_PAD / 2).toFixed(2), 'ring inner radius', P.RING_OD / 2 - P.RING_W);
console.log(fails ? fails + ' FAILS' : 'all checks pass');
// new parts against the roof posts and the X braces with their light lines (depth +0.2 to +3.4); cut and collar pieces are the intended meetings
{
  let hits = 0; const SL = 87 / 167.3, HB = 1.3 / Math.cos(Math.atan(SL)) + 0.1;
  const aabb = (p) => p.t === 'box' ? [p.c[0] - p.s[0] / 2, p.c[0] + p.s[0] / 2, p.c[1] - p.s[1] / 2, p.c[1] + p.s[1] / 2, p.c[2] - p.s[2] / 2, p.c[2] + p.s[2] / 2]
    : p.t === 'cyl' ? [p.c[0] - p.d / 2, p.c[0] + p.d / 2, p.c[1] - p.len / 2, p.c[1] + p.len / 2, p.c[2] - p.d / 2, p.c[2] + p.d / 2]
    : p.t === 'taper' && p.axis === 'z' ? [p.b0, p.b1, p.yTop - Math.max(p.d0, p.d1), p.yTop, p.a0, p.a1] : null;
  for (const h of [false, true]) for (const k of ['A', 'U', 'B']) for (const p of S.moonlight(k, h).parts) {
    if (p.ctx || p.cut || p.collar) continue; const b = aabb(p); if (!b) continue;
    for (const px of K.POSTS) if (b[1] > px - 1.5 && b[0] < px + 1.5 && b[5] > K.POST_Z - 1.5 && b[4] < K.POST_Z + 1.5 && b[3] > 1 && b[2] < 91) { hits++; console.log('POST HIT', k, p.g, p.fin, b.map(v => v.toFixed(2)).join(' ')); }
    if (b[5] > K.FACE + 0.2 && b[4] < K.FACE + 3.4) {
      const xa = Math.max(b[0], 5), xb = Math.min(b[1], 172.3); if (xa > xb) continue;
      for (const y of [[3 + (xa - 5) * SL, 3 + (xb - 5) * SL], [3 + (172.3 - xb) * SL, 3 + (172.3 - xa) * SL]]) if (b[3] > y[0] - HB && b[2] < y[1] + HB) { hits++; console.log('BRACE HIT', k, h, p.g, p.fin, b.map(v => v.toFixed(2)).join(' ')); }
    }
  }
  console.log(hits ? hits + ' CLASHES' : 'no clashes with the posts or braces');
}
// guards against the lobby's shell, the doors and each other's posts; the nozzles against the ring and the lights
{
  let hits = 0; const bb = (p) => [p.c[0] - p.s[0] / 2, p.c[0] + p.s[0] / 2, p.c[1] - p.s[1] / 2, p.c[1] + p.s[1] / 2, p.c[2] - p.s[2] / 2, p.c[2] + p.s[2] / 2];
  for (const k of ['A', 'U', 'B']) { const ps = S.moonlight(k, false).parts.filter(p => !p.ctx && p.t === 'box'), g = ps.filter(p => p.g === 'Guard').map(bb), o = ps.filter(p => p.g !== 'Guard' && p.g !== 'Deck' && p.g !== 'Pads').map(bb);
    for (const a of g) for (const b of o) if (a[1] > b[0] + 0.01 && a[0] < b[1] - 0.01 && a[3] > b[2] + 0.01 && a[2] < b[3] - 0.01 && a[5] > b[4] + 0.01 && a[4] < b[5] - 0.01) { hits++; console.log('GUARD HIT', k, a.map(v => v.toFixed(2)).join(' '), '|', b.map(v => v.toFixed(2)).join(' ')); } }
  const rn = Math.hypot(C.POD_Z, C.POD_AT);
  if (rn - C.NOZZLE / 2 < P.RING_OD / 2) { hits++; console.log('nozzle over the ring'); }
  if (rn + P.PLATE / 2 > P.LIGHT_R - 0.5) { hits++; console.log('plate under a light bezel'); }
  if (Math.hypot(C.LEG_ALONG, C.LEG_ACROSS) + C.LEG_PAD / 2 > P.RING_OD / 2 - P.RING_W) { hits++; console.log('foot on the ring'); }
  console.log(hits ? hits + ' GUARD OR PAD CLASHES' : 'guards and pads clear');
}
