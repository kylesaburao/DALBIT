"""ClubRig drop/burst detector lag (ClubRig.client.luau 330-358, Kit.luau 1413-1433, 1463-1466)."""
import csv, math, sys

FPS = 60
DT = 1 / FPS
QUIET = 0.0001
LO, HI, TAU_SW = 0.090, 0.215, 1.5
B_RATIO, B_SWELL, B_HOLD, B_COOL = 1.05, 0.72, 2.5, 4
FLASH_GAP = 1 / 3


class Rig:
    def __init__(s, fast_tau=0.6, slow_tau=4, ratio=1.2, drop_time=2, cool=6, gate=True):
        s.ft, s.st, s.r, s.dtime, s.cool, s.gate = fast_tau, slow_tau, ratio, drop_time, cool, gate
        s.clock = 0
        s.fast = s.slow = None
        s.settle = s.swell = LO
        s.drop_until = s.peak_until = -math.inf
        s.fan = 0

    def step(s, level, dt=DT):
        s.clock += dt
        e = 1 - math.exp(-dt / (TAU_SW / 2))
        s.settle += (level - s.settle) * e
        s.swell += (s.settle - s.swell) * e
        lift = min(max((s.swell - LO) / (HI - LO), 0), 1)
        s.fast = level if s.fast is None else s.fast
        s.slow = level if s.slow is None else s.slow
        s.fast += (level - s.fast) * (1 - math.exp(-dt / s.ft))
        s.slow += (level - s.slow) * (1 - math.exp(-dt / s.st))
        drop = peak = False
        if s.clock > s.st and s.clock > s.drop_until + s.cool and s.slow > QUIET and s.fast > s.slow * s.r:
            s.drop_until = s.clock + s.dtime
            drop = True
        if s.clock > s.st and s.clock > s.peak_until + B_COOL and s.fast > s.slow * B_RATIO and (lift > B_SWELL or not s.gate):
            s.peak_until = s.clock + B_HOLD
            peak = True
        burst = s.clock < s.drop_until or s.clock < s.peak_until
        s.fan = min(1, s.fan + dt / FLASH_GAP) if burst else max(0, s.fan - dt / 0.75)
        return drop, peak, lift


def first_events(levels, rig, t0):
    """times (s after t0) of the first drop and first peak after t0"""
    d = p = None
    fan_quarter = None
    for i, lv in enumerate(levels):
        t = i * DT
        drop, peak, _ = rig.step(lv)
        if t >= t0:
            if drop and d is None:
                d = t - t0
            if peak and p is None:
                p = t - t0
            open_ = (1 - math.cos(math.pi * rig.fan)) / 2
            if fan_quarter is None and open_ >= 0.25:
                fan_quarter = t - t0
    return d, p, fan_quarter


def kick(t, depth, bpm=120):
    """a 120 BPM kick envelope: 1 + depth on the beat, decaying over 80 ms"""
    ph = t % (60 / bpm)
    return 1 + depth * math.exp(-ph / 0.08)


def ms(x):
    return "never" if x is None else f"{x * 1000:.0f}"


def synthetic():
    print("== step: level L -> kL at t0 = 10 s (slow settled), 60 fps ==")
    print(" L     k   drop(ms) peak(ms) lasers 25% open(ms)  analytic drop")
    for L in (0.10, 0.15):
        for k in (1.3, 1.5, 2.0, 3.0):
            n = int(16 * FPS)
            lv = [L if i * DT < 10 else k * L for i in range(n)]
            d, p, f = first_events(lv, Rig(), 10)
            an = -0.6 * math.log(1 - 0.2 / (k - 1)) if k > 1.2 else None
            print(f" {L:.2f}  {k:.1f}  {ms(d):>7}  {ms(p):>7}  {ms(f):>7}            {ms(an)}")
    print("== same steps with a 120 BPM kick riding on the level (depth 1.2: peak 2.2x the floor) ==")
    for L in (0.10, 0.15):
        for k in (1.3, 1.5, 2.0):
            res = []
            for phase in (0, 0.125, 0.25, 0.375):  # step lands at different points in the beat
                n = int(16 * FPS)
                lv = [(L if i * DT < 10 + phase else k * L) * kick(i * DT, 1.2) for i in range(n)]
                lv = [x / (1 + 1.2 * 0.08 / 0.5) for x in lv]  # keep the mean ~ L
                d, p, f = first_events(lv, Rig(), 10 + phase)
                res.append((d, p))
            print(f" L {L:.2f} k {k:.1f}: drop {[ms(r[0]) for r in res]}, peak {[ms(r[1]) for r in res]}")
    print("== ramp: L -> 2L linearly over R s from t0 = 10, then held ==")
    for R in (1, 2, 4, 8):
        n = int(25 * FPS)
        L = 0.12
        lv = [L if i * DT < 10 else min(2 * L, L + L * (i * DT - 10) / R) for i in range(n)]
        d, p, f = first_events(lv, Rig(), 10)
        print(f" ramp {R} s: drop {ms(d)} ms after ramp start ({ms(d - R) if d else '-'} vs ramp end); peak {ms(p)} ms")


