// Sky car bays as Roblox part lists. Every part names a Kit finish. Part kinds: box, rbox (a turned Block),
// cyl (Cylinder), taper (a Block over a WedgePart: 2 parts), ring (a union: cylinder less cylinder), text (a SurfaceGui
// on its plate: 0 parts). ctx parts are existing building, drawn for context and not counted.
var SkyBays = (function () {
  // ---- the car (Lens, lens.js): fixed dimensions
  var CAR = { L: 27, W: 11, UP: 3.3, DOWN: 4.7, REST: 6.2, LEG_ALONG: 4.4, LEG_ACROSS: 2.6, LEG_PAD: 1.5, POD_AT: 7.83, POD_Z: 3.3, NOZZLE: 3.0, NOZZLE_Y: -4.2, FAIRING: 5.2, BELT: 0.5, SILL: 4.2 };
  // ---- the pad, sized from the car
  var PAD = { RING_OD: 13.6, RING_W: 0.6, LIGHT_R: 10.8, LIGHTS: 16, ZONE_L: 31, ZONE_W: 15, PITCH: 30, EDGE: 20, PLATE: 3.4 };
  PAD.ROUTE_R = Math.sqrt(CAR.L * CAR.L + CAR.W * CAR.W) / 2; // the car's half diagonal, for the flight envelope

  function Model() { this.parts = []; this.labels = []; this.g = ''; this.ctx = false; this.info = {}; }
  Model.prototype.grp = function (g, ctx) { this.g = g; this.ctx = !!ctx; return this; };
  Model.prototype.add = function (p) { p.g = this.g; p.ctx = this.ctx; if (p.n == null) p.n = p.t === 'taper' ? 2 : p.t === 'text' ? 0 : 1; this.parts.push(p); return p; };
  Model.prototype.box = function (fin, x0, x1, y0, y1, z0, z1, o) {
    var p = { t: 'box', fin: fin, c: [(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], s: [Math.abs(x1 - x0), Math.abs(y1 - y0), Math.abs(z1 - z0)] };
    for (var k in (o || {})) p[k] = o[k]; return this.add(p);
  };
  Model.prototype.rbox = function (fin, c, s, rot, o) { var p = { t: 'rbox', fin: fin, c: c, s: s, rot: rot }; for (var k in (o || {})) p[k] = o[k]; return this.add(p); };
  Model.prototype.cyl = function (fin, cx, cy, cz, d, len, axis, o) { var p = { t: 'cyl', fin: fin, c: [cx, cy, cz], d: d, len: len, axis: axis || 'y' }; for (var k in (o || {})) p[k] = o[k]; return this.add(p); };
  // a member whose top is level at yTop and whose depth runs from d0 at a0 to d1 at a1 along axis ('x' or 'z'), b0..b1 across
  Model.prototype.taper = function (fin, axis, a0, a1, b0, b1, yTop, d0, d1) { return this.add({ t: 'taper', fin: fin, axis: axis, a0: a0, a1: a1, b0: b0, b1: b1, yTop: yTop, d0: d0, d1: d1 }); };
  Model.prototype.ring = function (fin, cx, y, cz, ro, ri) { return this.add({ t: 'ring', fin: fin, c: [cx, y, cz], ro: ro, ri: ri }); };
  // text on a plate: c centre, w by h, facing 'n' | 's' | 'e' | 'w' | 'up'
  Model.prototype.text = function (str, fin, c, w, h, face) { return this.add({ t: 'text', fin: fin, str: str, c: c, w: w, h: h, face: face }); };
  Model.prototype.label = function (str, x, y, z) { this.labels.push({ str: str, p: [x, y, z] }); };

  // ---- shared pieces ------------------------------------------------------------------------------------------
  // seven-segment numeral in brass blocks, read by someone looking along +z (dir = 1) or -z (dir = -1)
  var SEG = { 1: 'bc', 2: 'abged', 3: 'abgcd' };
  function numeral(m, fin, n, cx, y, cz, dir) {
    var w = 1.1, h = 2.0, t = 0.26, segs = SEG[n];
    function put(ux, uz, sx, sz) { m.box(fin, cx - dir * ux - sx / 2, cx - dir * ux + sx / 2, y, y + 0.06, cz + dir * uz - sz / 2, cz + dir * uz + sz / 2); }
    for (var i = 0; i < segs.length; i++) {
      var s = segs[i];
      if (s === 'a') put(0, h / 2, w, t); else if (s === 'g') put(0, 0, w, t); else if (s === 'd') put(0, -h / 2, w, t);
      else if (s === 'b') put(w / 2, h / 4, t, h / 2 + t); else if (s === 'c') put(w / 2, -h / 4, t, h / 2 + t);
      else if (s === 'e') put(-w / 2, -h / 4, t, h / 2 + t); else if (s === 'f') put(-w / 2, h / 4, t, h / 2 + t);
    }
  }
  // one pad: the car's long axis lies along z. brass: the bay's brass finish; arrival adds a second fine ring.
  function pad(m, brass, n, cx, y, cz, arrival, dir, plate) {
    var ro = PAD.RING_OD / 2;
    m.ring(brass, cx, y + 0.04, cz, ro, ro - PAD.RING_W);
    if (arrival) m.ring(brass, cx, y + 0.04, cz, ro - 1.0, ro - 1.2);
    m.ring(brass, cx, y + 0.04, cz, 2.6, 2.4);
    numeral(m, brass, n, cx, y, cz, dir);
    for (var i = 0; i < PAD.LIGHTS; i++) {
      var a = (i + 0.5) / PAD.LIGHTS * Math.PI * 2, lx = cx + Math.cos(a) * PAD.LIGHT_R, lz = cz + Math.sin(a) * PAD.LIGHT_R;
      m.cyl('Glow', lx, y - 0.02, lz, 0.6, 0.12, 'y', { padLight: true });
      m.ring(brass, lx, y + 0.045, lz, 0.5, 0.3);
    }
    [1, -1].forEach(function (sx) { [1, -1].forEach(function (sz) { // where the four legs set down
      m.ring(brass, cx + sx * CAR.LEG_ACROSS, y + 0.04, cz + sz * CAR.LEG_ALONG, 1.0, 0.85);
      m.cyl(plate, cx + sx * CAR.POD_Z, y - 0.07, cz + sz * CAR.POD_AT, PAD.PLATE, 0.2, 'y'); // a dark plate under each thruster nozzle
      // clear-zone corner ticks
      var zx = cx + sx * PAD.ZONE_W / 2, zz = cz + sz * PAD.ZONE_L / 2;
      m.box(brass, zx - sx * 1.6, zx, y, y + 0.05, zz - 0.1, zz + 0.1);
      m.box(brass, zx - 0.1, zx + 0.1, y, y + 0.05, zz - sz * 1.6, zz - sz * 0.1);
    }); });
    m.label((arrival ? 'Arrival pad ' : 'Home pad ') + n, cx, y + 0.3, cz + dir * 6);
  }
  // a guard run from (xa, za) to (xb, zb), axis-aligned: clear panes, a top rail, a base shoe, a clip at each pane joint
  function guard(m, st, xa, za, xb, zb, y) {
    var alongX = Math.abs(xb - xa) > Math.abs(zb - za), L = alongX ? Math.abs(xb - xa) : Math.abs(zb - za);
    if (L < 0.5) return;
    var n = Math.max(1, Math.ceil(L / 8)), a0 = alongX ? Math.min(xa, xb) : Math.min(za, zb), w = L / n, i;
    function seg(fin, u0, u1, y0, y1, half) { if (alongX) m.box(fin, u0, u1, y0, y1, za - half, za + half); else m.box(fin, xa - half, xa + half, y0, y1, u0, u1); }
    for (i = 0; i < n; i++) seg(st.pane, a0 + i * w + 0.03, a0 + (i + 1) * w - 0.03, y + st.shoe, y + st.top - 0.3, 0.1);
    seg(st.rail, a0, a0 + L, y + st.top - 0.3, y + st.top, 0.2);
    seg(st.rail2 || st.rail, a0, a0 + L, y, y + st.shoe, 0.25);
    for (i = 0; i <= n; i++) seg(st.rail, a0 + i * w - 0.12, a0 + i * w + 0.12, y + st.shoe, y + st.shoe + 0.7, 0.18);
  }
  // paving joints on a slab: sunk strips every `pitch` both ways
  function joints(m, fin, x0, x1, z0, z1, y, px, pz, xs) {
    var v;
    if (xs) xs.forEach(function (x) { if (x > x0 + 0.5 && x < x1 - 0.5) m.box(fin, x - 0.1, x + 0.1, y - 0.03, y + 0.012, z0, z1); });
    else for (v = x0 + px; v < x1 - 0.5; v += px) m.box(fin, v - 0.1, v + 0.1, y - 0.03, y + 0.012, z0, z1);
    for (v = z0 + pz; v < z1 - 0.5; v += pz) m.box(fin, x0, x1, y - 0.03, y + 0.012, v - 0.1, v + 0.1);
  }
  // the car, as a drawing stand-in at the Lens's dimensions (not counted): c on the deck, long axis along z
  function car(m, cx, y, cz) { m.grp('Car', true); m.add({ t: 'car', fin: 'Lacquer', c: [cx, y + CAR.REST, cz], n: 0 }); }

  // =============================================================================================================
  // MOONLIGHT's bay. Frame J: x east, z south, y = studs above the street less 2,000.
  // =============================================================================================================
  var F = 32.6, FACE = 162.5, MX = [48.36, 80.60, 112.84, 145.08, 177.32], PANE = 6.86;
  var LX0 = MX[1], LX1 = MX[4], FRONT = 185.0, SLAB_Z = 185.6;
  var POSTS = [63.25, 126.5, 186.75], POST_Z = 187.5;
  var DOOR_X = 128.96, DOOR_W = 14.52, EXIT_X = 161.2;
  var BAR_A = { x0: 5.0, y0: 3, x1: 172.3, y1: 90 }, SLOPE = 87 / 167.3;
  var TI = 'TowerAccentMetalGust', ST = 'TowerSteel', GL = 'TowerClearGlass', STONE = 'TowerConcrete', OAK = 'TowerOak';
  var GUARD_M = { pane: GL, rail: ST, shoe: 0.3, top: 3.5 };
  var ML_OPT = {
    A: { name: 'A: open sky on the door\'s side', x0: 109, x1: 209, z1: 282, pads: [[129, 262], [159, 256], [189, 250]], sect: 129,
      lines: [[80.60, 186.6], [112.84, 281], [145.08, 281], [177.32, 281]], wings: { from: 177.32, to: 208.4, zs: [200, 226, 252, 278], d0: 7 } },
    U: { name: 'U: under the overhang', x0: 79, x1: 179, z1: 246, pads: [[99, 226], [129, 226], [159, 226]], sect: 129,
      lines: [[80.60, 245], [112.84, 245], [145.08, 245], [177.32, 245]], wings: null },
    B: { name: 'B: open sky to the east', x0: 150, x1: 250, z1: 255, pads: [[170, 235], [200, 235], [230, 235]], sect: 170,
      lines: [[80.60, 186.6], [112.84, 186.6], [145.08, 186.6], [177.32, 254], [186.75, 254, 'post']], wings: { from: 186.75, to: 249.4, zs: [192, 213, 234, 253], d0: 14, west: 150.6 } }
  };
  function subsOf(a, b) { var f = a + 1.2; return [f + PANE + 0.4, f + 2 * PANE + 1.2, f + 3 * PANE + 2.0]; }
  function barAY(x) { return BAR_A.y0 + (x - BAR_A.x0) * SLOPE; }
  function barBY(x) { return BAR_A.y0 + (BAR_A.x1 - x) * SLOPE; }

  function mlContext(m) {
    m.grp('GUST (existing)', true);
    var i, j, tiers = [[2.5, 31.4], [32.6, 45], [48, 68.4], [69.6, 90]];
    for (i = 0; i < MX.length; i++) m.box(ST, MX[i] - 1.2, MX[i] + 1.2, 1, 92, FACE - 1.1, FACE + 2.3);
    for (i = 0; i < MX.length - 1; i++) {
      var a = MX[i], b = MX[i + 1], subs = subsOf(a, b), door = (i === 2);
      subs.forEach(function (sx, k) {
        if (door && k === 1) { m.box(ST, sx - 0.4, sx + 0.4, 2.5, 32.6, FACE - 1.6, FACE); m.box(ST, sx - 0.4, sx + 0.4, 45, 90, FACE - 1.6, FACE); }
        else m.box(ST, sx - 0.4, sx + 0.4, 2.5, 90, FACE - 1.6, FACE);
      });
      [[31.4, 32.6], [45, 48], [68.4, 69.6]].forEach(function (t) { m.box(ST, a + 1.2, b - 1.2, t[0], t[1], FACE - 2.0, FACE); });
      m.box(ST, a + 1.2, b - 1.2, 90, 92, FACE - 1.1, FACE + 2.3);
      m.box(STONE, a + 1.2, b - 1.2, 1, 2.5, FACE - 4.6, FACE + 0.1);
      var edges = [a + 1.2, subs[0] - 0.4, subs[0] + 0.4, subs[1] - 0.4, subs[1] + 0.4, subs[2] - 0.4, subs[2] + 0.4, b - 1.2];
      for (j = 0; j < 4; j++) tiers.forEach(function (t, k) {
        if (door && k === 1 && (j === 1 || j === 2)) return;
        m.box(GL, edges[2 * j], edges[2 * j + 1], t[0], t[1], FACE - 0.6, FACE - 0.2);
      });
    }
    m.box(ST, MX[0], MX[4], 45, 48, FACE, FACE + 3.6); // the mid ring
    m.box('TowerWarm', MX[0], MX[4], 46.1, 46.9, FACE + 3.6, FACE + 4.2);
    // the X braces: bar A rises eastward, bar B westward; drawn where they cross these bays
    var ang = Math.atan2(87, 167.3), len = 188.59, cxm = (BAR_A.x0 + BAR_A.x1) / 2, cym = 46.5;
    m.rbox(ST, [cxm, cym, FACE + 1.4], [len, 2.6, 2.4], [0, 0, ang], { clipX: [MX[0], MX[4]] });
    m.rbox(ST, [cxm, cym, FACE + 1.4], [len, 2.6, 2.4], [0, 0, -ang], { clipX: [MX[0], MX[4]] });
    m.rbox('TowerWarm', [cxm, cym, FACE + 3.0], [len - 4, 0.8, 0.8], [0, 0, ang], { clipX: [MX[0], MX[4]] });
    m.rbox('TowerWarm', [cxm, cym, FACE + 3.0], [len - 4, 0.8, 0.8], [0, 0, -ang], { clipX: [MX[0], MX[4]] });
    m.box(ST, 82.66, 94.66, 42.5, 50.5, FACE + 0.9, FACE + 1.9);
    // the ring (block 2's top) below, the band beyond it, the court's edge inside
    m.box('TowerSoffit', MX[0] - 6, 222, -3, 1, FACE - 30, 192.5);
    m.box('TowerBand', MX[0] - 6, 222, -3, 6, 192.5, 221);
    m.box('TowerLeaf', 146.8, 158.8, 4, 14.5, 170.2, 182.2); m.box('TowerLeaf', 85, 97, 3, 12.8, 170, 182);
    m.cyl('TowerTrunk', 152.79, 2.5, 176.16, 1.2, 3, 'y'); m.cyl('TowerTrunk', 90.99, 2, 176.02, 1.2, 2, 'y');
    // roof posts on block 2's line
    POSTS.forEach(function (px) {
      m.box(TI, px - 1.5, px + 1.5, 1, 91, POST_Z - 1.5, POST_Z + 1.5);
      m.box(TI, px - 2.2, px + 2.2, 3.1, 4.6, POST_Z - 2.2, POST_Z + 2.2);
      m.box(TI, px - 2.2, px + 2.2, 90.6, 92, POST_Z - 2.2, POST_Z + 2.2);
    });
    // the south bridge and its head, inside the court
    m.box(ST, 118.7, 131.5, 30.8, 31.6, 136, 153.3); m.box(OAK, 118.7, 131.5, 31.6, 32, 136, 153.3);
    m.box(ST, 114.04, 136.82, 31.4, 32.2, 153.3, FACE - 2); m.box(OAK, 114.04, 136.82, 32.2, 32.6, 153.3, FACE - 2);
    m.box(ST, 114.04, 136.82, 31.4, 32.6, FACE - 2, FACE);
    guard(m, GUARD_M, 118.9, 136, 118.9, 153.3, 32); guard(m, GUARD_M, 131.3, 136, 131.3, 153.3, 32);
    guard(m, GUARD_M, 136.72, 153.6, 136.72, FACE - 1.6, 32.6); guard(m, GUARD_M, 114.14, 153.6, 114.14, FACE - 1.1, 32.6);
    guard(m, GUARD_M, 114.04, 153.4, 118.7, 153.4, 32.6); guard(m, GUARD_M, 131.5, 153.4, 136.82, 153.4, 32.6);
    // overhead: GUST's roof slab, its eave, and block 3 above it
    m.grp('Overhead (existing)', true);
    m.box('Ghost', MX[0] - 6, 222, 92, 100, FACE - 30, 192.5, { over: true });
    m.box('Ghost', MX[0] - 6, 222, 92, 94, 192.5, 208, { over: true });
    var c15 = Math.cos(-15 * Math.PI / 180), s15 = Math.sin(-15 * Math.PI / 180), corner = [63.52, 232.97], e1 = 240, e2 = 110;
    m.rbox('Ghost', [corner[0] + c15 * e1 / 2 + s15 * e2 / 2, 95, corner[1] + s15 * e1 / 2 - c15 * e2 / 2], [e1, 6, e2], [0, 15 * Math.PI / 180, 0], { over: true });
    m.label('GUST block 3 overhead, from 2,092', 110, 99, 212);
    m.label('GUST roof slab 2,092', 100, 101, 180);
    m.label('Roof post, J x 126.5', 126.5, 52, POST_Z + 2);
    m.label('South bridge', 125, 37, 146);
  }

  // a wall in the lobby's own frame: GUST's sections with the frame's depth on the lobby side
  function wall(m, axis, line, a0, a1, inward, mull, doorAt, top48) {
    var glassT = [[F + 0.6, 45], [48, 68.4]], trans = [[45, 48]];
    if (top48) { glassT.push([69.6, 80.6]); trans.push([68.4, 69.6]); }
    var topY = top48 ? 80.6 : 68.4;
    function b(fin, u0, u1, y0, y1, d0, d1, o) {
      var p0 = line + inward * d0, p1 = line + inward * d1;
      if (axis === 'x') m.box(fin, u0, u1, y0, y1, Math.min(p0, p1), Math.max(p0, p1), o); else m.box(fin, Math.min(p0, p1), Math.max(p0, p1), y0, y1, u0, u1, o);
    }
    var stops = [a0].concat(mull, [a1]), i;
    mull.forEach(function (u) { b(ST, u - 1.2, u + 1.2, F, topY, -0.5, 2.0); });
    for (i = 0; i < stops.length - 1; i++) {
      var s0 = stops[i] + (i === 0 ? 0 : 1.2), s1 = stops[i + 1] - (i === stops.length - 2 ? 0 : 1.2), span = s1 - s0;
      var np = Math.round(span / (PANE + 0.8)), pw = (span - (np - 1) * 0.8) / np, k;
      var hasDoor = doorAt != null && doorAt > s0 && doorAt < s1;
      for (k = 1; k < np; k++) {
        var su = s0 + k * pw + (k - 0.5) * 0.8;
        if (hasDoor && Math.abs(su - doorAt) < 0.5) b(ST, su - 0.4, su + 0.4, 45, topY, -0.3, 1.3);
        else b(ST, su - 0.4, su + 0.4, F, topY, -0.3, 1.3);
      }
      for (k = 0; k < np; k++) {
        var p0 = s0 + k * (pw + 0.8), p1 = p0 + pw, inDoor = hasDoor && p1 > doorAt - DOOR_W / 2 - 0.5 && p0 < doorAt + DOOR_W / 2 + 0.5;
        glassT.forEach(function (t, ti) { if (inDoor && ti === 0) return; b(GL, p0, p1, t[0], t[1], -0.2, 0.2); });
        if (!inDoor) b(ST, p0, p1, F, F + 0.6, -0.3, 1.7);
      }
      trans.forEach(function (t) { b(ST, s0, s1, t[0], t[1], -0.3, 1.7); });
    }
  }
  // a pair of sliding glass leaves in titanium frames, half open; along x at leaf plane z
  function slider(m, xc, z, y0, y1, open) {
    var lw = DOOR_W / 2 + 0.2, t = 0.2;
    [-1, 1].forEach(function (s) {
      var c = xc + s * (lw / 2 + open), a = c - lw / 2, b = c + lw / 2;
      m.box(TI, a, a + 0.5, y0, y1, z - t, z + t); m.box(TI, b - 0.5, b, y0, y1, z - t, z + t);
      m.box(TI, a + 0.5, b - 0.5, y1 - 0.5, y1, z - t, z + t); m.box(TI, a + 0.5, b - 0.5, y0, y0 + 0.8, z - t, z + t);
      m.box(GL, a + 0.5, b - 0.5, y0 + 0.8, y1 - 0.5, z - 0.08, z + 0.08);
      var hx = s < 0 ? b - 0.25 : a + 0.25;
      m.cyl(TI, hx, y0 + 4.2, z - 0.42, 0.16, 3.2, 'y'); m.cyl(TI, hx, y0 + 4.2, z + 0.42, 0.16, 3.2, 'y');
      m.box(TI, c - lw / 4 - 0.3, c - lw / 4 + 0.3, y1, y1 + 0.35, z - 0.15, z + 0.15); m.box(TI, c + lw / 4 - 0.3, c + lw / 4 + 0.3, y1, y1 + 0.35, z - 0.15, z + 0.15);
    });
    m.box(TI, xc - 2 * lw - 0.4, xc + 2 * lw + 0.4, y1 + 0.3, y1 + 0.9, z - 0.4, z + 0.4); // the track
    m.box(TI, xc - 2 * lw - 0.4, xc + 2 * lw + 0.4, y0 - 0.04, y0 + 0.02, z - 0.15, z + 0.15); // the floor guide, flush
    m.box('Hood', xc - 0.5, xc + 0.5, y1 + 0.9, y1 + 1.2, z - 0.25, z + 0.25); // the approach sensor
  }

  function mlLobby(m, top48) {
    var roofB = top48 ? 80.6 : 68.4, i;
    // ---- shell
    m.grp('Lobby shell');
    m.box(ST, LX0 - 1.2, LX1 + 1.2, F - 1.8, F - 0.4, FACE, SLAB_Z, { n: 3, cut: true });                       // steel floor frame
    m.box(ST, LX0 - 1.2, LX1 + 1.2, F - 2.6, F, SLAB_Z - 0.8, SLAB_Z, { n: 1 });           // edge beam, deck side
    m.box(ST, LX0 - 1.2, LX0 - 0.4, F - 2.6, F, FACE, SLAB_Z - 0.8); m.box(ST, LX1 + 0.4, LX1 + 1.2, F - 2.6, F, FACE, SLAB_Z - 0.8);
    m.box('TowerSoffit', LX0 - 0.4, LX1 + 0.4, F - 2.0, F - 1.8, FACE + 2.3, SLAB_Z - 0.8, { n: 3, cut: true }); // soffit panel
    m.box(STONE, LX0 - 0.4, LX1 + 0.4, F - 0.4, F, FACE, SLAB_Z - 0.8, { n: 3, cut: true });           // GUST's stone, cut round bar B
    var subLines = []; for (i = 1; i < 4; i++) subLines = subLines.concat([MX[i]], subsOf(MX[i], MX[i + 1]));
    joints(m, 'TowerJoint', LX0 - 0.4, LX1 + 0.4, FACE + 3.7, SLAB_Z - 0.8, F, 0, 6.9, subLines);
    // bar B comes up through the floor beside the door; a titanium upstand closes the cut
    var bx = BAR_A.x1 - (F - BAR_A.y0) / SLOPE, bw = 1.3 / Math.cos(Math.atan(SLOPE)) / SLOPE;
    m.box(TI, MX[2] + 1.2, bx + bw + 0.4, F, F + 0.6, FACE + 3.45, FACE + 3.6); m.box(TI, bx + bw + 0.1, bx + bw + 0.4, F, F + 0.6, FACE + 0.1, FACE + 3.45, { collar: true });
    m.label('Brace bar B comes through the floor', bx - 4, F + 5, FACE + 3.5);
    // walls: GUST's facade carried round three sides
    wall(m, 'x', FRONT, LX0 + 1.2, LX1 - 1.2, -1, [MX[2], MX[3]], EXIT_X, top48);
    wall(m, 'z', LX0, FACE + 3.9, FRONT - 1.2, 1, [], null, top48);
    wall(m, 'z', LX1, FACE + 3.9, FRONT - 1.2, -1, [], null, top48);
    [LX0, LX1].forEach(function (x) { m.box(ST, x - 0.4, x + 0.4, F, roofB, FACE + 3.5, FACE + 3.9); });
    var ya = barAY(LX0), yb = barBY(LX0), lo = Math.min(ya, yb), hi = Math.max(ya, yb);
    [[F, lo - 2.3], [lo + 2.3, hi - 2.3], [hi + 2.3, roofB]].forEach(function (t) { m.box(GL, LX0 - 0.2, LX0 + 0.2, t[0], t[1], FACE + 2.3, FACE + 3.5); });
    [lo - 2.3, lo + 2.1, hi - 2.3, hi + 2.1].forEach(function (y) { m.box(TI, LX0 - 0.3, LX0 + 0.3, y, y + 0.2, FACE + 2.3, FACE + 3.5, { collar: true }); });
    m.box(GL, LX1 - 0.2, LX1 + 0.2, F, roofB, FACE + 2.3, FACE + 3.5);
    [LX0, LX1].forEach(function (x) { m.box(ST, x - 1.2, x + 1.2, F, roofB, FRONT - 1.4, FRONT + 1.0); });
    // roof: a steel fascia beam on three sides, a titanium drip line, a seamed titanium sheet
    var r0 = roofB, r1 = roofB + 2.4, zb = FACE + 3.6, zf = FRONT + 0.8;
    m.box(ST, LX0 - 1.6, LX1 + 1.6, r0, r1, zf - 0.8, zf); m.box(ST, LX0 - 1.6, LX0 - 0.8, r0, r1, zb, zf - 0.8); m.box(ST, LX1 + 0.8, LX1 + 1.6, r0, r1, zb, zf - 0.8);
    m.box(ST, LX0 - 0.8, LX1 + 0.8, r0, r1, zb, zb + 0.6);
    m.box(TI, LX0 - 1.7, LX1 + 1.7, r1, r1 + 0.25, zf - 0.9, zf + 0.1); m.box(TI, LX0 - 1.7, LX0 - 0.7, r1, r1 + 0.25, zb, zf - 0.9); m.box(TI, LX1 + 0.7, LX1 + 1.7, r1, r1 + 0.25, zb, zf - 0.9);
    m.box(TI, LX0 - 0.8, LX1 + 0.8, r1 - 0.5, r1 - 0.2, zb + 0.6, zf - 0.8);
    subLines.forEach(function (x) { if (x > LX0 + 1 && x < LX1 - 1) m.box(TI, x - 0.12, x + 0.12, r1 - 0.2, r1 + 0.15, zb + 0.6, zf - 0.8); });
    // the glass closer between the roof and GUST's glass, cut round bar A with a titanium collar
    var ax = BAR_A.x0 + (r1 - 0.6 - BAR_A.y0) / SLOPE;
    for (i = 1; i < 4; i++) {
      var a = MX[i] + 1.2, b = MX[i + 1] - 1.2;
      if (ax > a && ax < b) { m.box(GL, a, ax - 3.6, r1 - 0.7, r1 - 0.5, FACE - 0.2, zb); m.box(GL, ax + 3.6, b, r1 - 0.7, r1 - 0.5, FACE - 0.2, zb);
        m.box(TI, ax - 3.6, ax - 3.3, r1 - 1.0, r1 - 0.2, FACE, zb, { collar: true }); m.box(TI, ax + 3.3, ax + 3.6, r1 - 1.0, r1 - 0.2, FACE, zb, { collar: true }); m.box(TI, ax - 3.3, ax + 3.3, r1 - 1.0, r1 - 0.2, zb - 0.15, zb); }
      else m.box(GL, a, b, r1 - 0.7, r1 - 0.5, FACE - 0.2, zb);
    }
    m.label('Brace bar A passes the roof here', ax, r1 + 3, FACE + 2);
    // ---- ceiling and light
    m.grp('Ceiling and light');
    m.box('TowerSoffit', LX0 + 0.4, LX1 - 0.4, r0 + 0.9, r0 + 1.1, zb + 0.6, FRONT - 0.3);
    var glowX = {}; subLines.forEach(function (x) { glowX[Math.round(x)] = x; });
    for (var x = LX0 + 1.6; x < LX1 - 1.4; x += 1.2) m.box(OAK, x - 0.2, x + 0.2, r0, r0 + 0.9, zb + 0.6, FRONT - 0.5);
    subLines.forEach(function (sx) { if (sx > LX0 + 2 && sx < LX1 - 2) m.box('Glow', sx - 0.18, sx + 0.18, r0 + 0.55, r0 + 0.7, zb + 2, FRONT - 2, { lamp: true }); });
    // ---- the two sliding doors
    m.grp('Sliding doors');
    slider(m, DOOR_X, FACE + 3.9, F + 0.05, 44.1, 3.4);
    m.box(TI, DOOR_X - DOOR_W / 2 - 0.35, DOOR_X - DOOR_W / 2, F, 44.4, FACE, FACE + 3.5); m.box(TI, DOOR_X + DOOR_W / 2, DOOR_X + DOOR_W / 2 + 0.35, F, 44.4, FACE, FACE + 3.5);
    m.box(TI, DOOR_X - DOOR_W / 2 - 0.35, DOOR_X + DOOR_W / 2 + 0.35, 44.4, 44.75, FACE, FACE + 3.5);
    m.box(TI, DOOR_X - DOOR_W / 2, DOOR_X + DOOR_W / 2, F - 0.04, F + 0.03, FACE - 2, FACE + 4.4);
    m.label('Sliding door at the bridge', DOOR_X, 50, FACE + 4);
    slider(m, EXIT_X, FRONT - 2.4, F + 0.05, 44.1, 3.4);
    m.box(TI, EXIT_X - DOOR_W / 2 - 0.35, EXIT_X - DOOR_W / 2, F, 45, FRONT - 2.1, FRONT + 0.3); m.box(TI, EXIT_X + DOOR_W / 2, EXIT_X + DOOR_W / 2 + 0.35, F, 45, FRONT - 2.1, FRONT + 0.3);
    m.box(TI, EXIT_X - DOOR_W / 2, EXIT_X + DOOR_W / 2, F - 0.04, F + 0.03, FRONT - 2.8, SLAB_Z);
    m.label('Sliding door to the deck', EXIT_X, 50, FRONT + 1);
    // ---- the host stand: the main desk's smaller twin, 4 by 2 by 3.6
    m.grp('Host stand');
    var hx = 154, hz = 169.0, hy = F;
    m.box('Hood', hx - 1.8, hx + 1.8, hy, hy + 0.3, hz - 0.8, hz + 0.8);
    m.box('BlackStone', hx - 2, hx + 2, hy + 0.3, hy + 3.6, hz - 1, hz + 1);
    m.box('Brass', hx - 2.02, hx + 2.02, hy + 3.5, hy + 3.58, hz + 1, hz + 1.05);
    m.box('BlackStone', hx - 1.4, hx + 1.4, hy + 1.7, hy + 2.7, hz + 1, hz + 1.06);
    m.text('달빛 MOONLIGHT', 'Brass', [hx, hy + 2.2, hz + 1.07], 2.6, 0.7, 's');
    m.box('Brass', hx - 2.05, hx - 2, hy + 2.6, hy + 3.1, hz - 0.3, hz + 0.3); m.text('SKY CAR', 'BlackStone', [hx - 2.06, hy + 2.85, hz], 0.56, 0.3, 'w');
    m.cyl('Brass', hx - 0.9, hy + 3.63, hz + 0.2, 0.7, 0.06, 'y'); m.cyl('Brass', hx - 0.9, hy + 3.95, hz + 0.2, 0.1, 0.6, 'y');
    m.rbox('Hood', [hx - 0.9, hy + 4.35, hz + 0.25], [1.1, 0.75, 0.06], [-0.5, 0, 0]);
    m.cyl('Brass', hx + 0.2, hy + 3.68, hz + 0.45, 0.42, 0.16, 'y'); m.cyl('Brass', hx + 0.2, hy + 3.8, hz + 0.45, 0.1, 0.1, 'y');
    m.cyl('BlackStone', hx + 0.9, hy + 3.7, hz + 0.3, 0.6, 0.2, 'y'); m.cyl('Ceramic', hx + 0.9, hy + 3.8, hz + 0.3, 0.42, 0.08, 'y');
    m.cyl('BlackStone', hx + 1.5, hy + 3.85, hz - 0.45, 0.3, 0.5, 'y'); m.cyl('Brass', hx + 1.47, hy + 4.2, hz - 0.45, 0.05, 0.5, 'y'); m.cyl('Brass', hx + 1.55, hy + 4.15, hz - 0.42, 0.05, 0.45, 'y');
    m.box('Walnut', hx + 0.8, hx + 1.9, hy + 3.6, hy + 3.85, hz - 0.1, hz + 0.25);
    m.box('TowerOak', hx + 0.9, hx + 1.8, hy + 3.85, hy + 4.5, hz - 0.03, hz + 0.05); m.box('TowerOak', hx + 0.9, hx + 1.8, hy + 3.85, hy + 4.45, hz + 0.1, hz + 0.18);
    m.cyl('Brass', hx, roofB - 0.3, hz + 0.4, 0.1, 0.6, 'y'); m.cyl('Brass', hx, roofB - 0.8, hz + 0.4, 0.8, 0.5, 'y'); m.cyl('Glow', hx, roofB - 1.06, hz + 0.4, 0.6, 0.04, 'y', { lamp: true });
    m.label('Host stand', hx, hy + 7, hz);
    // ---- the lounge: two groups in GUST's oak and stone, facing MOONLIGHT across the court
    m.grp('Lounge');
    [92, 107].forEach(function (cx) {
      var sz = 181.2;
      m.box(OAK, cx - 4.2, cx + 4.2, F + 0.6, F + 1.0, sz - 1.6, sz + 1.6);
      [-1, 1].forEach(function (s) { m.box(OAK, cx + s * 4.2 - 0.25, cx + s * 4.2 + 0.25, F + 0.6, F + 2.4, sz - 1.6, sz + 1.6); });
      m.box(OAK, cx - 4.2, cx + 4.2, F + 1.0, F + 3.0, sz + 1.3, sz + 1.6);
      [-2.65, 0, 2.65].forEach(function (d) {
        m.box('OatmealLinen', cx + d - 1.28, cx + d + 1.28, F + 1.0, F + 1.6, sz - 1.5, sz + 1.2);
        m.box('OatmealLinen', cx + d - 1.28, cx + d + 1.28, F + 1.6, F + 2.9, sz + 0.7, sz + 1.3);
      });
      [[-3.9, -1.3], [3.9, -1.3], [-3.9, 1.3], [3.9, 1.3]].forEach(function (q) { m.box(ST, cx + q[0] - 0.15, cx + q[0] + 0.15, F, F + 0.6, sz + q[1] - 0.15, sz + q[1] + 0.15); });
      [-1, 1].forEach(function (s) { // an armchair each side, facing in
        var ax = cx + s * 5.3, az = 175.4;
        m.box(OAK, ax - 1.5, ax + 1.5, F + 0.6, F + 1.0, az - 1.5, az + 1.5);
        m.box(OAK, ax - 1.5, ax + 1.5, F + 1.0, F + 2.3, az - 1.5, az - 1.25); m.box(OAK, ax - 1.5, ax + 1.5, F + 1.0, F + 2.3, az + 1.25, az + 1.5);
        m.box(OAK, ax + s * 1.25 - 0.13, ax + s * 1.25 + 0.13, F + 1.0, F + 3.0, az - 1.25, az + 1.25);
        m.box('OatmealLinen', ax - 1.1, ax + 1.1, F + 1.0, F + 1.6, az - 1.2, az + 1.2);
        m.box('OatmealLinen', ax + s * 0.6, ax + s * 1.1, F + 1.6, F + 2.9, az - 1.2, az + 1.2);
        [[-1.3, -1.3], [1.3, -1.3], [-1.3, 1.3], [1.3, 1.3]].forEach(function (q) { m.box(ST, ax + q[0] - 0.12, ax + q[0] + 0.12, F, F + 0.6, az + q[1] - 0.12, az + q[1] + 0.12); });
      });
      m.box(STONE, cx - 2, cx + 2, F + 1.3, F + 1.55, 174.2, 176.6); m.box(OAK, cx - 1.8, cx + 1.8, F + 1.0, F + 1.3, 174.4, 176.4);
      [[-1.6, -0.8], [1.6, -0.8], [-1.6, 0.8], [1.6, 0.8]].forEach(function (q) { m.box(OAK, cx + q[0] - 0.12, cx + q[0] + 0.12, F, F + 1.0, 175.4 + q[1] - 0.12, 175.4 + q[1] + 0.12); });
      m.cyl('Ceramic', cx - 0.6, F + 1.75, 175.2, 0.5, 0.4, 'y'); m.cyl('Ceramic', cx + 0.5, F + 1.63, 175.7, 0.7, 0.14, 'y');
    });
    m.box(STONE, 97.3, 101.7, F, F + 2.2, 182.2, 184.0); m.box('TowerLeaf', 97.6, 101.4, F + 2.0, F + 3.4, 182.5, 183.7); m.box('TowerJoint', 97.3, 101.7, F + 1.0, F + 1.05, 182.17, 182.2);
    m.label('Lounge', 99.5, F + 7, 177);
    // ---- the bar
    m.grp('Bar');
    var bx0 = 169.6, bx1 = 172.1, bz0 = 167.8, bz1 = 176.8, by = F;
    m.box('Hood', bx0 + 0.2, bx1, by, by + 0.3, bz0 + 0.1, bz1 - 0.1);
    m.box('Black', bx0, bx1, by + 0.3, by + 3.4, bz0, bz1);
    m.box('BlackStone', bx0 - 0.5, bx1 + 0.1, by + 3.4, by + 3.7, bz0 - 0.3, bz1 + 0.3);
    m.box('Brass', bx0 - 0.56, bx0 - 0.5, by + 3.4, by + 3.7, bz0 - 0.36, bz1 + 0.36); m.box('Brass', bx1 + 0.1, bx1 + 0.16, by + 3.4, by + 3.7, bz0 - 0.36, bz1 + 0.36);
    m.box('Brass', bx0 - 0.5, bx1 + 0.1, by + 3.4, by + 3.7, bz0 - 0.36, bz0 - 0.3); m.box('Brass', bx0 - 0.5, bx1 + 0.1, by + 3.4, by + 3.7, bz1 + 0.3, bz1 + 0.36);
    m.box('Brass', bx0 - 0.03, bx0, by + 2.3, by + 2.38, bz0, bz1);
    m.box('Glow', bx0 - 0.4, bx0 - 0.1, by + 3.3, by + 3.4, bz0 + 0.2, bz1 - 0.2, { lamp: true });
    m.cyl('Brass', bx0 - 0.7, by + 0.8, (bz0 + bz1) / 2, 0.2, bz1 - bz0 - 0.4, 'z');
    [bz0 + 0.6, (bz0 + bz1) / 2, bz1 - 0.6].forEach(function (z) { m.box('Brass', bx0 - 0.7, bx0, by + 0.74, by + 0.86, z - 0.06, z + 0.06); });
    [169.4, 172.3, 175.2].forEach(function (z) { // three stools
      var sx = bx0 - 1.55;
      m.cyl('Black', sx, by + 0.08, z, 1.5, 0.16, 'y'); m.cyl('Black', sx, by + 1.3, z, 0.24, 2.3, 'y'); m.ring('Brass', sx, by + 0.9, z, 0.75, 0.66);
      m.cyl('Brass', sx, by + 2.42, z, 1.5, 0.1, 'y'); m.cyl('CognacLeather', sx, by + 2.67, z, 1.6, 0.4, 'y');
    });
    m.box('Brass', bx0 - 0.3, bx0 + 0.5, by + 3.7, by + 3.74, bz0 + 0.3, bz0 + 1.3); m.rbox('Hood', [bx0 + 0.1, by + 3.95, bz0 + 0.8], [0.06, 0.6, 0.85], [0, 0, 0.5]);
    // the tea urn
    var ux = bx1 - 0.8, uz = bz1 - 1.4;
    m.cyl('Brass', ux, by + 3.78, uz, 1.0, 0.16, 'y'); m.cyl('Brass', ux, by + 4.6, uz, 1.2, 1.5, 'y'); m.cyl('Brass', ux, by + 5.42, uz, 1.0, 0.14, 'y'); m.cyl('Brass', ux, by + 5.6, uz, 0.2, 0.24, 'y');
    m.cyl('Brass', ux - 0.75, by + 4.2, uz, 0.14, 0.4, 'x'); m.box('Hood', ux - 1.0, ux - 0.9, by + 4.2, by + 4.5, uz - 0.05, uz + 0.05);
    m.cyl('Brass', ux, by + 4.9, uz - 0.7, 0.12, 0.3, 'z'); m.cyl('Brass', ux, by + 4.9, uz + 0.7, 0.12, 0.3, 'z');
    m.box('Walnut', bx1 - 1.6, bx1 - 0.2, by + 3.7, by + 3.8, bz0 + 2.4, bz0 + 4.2);
    [0, 1, 2].forEach(function (k) { m.cyl('Ceramic', bx1 - 1.2, by + 4.0, bz0 + 2.8 + k * 0.5, 0.4, 0.4, 'y'); m.cyl('Ceramic', bx1 - 0.6, by + 4.0, bz0 + 2.8 + k * 0.5, 0.4, 0.4, 'y'); });
    // the glass-front fridge on the back bar, against the end wall
    var fx0 = 173.9, fx1 = 175.9, fz0 = 168.4, fz1 = 172.8;
    m.box('Black', fx1 - 0.15, fx1, by, by + 6.4, fz0, fz1); m.box('Black', fx0, fx1 - 0.15, by, by + 6.4, fz0, fz0 + 0.15); m.box('Black', fx0, fx1 - 0.15, by, by + 6.4, fz1 - 0.15, fz1);
    m.box('Black', fx0, fx1 - 0.15, by + 6.25, by + 6.4, fz0 + 0.15, fz1 - 0.15); m.box('Black', fx0, fx1 - 0.15, by, by + 0.5, fz0 + 0.15, fz1 - 0.15);
    m.box('Glass', fx0 - 0.06, fx0, by + 0.5, by + 6.25, fz0 + 0.1, fz1 - 0.1); m.cyl('Brass', fx0 - 0.2, by + 3.4, fz0 + 0.5, 0.12, 2.4, 'y');
    m.box('Brass', fx0 - 0.07, fx0 - 0.06, by + 6.25, by + 6.33, fz0, fz1);
    m.box('Glow', fx0 + 0.1, fx0 + 0.2, by + 6.1, by + 6.2, fz0 + 0.3, fz1 - 0.3, { lamp: true });
    [1.4, 2.9, 4.4].forEach(function (h, ti) {
      m.box('Stainless', fx0 + 0.1, fx1 - 0.2, by + h, by + h + 0.06, fz0 + 0.15, fz1 - 0.15);
      if (ti < 2) for (var k = 0; k < 8; k++) m.cyl(ti === 0 ? 'SojuGlass' : 'Ceramic', fx0 + 0.5 + (k % 2) * 0.6, by + h + 0.56, fz0 + 0.6 + Math.floor(k / 2) * 1.05, 0.34, 1.0, 'y');
    });
    for (var k2 = 0; k2 < 8; k2++) m.cyl(k2 < 4 ? 'SojuGlass' : 'Ceramic', fx0 + 0.5 + (k2 % 2) * 0.6, by + 1.02, fz0 + 0.6 + Math.floor(k2 / 2) * 1.05, 0.34, 1.0, 'y');
    m.box('Black', fx0, fx1, by, by + 3.4, fz1 + 0.3, fz1 + 4.2); m.box('BlackStone', fx0 - 0.1, fx1, by + 3.4, by + 3.6, fz1 + 0.2, fz1 + 4.3); m.box('Brass', fx0 - 0.14, fx0 - 0.1, by + 3.4, by + 3.6, fz1 + 0.2, fz1 + 4.3);
    m.label('Bar', 171, by + 8.5, 172);
    // ---- signs
    m.grp('SKY CAR signs');
    m.box(ST, EXIT_X - 6, EXIT_X + 6, 45.3, 47.7, FRONT + 0.3, FRONT + 0.5); m.text('SKY CAR', 'Brass', [EXIT_X, 46.5, FRONT + 0.52], 9, 1.5, 's');
    m.box('Glow', EXIT_X - 5.6, EXIT_X + 5.6, 45.05, 45.2, FRONT + 0.3, FRONT + 0.45, { lamp: true });
    m.box(ST, DOOR_X - 6, DOOR_X + 6, 45.3, 47.7, FACE - 2.3, FACE - 2.1); m.text('SKY CAR', 'Brass', [DOOR_X, 46.5, FACE - 2.32], 9, 1.5, 'n');
    m.box('Glow', DOOR_X - 5.6, DOOR_X + 5.6, 45.05, 45.2, FACE - 2.25, FACE - 2.1, { lamp: true });
  }

  // one tapered steel bracket along z on line x: web, flanges, stiffeners, a bolted titanium root plate
  function bracketZ(m, x, z0, z1, yTop, d0, d1, rootOnPost) {
    m.taper(ST, 'z', z0, z1, x - 0.4, x + 0.4, yTop, d0, d1);
    m.box(ST, x - 0.9, x + 0.9, yTop - 0.4, yTop, z0, z1);
    var L = z1 - z0, sl = Math.atan2(d0 - d1, L), fl = Math.sqrt(L * L + (d0 - d1) * (d0 - d1));
    m.rbox(ST, [x, yTop - (d0 + d1) / 2 - 0.1, (z0 + z1) / 2], [1.8, 0.4, fl], [-sl, 0, 0]);
    for (var z = z0 + 10; z < z1 - 4; z += 12) { var d = d0 + (d1 - d0) * (z - z0) / L; if (d > 2.2) m.box(ST, x - 0.85, x + 0.85, yTop - d + 0.2, yTop - 0.4, z - 0.15, z + 0.15); }
    m.box(TI, x - 1.5, x + 1.5, yTop - d0 - 1, yTop + 0.2, z0 - 0.4, z0);
    if (!rootOnPost) { m.box(TI, x - 0.9, x + 0.9, yTop - 1.5, yTop, z0 - 1.7, z0 - 0.4); m.box(TI, x - 0.9, x + 0.9, yTop - d0 / 2 - 0.75, yTop - d0 / 2 + 0.75, z0 - 1.7, z0 - 0.4); }
    [0.15, 0.5, 0.85].forEach(function (f) { [-1.1, 1.1].forEach(function (s) { m.cyl(TI, x + s, yTop - d0 * f, z0 + 0.1, 0.5, 0.5, 'z'); }); });
    m.box(ST, x - 0.9, x + 0.9, yTop - d1 - 0.3, yTop, z1, z1 + 0.3);
    if (rootOnPost) { m.box(TI, x - 2.0, x + 2.0, yTop - d0 - 1.6, yTop - d0 - 1, z0 - 3.9, z0, { collar: true }); m.box(TI, x - 2.0, x + 2.0, yTop - 0.2, yTop + 0.4, z0 - 3.9, z0, { collar: true }); }
  }
  function bracketX(m, z, x0, x1, yTop, d0, d1) { // x0 is the root
    var lo = Math.min(x0, x1), hi = Math.max(x0, x1), L = hi - lo;
    m.taper(ST, 'x', x0, x1, z - 0.3, z + 0.3, yTop, d0, d1);
    m.box(ST, lo, hi, yTop - 0.3, yTop, z - 0.7, z + 0.7);
    var sl = Math.atan2(d0 - d1, L) * (x1 > x0 ? 1 : -1), fl = Math.sqrt(L * L + (d0 - d1) * (d0 - d1));
    m.rbox(ST, [(x0 + x1) / 2, yTop - (d0 + d1) / 2 - 0.1, z], [fl, 0.3, 1.4], [0, 0, sl]);
    m.box(TI, x0 - 0.2, x0 + 0.2, yTop - d0 - 0.6, yTop, z - 1.1, z + 1.1);
  }

  function mlDeck(m, key) {
    var o = ML_OPT[key], x0 = o.x0, x1 = o.x1, z0 = SLAB_Z, z1 = o.z1, i;
    m.grp('Deck');
    m.box(ST, x0, x1, F - 2.6, F, z1 - 0.8, z1); m.box(ST, x0, x0 + 0.8, F - 2.6, F, z0, z1 - 0.8); m.box(ST, x1 - 0.8, x1, F - 2.6, F, z0, z1 - 0.8);
    var lobbyA = Math.max(x0, LX0 - 1.2), lobbyB = Math.min(x1, LX1 + 1.2);
    function clearOfPosts(a, b) { var out = [], at = a; POSTS.forEach(function (p) { if (p - 1.9 > at && p + 1.9 < b) { out.push([at, p - 1.9]); at = p + 1.9; } }); out.push([at, b]); return out; }
    function sideStart(x) { return x < LX0 - 2 || x > LX1 + 2 ? z0 : (Math.abs(x - LX0) < 3 || Math.abs(x - LX1) < 3) ? FRONT + 1.3 : FRONT + 0.55; }
    if (x0 < lobbyA) clearOfPosts(x0 + 0.8, lobbyA).forEach(function (r) { m.box(ST, r[0], r[1], F - 2.6, F, z0, z0 + 0.8); });
    if (x1 > lobbyB) clearOfPosts(lobbyB, x1 - 0.8).forEach(function (r) { m.box(ST, r[0], r[1], F - 2.6, F, z0, z0 + 0.8); });
    m.box(TI, x0 - 0.06, x1 + 0.06, F - 0.5, F - 0.2, z1, z1 + 0.06); m.box(TI, x0 - 0.06, x0, F - 0.5, F - 0.2, z0, z1); m.box(TI, x1, x1 + 0.06, F - 0.5, F - 0.2, z0, z1);
    var postsIn = POSTS.filter(function (p) { return p > x0 && p < x1; });
    m.box(STONE, x0 + 0.8, x1 - 0.8, F - 0.6, F, z0, z1 - 0.8, { n: 1 + 2 * postsIn.length, cut: true });
    m.box(ST, x0 + 0.8, x1 - 0.8, F - 1.2, F - 0.6, z0, z1 - 0.8, { n: 1 + 2 * postsIn.length, cut: true });
    joints(m, 'TowerJoint', x0 + 0.8, x1 - 0.8, POST_Z + 2.1, z1 - 0.8, F, 8, 8);
    for (var z = z0 + 12; z < z1 - 2; z += 12) m.box(ST, x0 + 0.8, x1 - 0.8, F - 2.4, F - 1.2, z - 0.3, z + 0.3);
    var lines = o.lines.map(function (l) { return l[0]; }).filter(function (x) { return x > x0 && x < x1; }), stops = [x0 + 0.8].concat(lines, [x1 - 0.8]);
    for (i = 0; i < stops.length - 1; i++) if (stops[i + 1] - stops[i] > 2) m.box('TowerSoffit', stops[i] + 0.9, stops[i + 1] - 0.9, F - 2.6, F - 2.4, z0 + 0.8, z1 - 0.8, { cut: true });
    postsIn.forEach(function (p) { // a titanium collar where a roof post passes through the deck
      m.box(TI, p - 2.0, p + 2.0, F - 0.1, F + 0.25, POST_Z - 2.0, POST_Z - 1.5); m.box(TI, p - 2.0, p + 2.0, F - 0.1, F + 0.25, POST_Z + 1.5, POST_Z + 2.0);
      m.box(TI, p - 2.0, p - 1.5, F - 0.1, F + 0.25, POST_Z - 1.5, POST_Z + 1.5); m.box(TI, p + 1.5, p + 2.0, F - 0.1, F + 0.25, POST_Z - 1.5, POST_Z + 1.5);
    });
    if (!(126.5 > x0 && 126.5 < x1)) m.box(TI, 125.6, 127.4, F - 1.2, F - 0.8, SLAB_Z - 0.2, POST_Z - 1.5); // B: a cleat ties the free post to the lobby's edge beam
    m.grp('Guard');
    guard(m, GUARD_M, x0 + 0.3, z1 - 0.3, x1 - 0.3, z1 - 0.3, F); guard(m, GUARD_M, x0 + 0.3, sideStart(x0 + 0.3), x0 + 0.3, z1 - 0.5, F); guard(m, GUARD_M, x1 - 0.3, sideStart(x1 - 0.3), x1 - 0.3, z1 - 0.5, F);
    if (x0 < lobbyA) clearOfPosts(x0 + 0.5, lobbyA - 0.2).forEach(function (r) { guard(m, GUARD_M, r[0], z0 + 0.3, r[1], z0 + 0.3, F); });
    if (x1 > lobbyB) clearOfPosts(lobbyB + 0.2, x1 - 0.5).forEach(function (r) { guard(m, GUARD_M, r[0], z0 + 0.3, r[1], z0 + 0.3, F); });
    m.grp('Pads');
    o.pads.forEach(function (p, k) { pad(m, 'Brass', k + 1, p[0], F, p[1], k === 2, 1, ST); });
    m.grp('Brackets');
    o.lines.forEach(function (l) {
      var long = l[1] > 200;
      if (l[2] === 'post') bracketZ(m, l[0], POST_Z + 1.9, l[1], F - 2.6, 12, 1.6, true);
      else bracketZ(m, l[0], FACE + 4.0, l[1], F - 2.6, long ? 14.6 : 7, 1.6, false);
    });
    if (o.wings) o.wings.zs.forEach(function (z) {
      bracketX(m, z, o.wings.from + 0.5, o.wings.to, F - 2.6, o.wings.d0, 1.2);
      if (o.wings.west) bracketX(m, z, 177.32 - 0.5, o.wings.west, F - 2.6, 6, 1.2);
    });
    var c0 = o.pads[0], c1 = o.pads[1];
    car(m, c0[0], F, c0[1]); car(m, c1[0], F, c1[1]);
    m.label('Deck ' + (x1 - x0) + ' by ' + Math.round((z1 - z0) * 100) / 100, (x0 + x1) / 2, F + 0.4, z1 + 5);
  }

  function moonlight(key, top48) {
    var m = new Model(); mlContext(m); mlLobby(m, top48); mlDeck(m, key);
    var o = ML_OPT[key];
    m.info = { floor: F, bounds: [Math.min(o.x0, LX0) - 4, Math.max(o.x1, LX1) + 4, FACE - 26, o.z1 + 4], sect: o.sect, sectY: [-36, 64], planCut: F + 11,
      inside: { pos: [118, F + 6.2, 182.4], look: [158, F + 6.5, 172] } };
    return m;
  }

  // =============================================================================================================
  // The Sky Garden bay. SKY GATE's study frame: x along the guard, z out toward GUST, y = studs above the street less 1,701.
  // =============================================================================================================
  var BR = 'TowerAccentMetalSkyGate', GUARD_S = { pane: 'TowerGuardGlass', rail: 'TowerRail', shoe: 0.3, top: 4.5 };
  var GZ = 108.2, FACEZ = 187.5, RISE = 0.9, GATE = [74, 86];
  var SG_OPT = {
    ledge: { name: 'Ledge: a raised stone deck on the ledge', z0: 108.65, z1: FACEZ, pads: [[20, 160], [50, 160], [80, 160]] },
    face: { name: 'Past the face: a bracketed deck', z0: FACEZ, z1: 248, pads: [[20, 228], [50, 228], [80, 228]] }
  };
  function sgContext(m, key) {
    m.grp('SKY GATE (existing)', true);
    m.box('TowerPave', -200, 200, -2, 0, 40, GZ + 0.45);
    m.box(OAK, -107.1, 107.1, 0, RISE, 73.8, 107.1);
    m.box('TowerSoffit', -200, 200, -2, 0, GZ + 0.45, FACEZ);
    m.box('TowerStone', -200, 200, -60, -2, 40, FACEZ);
    // the park's guard, with the gate's gap
    m.box('TowerStone', -161.5, GATE[0], 0, RISE, GZ - 0.45, GZ + 0.45); m.box('TowerStone', GATE[1], 161.5, 0, RISE, GZ - 0.45, GZ + 0.45);
    guard(m, GUARD_S, -161.5, GZ, GATE[0], GZ, RISE); guard(m, GUARD_S, GATE[1], GZ, 161.5, GZ, RISE);
    [22.5, 45, 67.5, -22.5, -45, -67.5].forEach(function (x) { m.cyl(BR, x, RISE + 1.6, 104.4, 0.4, 3.2, 'y'); m.cyl('TowerSteel', x, RISE + 3.5, 104.4, 0.9, 2.2, 'z'); });
    [[29.25, 38.25], [51.75, 60.75], [-38.25, -29.25], [-60.75, -51.75]].forEach(function (b) { m.box('TowerStone', b[0], b[1], RISE, RISE + 1.6, 95.2, 97.4); });
    // Bp's band past the face: the eave, its rail and its brass lip
    var cut = key === 'face' ? [0, 100] : null;
    m.taper('TowerBand', 'z', FACEZ, 206.5, -200, 200, -1, 32, 2.5);
    m.box('TowerBand', -200, 200, -3, -1, FACEZ, 210.2);
    function run(fin, y0, y1, za, zb) {
      if (!cut) { m.box(fin, -200, 200, y0, y1, za, zb); return; }
      m.box(fin, -200, cut[0], y0, y1, za, zb); m.box(fin, cut[1], 200, y0, y1, za, zb);
      m.box('Cut', cut[0], cut[1], y0, y1, za, zb);
    }
    run('TowerBand', -1, 4, 203.8, 204.5); run(BR, -2, 1.6, 206.5, 210.2);
    // the legs either side of the opening
    m.grp('Overhead (existing)', true);
    m.box('Ghost', 162.5, 200, -60, 110, 40, FACEZ, { over: true }); m.box('Ghost', -200, -162.5, -60, 110, 40, FACEZ, { over: true });
    m.label('SKY GATE east leg', 172, 40, 150); m.label('SKY GATE west leg', -172, 40, 150); m.label('The park\'s mouth, 325 between the legs', 0, 30, 150); m.label('Observation deck', 20, 4, 90); m.label('The park\'s guard', -30, 7, GZ);
    m.label('Bp band rail and lip', -40, 7, 206);
  }
  function sgGate(m) {
    m.grp('Gate in the guard');
    GATE.forEach(function (x) { m.box(BR, x - 0.3, x + 0.3, RISE, RISE + 4.5, GZ - 0.3, GZ + 0.3); m.box(BR, x - 0.4, x + 0.4, RISE + 4.5, RISE + 4.7, GZ - 0.4, GZ + 0.4); m.box('TowerStone', x - 0.5, x + 0.5, 0, RISE, GZ - 0.5, GZ + 0.5); });
    m.box('TowerStone', GATE[0] + 0.5, GATE[1] - 0.5, 0, RISE, GZ - 0.45, GZ + 0.45); m.box(BR, GATE[0] + 0.5, GATE[1] - 0.5, RISE - 0.03, RISE + 0.02, GZ - 0.1, GZ + 0.1);
    m.label('Gate, 12 clear', 80, 8, GZ);
  }
  function sgSign(m, x, z, face) {
    m.box('TowerStone', x - 1.4, x + 1.4, RISE, RISE + 8, z - 0.4, z + 0.4); m.box(BR, x - 1.5, x + 1.5, RISE + 8, RISE + 8.2, z - 0.5, z + 0.5);
    m.box('TowerStone', x - 1.7, x + 1.7, RISE, RISE + 0.5, z - 0.7, z + 0.7);
    var d = face === 'n' ? -1 : 1;
    m.box(BR, x - 1.1, x + 1.1, RISE + 4.6, RISE + 7.2, z + d * 0.4, z + d * 0.46); m.text('SKY\nCAR', 'TowerStone', [x, RISE + 5.9, z + d * 0.47], 2.0, 2.3, face);
    m.box('Glow', x - 1.0, x + 1.0, RISE + 0.5, RISE + 0.6, z + d * 0.45, z + d * 0.6, { lamp: true });
  }
  function sgBench(m, x0, x1, z) {
    [x0 + 1.2, (x0 + x1) / 2, x1 - 1.2].forEach(function (x) { m.box('TowerStone', x - 0.6, x + 0.6, RISE, RISE + 1.3, z - 1.1, z + 1.1); m.box(BR, x - 0.62, x + 0.62, RISE, RISE + 0.12, z - 1.12, z + 1.12); });
    for (var k = 0; k < 5; k++) m.box(OAK, x0, x1, RISE + 1.3, RISE + 1.6, z - 1.2 + k * 0.5, z - 0.8 + k * 0.5);
    m.box(BR, x0, x1, RISE + 1.42, RISE + 1.5, z + 1.2, z + 1.24);
    m.label('Waiting bench', (x0 + x1) / 2 - 4, RISE + 5, z - 5);
  }
  function sgDeckTop(m, x0, x1, z0, z1, open) { // the stone top common to both: kerb, paving, joints, a brass line inside the kerb
    var y = RISE;
    m.box('TowerStone', x0, x1, 0, y, z1 - 1, z1); m.box('TowerStone', x0, x0 + 1, 0, y, z0, z1 - 1); m.box('TowerStone', x1 - 1, x1, 0, y, z0, z1 - 1);
    m.box('TowerPave', x0 + 1, x1 - 1, y - 0.5, y, z0, z1 - 1);
    joints(m, 'TowerJoint', x0 + 1, x1 - 1, z0, z1 - 1, y, 8, 8);
    m.box(BR, x0 + 1, x1 - 1, y - 0.02, y + 0.02, z1 - 1.25, z1 - 1.05); m.box(BR, x0 + 1.05, x0 + 1.25, y - 0.02, y + 0.02, z0, z1 - 1.25); m.box(BR, x1 - 1.25, x1 - 1.05, y - 0.02, y + 0.02, z0, z1 - 1.25);
    m.grp('Guard');
    guard(m, GUARD_S, x0 + 0.5, z1 - 0.5, x1 - 0.5, z1 - 0.5, y); guard(m, GUARD_S, x0 + 0.5, z0 + open, x0 + 0.5, z1 - 0.7, y); guard(m, GUARD_S, x1 - 0.5, z0 + open, x1 - 0.5, z1 - 0.7, y);
  }
  function skyGarden(key) {
    var m = new Model(), o = SG_OPT[key], y = RISE;
    sgContext(m, key); sgGate(m);
    if (key === 'ledge') {
      m.grp('Deck');
      m.box('TowerStone', 0, 100, 0, y, o.z0, o.z0 + 0.0001, { n: 0 });
      sgDeckTop(m, 0, 100, o.z0, o.z1, 0.3);
      m.grp('Deck'); m.box('TowerSoffit', 1, 99, 0, y - 0.5, o.z0, o.z1 - 1);
      m.grp('Bench and signs'); sgBench(m, 88, 98.5, 137.5); sgSign(m, 70.5, 112.5, 'n'); sgSign(m, 93, 141.5, 's');
    } else {
      m.grp('Walk across the ledge');
      m.box('TowerStone', GATE[0] - 1, GATE[0], 0, y, GZ + 0.45, FACEZ); m.box('TowerStone', GATE[1], GATE[1] + 1, 0, y, GZ + 0.45, FACEZ);
      m.box('TowerPave', GATE[0], GATE[1], y - 0.5, y, GZ + 0.45, FACEZ); m.box('TowerSoffit', GATE[0], GATE[1], 0, y - 0.5, GZ + 0.45, FACEZ);
      joints(m, 'TowerJoint', GATE[0], GATE[1], GZ + 0.45, FACEZ, y, 99, 8);
      m.box(BR, GATE[0] + 0.05, GATE[0] + 0.25, y - 0.02, y + 0.02, GZ + 0.45, FACEZ); m.box(BR, GATE[1] - 0.25, GATE[1] - 0.05, y - 0.02, y + 0.02, GZ + 0.45, FACEZ);
      guard(m, GUARD_S, GATE[0] - 0.5, GZ + 0.6, GATE[0] - 0.5, FACEZ + 0.3, y); guard(m, GUARD_S, GATE[1] + 0.5, GZ + 0.6, GATE[1] + 0.5, FACEZ + 0.3, y);
      m.grp('Deck');
      m.box('TowerBronze', 0, 100, -1.6, 0, o.z1 - 0.8, o.z1); m.box('TowerBronze', 0, 0.8, -1.6, 0, o.z0, o.z1 - 0.8); m.box('TowerBronze', 99.2, 100, -1.6, 0, o.z0, o.z1 - 0.8);
      m.box('TowerBronze', 0.8, 99.2, -0.6, 0, o.z0, o.z1 - 0.8); m.box('TowerSoffit', 0.8, 99.2, -1.6, -1.4, 210.4, o.z1 - 0.8);
      for (var z = 222; z < o.z1 - 2; z += 12) m.box('TowerBronze', 0.8, 99.2, -1.4, -0.6, z - 0.3, z + 0.3);
      sgDeckTop(m, 0, 100, o.z0, o.z1, 0.3);
      guard(m, GUARD_S, 0.75, o.z0 + 0.5, GATE[0] - 0.75, o.z0 + 0.5, y); guard(m, GUARD_S, GATE[1] + 0.75, o.z0 + 0.5, 99.25, o.z0 + 0.5, y);
      m.grp('Brackets');
      [10, 30, 50, 70, 90].forEach(function (x) {
        var za = FACEZ, ya = -40, zb = o.z1 - 2, yb = -3.4, L = Math.sqrt((zb - za) * (zb - za) + (yb - ya) * (yb - ya)), an = Math.atan2(yb - ya, zb - za);
        m.rbox('TowerBronze', [x, (ya + yb) / 2, (za + zb) / 2], [1.2, 2.6, L], [-an, 0, 0]);
        m.rbox(BR, [x, (ya + yb) / 2 - 1.5, (za + zb) / 2 + 0.8], [1.3, 0.14, L - 6], [-an, 0, 0]);
        m.box(BR, x - 1.4, x + 1.4, ya - 3.5, ya + 3, za, za + 0.6);
        [-0.9, 0.9].forEach(function (s) { [-2.4, 1.8].forEach(function (h) { m.cyl(BR, x + s, ya + h, za + 0.7, 0.5, 0.3, 'z'); }); });
        m.box('TowerBronze', x - 0.6, x + 0.6, -3.4, -1.6, 211, zb + 1.2); m.box(BR, x - 0.9, x + 0.9, -4.2, -1.6, zb - 1.2, zb + 1.2);
        m.box('TowerBronze', x - 0.4, x + 0.4, -11.5, -3.4, 229.6, 230.4);
      });
      m.grp('Bench and signs'); sgBench(m, 88, 98.5, 193.5); sgSign(m, 70.5, 112.5, 'n'); sgSign(m, 93, 197.5, 's');
      m.label('Cut: 100 of Bp\'s band rail and lip', 30, 9, 207);
    }
    m.grp('Pads');
    o.pads.forEach(function (p, k) { pad(m, BR, k + 1, p[0], y, p[1], k === 2, 1, 'TowerBronze'); });
    car(m, o.pads[0][0], y, o.pads[0][1]); car(m, o.pads[1][0], y, o.pads[1][1]);
    m.label('Deck 100 by ' + Math.round((o.z1 - o.z0) * 100) / 100, 50, y + 0.4, o.z1 + 5);
    m.info = { floor: y, bounds: key === 'ledge' ? [-176, 176, 84, o.z1 + 6] : [-14, 114, 84, o.z1 + 6], flat: [-14, 114, 84, o.z1 + 6], zoom: key === 'ledge' ? 0.62 : 1, sect: 50, sectY: [-48, 26], planCut: y + 11 };
    return m;
  }

  function count(m) { var by = {}, total = 0; m.parts.forEach(function (p) { if (p.ctx) return; by[p.g] = (by[p.g] || 0) + p.n; total += p.n; }); return { by: by, total: total }; }
  return { CAR: CAR, PAD: PAD, ML_OPT: ML_OPT, SG_OPT: SG_OPT, moonlight: moonlight, skyGarden: skyGarden, count: count,
    K: { F: F, FACE: FACE, MX: MX, LX0: LX0, LX1: LX1, FRONT: FRONT, SLAB_Z: SLAB_Z, POSTS: POSTS, POST_Z: POST_Z, DOOR_X: DOOR_X, DOOR_W: DOOR_W, EXIT_X: EXIT_X, RISE: RISE, GATE: GATE } };
})();
if (typeof module !== 'undefined') module.exports = SkyBays;
