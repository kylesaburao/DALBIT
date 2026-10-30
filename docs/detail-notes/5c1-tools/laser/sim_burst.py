import csv, sys, math
# Kit values (scratch Kit.luau)
LO, HI = 0.090, 0.215
DROP_SLOW, DROP_RATIO, DROP_TIME, DROP_COOL, QUIET = 4, 1.2, 2, 6, 0.0001
RATIO, SWELL, HOLD, COOL = 1.05, 0.72, 2.5, 4
rows = list(csv.DictReader(open(sys.argv[1])))
drop_until = peak_until = -math.inf
prev, edges, drops, peaks, on_samples, on_time = False, 0, 0, 0, 0, 0.0
ts = [float(r["t"]) for r in rows]
for i, r in enumerate(rows):
    clock, swell, fast, slow = ts[i], float(r["swell"]), float(r["fast"]), float(r["slow"])
    lift = min(max((swell - LO) / (HI - LO), 0), 1)
    settled = clock > DROP_SLOW and clock > drop_until + DROP_COOL
    if settled and slow > QUIET and fast > slow * DROP_RATIO:
        drop_until = clock + DROP_TIME; drops += 1
    ready = clock > DROP_SLOW and clock > peak_until + COOL
    if ready and fast > slow * RATIO and lift > SWELL:
        peak_until = clock + HOLD; peaks += 1
    burst = clock < drop_until or clock < peak_until
    if burst and not prev:
        edges += 1
    prev = burst
    on_samples += burst
    if i + 1 < len(rows):
        on_time += burst * (ts[i + 1] - clock)
dur = ts[-1] - ts[0]
print(f"rows {len(rows)}, {dur:.1f} s; drops {drops}, peaks {peaks}, bursts (rising edges) {edges}")
print(f"bursts/min {edges / dur * 60:.2f}; on-fraction by time {on_time / dur:.3f}, by sample {on_samples / len(rows):.3f}")