def false_triggers():
    print("== steady 120 BPM kick, no step, 120 s: drops fired (cooldown 6 s caps at 10/min) ==")
    print(" fast_tau ratio  depth0.6 depth1.2 depth2.0 | step lag k=1.5, k=2 (ms)")
    for ft in (0.6, 0.4, 0.3, 0.2, 0.1):
        for r in (1.2, 1.3, 1.5):
            row = []
            for depth in (0.6, 1.2, 2.0):
                rig = Rig(fast_tau=ft, ratio=r)
                n = 0
                for i in range(int(120 * FPS)):
                    drop, _, _ = rig.step(0.15 * kick(i * DT, depth))
                    n += drop
                row.append(n)
            lags = []
            for k in (1.5, 2.0):
                lv = [0.15 if i * DT < 10 else 0.15 * k for i in range(int(16 * FPS))]
                lags.append(first_events(lv, Rig(fast_tau=ft, ratio=r), 10)[0])
            print(f"  {ft:.1f}    {r:.1f}    {row[0]:>4}     {row[1]:>4}     {row[2]:>4}   | {ms(lags[0])}, {ms(lags[1])}")


def log_run(path):
    rows = [{k: float(v) for k, v in r.items()} for r in csv.DictReader(open(path))]
    ts = [r["t"] for r in rows]
    rms = [r["rms"] for r in rows]

    def level_at(t):  # sample-and-hold the ~8 Hz log up to 60 fps
        lo, hi = 0, len(ts) - 1
        while lo < hi:
            m = (lo + hi + 1) // 2
            if ts[m] <= t:
                lo = m
            else:
                hi = m - 1
        return rms[lo]

    def trail(t, w):
        xs = [rms[i] for i in range(len(ts)) if t - w < ts[i] <= t]
        return sum(xs) / len(xs) if xs else 0

    def run(rig):
        drops, peaks = [], []
        t = ts[0]
        while t < ts[-1]:
            d, p, _ = rig.step(level_at(t))
            if d:
                drops.append(t)
            if p:
                peaks.append(t)
            t += DT
        return drops, peaks

    dur = ts[-1] - ts[0]
    drops, peaks = run(Rig())
    print(f"== log replay at 60 fps (sample-and-hold of {len(ts)} samples over {dur:.1f} s) ==")
    print(f" current values: {len(drops)} drops, {len(peaks)} peaks")

    def onset(det):
        pre = trail(det - 1.5, 2.0)  # the plateau 1.5..3.5 s before
        post = sum(rms[i] for i in range(len(ts)) if det < ts[i] <= det + 2) / max(1, sum(1 for x in ts if det < x <= det + 2))
        mid = (pre + post) / 2
        t = det - 2.5
        while t < det:
            if trail(t, 0.3) > mid:
                return t, pre, post
            t += 0.02
        return None, pre, post

    tp = {r["t"]: r["track_pos"] for r in rows}
    for name, evs in (("drop", drops), ("peak", peaks)):
        lags = []
        for det in evs:
            o, pre, post = onset(det)
            pos = tp[max(x for x in ts if x <= det)]
            if o is not None:
                lags.append(det - o)
            print(f"  {name} at track {pos:6.1f}: level {pre:.3f} -> {post:.3f} ({post / pre:.2f}x), onset->detect {ms(None if o is None else det - o)} ms")
        if lags:
            lags.sort()
            print(f"  {name} lag: median {lags[len(lags) // 2] * 1000:.0f} ms, range {lags[0] * 1000:.0f}..{lags[-1] * 1000:.0f} ms")
    print(" == option (a) on the log: drops a minute (the 7 at current values are the reference) ==")
    ref = drops
    for ft in (0.6, 0.3, 0.2, 0.15, 0.1):
        for r in (1.2, 1.3, 1.5):
            d, _ = run(Rig(fast_tau=ft, ratio=r))
            hits = [min((x - y for y in d if -3 < x - y < 3), key=abs, default=None) for x in ref]
            matched = [h for h in hits if h is not None]
            extra = len(d) - len(matched)
            gain = sorted(matched)
            print(f"  fast {ft:.2f} ratio {r:.1f}: {len(d):2d} drops ({len(d) / dur * 60:.1f}/min); ref drops matched {len(matched)}/7, "
                  f"earlier by median {gain[len(gain) // 2] * 1000 if gain else float('nan'):.0f} ms; others {extra}")


if __name__ == "__main__":
    synthetic()
    false_triggers()
    log_run(sys.argv[1])
