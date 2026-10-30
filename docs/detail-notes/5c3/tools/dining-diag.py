"""diag.py RP.py [SVG_OUT]: run a render_plan copy, print the official checks' summary lines plus
dining diagnostics: hood circles inside a raft and clear of cut-outs; gaps between registered
main-floor items below CLEAR_AISLE (furniture-to-furniture, which the plan does not check); seat counts."""
import importlib.util, io, math, sys, contextlib

path = sys.argv[1]
spec = importlib.util.spec_from_file_location("rpx", path)
rp = importlib.util.module_from_spec(spec)
sys.argv = [path, sys.argv[2] if len(sys.argv) > 2 else "/dev/null"]
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    spec.loader.exec_module(rp)
    svg, W, H = rp.build()
    if sys.argv[1] != "/dev/null":
        open(sys.argv[1], "w").write(svg)
    rp.clearance_report(); rp.corona_report(); rp.umbra_spine_report(); rp.walk_report()
full = buf.getvalue()
for line in full.splitlines():
    if line.startswith(("column clearance", "column drink", "corona", "UMBRA spine", "walkability", "  UNREACH")) or \
            (line.startswith("  ") and not line.startswith(("  ok", "  tightest"))):
        print(line)
    if line.startswith("  tightest") and " main " in line:
        print(line)

# hoods
def hood_ok(cx, cy, r):
    for (x0, y0, x1, y1) in rp.RAFTS:
        if x0 <= cx - r and cx + r <= x1 and y0 <= cy - r and cy + r <= y1:
            for (a, b, c, d) in rp.raft_cutouts(x0, y0, x1, y1):
                dx = max(a - cx, 0, cx - c); dy = max(b - cy, 0, cy - d)
                if math.hypot(dx, dy) < r:
                    return False, "in cut-out"
            # margin to raft edge
            return True, round(min(cx - r - x0, x1 - cx - r, cy - r - y0, y1 - cy - r), 2)
    return False, "outside every raft"

hoods = []
zones = [("south", rp.DINING_SOUTH), ("core", rp.DINING_CORE), ("north", rp.DINING_NORTH),
         ("north banquette", rp.DINING_NORTH_BANQUETTE), ("wing", rp.DINING_WING)]
for z, rows in zones:
    for (cx, cy, seats, rot, sides) in rows:
        hoods.append((z, cx, cy, seats))
for (cx, cy, seats, rot, mouth) in rp.DINING_BOOTHS:
    hoods.append(("booth", cx, cy, seats))
for (cx, cy, seats, rot) in rp.DINING_SOBANS:
    hoods.append(("soban", cx, cy, seats))
bad = []
margins = []
for (z, cx, cy, seats) in hoods:
    r = rp.HOOD_R if seats == 6 else rp.HOOD_R_SMALL
    ok, m = hood_ok(cx, cy, r)
    if not ok:
        bad.append((z, cx, cy, m))
    else:
        margins.append((m, z, cx, cy))
margins.sort()
print(f"hoods under rafts: {len(hoods)} checked, {len(bad)} failing" +
      (f"; tightest raft-edge margin {margins[0][0]} ({margins[0][1]} {margins[0][2]},{margins[0][3]})" if margins else ""))
for b in bad:
    print("  HOOD FAIL", b)

# furniture-to-furniture gaps on the main floor (items and raised), below CLEAR_AISLE
items = [o for o in rp.OBST if o[0] == "main" and o[2] in ("item", "raised")]
def gap(a, b):
    dx = max(0, b[3] - a[5], a[3] - b[5]); dy = max(0, b[4] - a[6], a[4] - b[6])
    return math.hypot(dx, dy)
low = []
for i in range(len(items)):
    for j in range(i + 1, len(items)):
        a, b = items[i], items[j]
        if "raised" in (a[2], b[2]):
            # things standing on the platform are inside it by design
            ra, rb = (a, b) if a[2] == "raised" else (b, a)
            if rb[3] >= ra[3] and rb[5] <= ra[5] and rb[4] >= ra[4] and rb[6] <= ra[6]:
                continue
        D = ("south dining table", "core-side table", "north dining table", "banquette table", "east wing table",
             "dining bench", "dining booth", "window ledge", "floor-seating platform", "soban + floor cushions",
             "service station")
        if a[1] not in D and b[1] not in D:
            continue
        side = lambda o: 0 if o[5] <= rp.INT_X + 0.5 else (1 if o[5] <= rp.PORTAL_X1 + 0.5 else 2)
        if side(a) != side(b):
            continue                        # across the portal or wing glass
        if {a[1], b[1]} == {"banquette table", "dining bench"} or {a[1], b[1]} == {"east wing table", "dining bench"}:
            if gap(a, b) >= rp.BANQUETTE_GAP - 1e-6:
                continue
        if {a[1], b[1]} == {"dining booth"} and gap(a, b) == 0:
            continue                        # booths back to back
        g = gap(a, b)
        if g < rp.CLEAR_AISLE - 1e-6:
            low.append((round(g, 2), a[1], tuple(round(c, 2) for c in a[3:]), b[1], tuple(round(c, 2) for c in b[3:])))
low.sort()
print(f"main furniture gaps below {rp.CLEAR_AISLE}: {len(low)}")
for l in low:
    print("  gap", l)

# seats
def tseats(rows):
    n = 0
    for (cx, cy, seats, rot, sides) in rows:
        n += seats  # bench side counts as seats too (banquette)
    return n
cnt = {
    "south": tseats(rp.DINING_SOUTH) + sum(b[2] for b in rp.BOOTHS_SOUTH),
    "core": tseats(rp.DINING_CORE) + sum(b[2] for b in rp.BOOTHS_CORE),
    "north": tseats(rp.DINING_NORTH) + tseats(rp.DINING_NORTH_BANQUETTE) + sum(b[2] for b in rp.BOOTHS_NORTH),
    "wing": tseats(rp.DINING_WING) + sum(b[2] for b in rp.BOOTHS_WING),
    "platform": sum(s[2] for s in rp.DINING_SOBANS),
    "ledge stools": sum(len(s) for s in rp.DINING_LEDGE_STOOLS),
}
mix = {}
for z, rows in zones:
    for r in rows:
        mix.setdefault(z, {}).setdefault(r[2], 0)
        mix[z][r[2]] += 1
print("seats:", cnt, "grill seats:", sum(v for k, v in cnt.items() if k != "ledge stools"))
print("tables:", mix, "booths:", [(b[2]) for b in rp.DINING_BOOTHS], "sobans:", [s[2] for s in rp.DINING_SOBANS],
      "ledges:", [(r[:4], len(s)) for r, s in zip(rp.DINING_LEDGES, rp.DINING_LEDGE_STOOLS)],
      "stations:", len(rp.STATIONS))
