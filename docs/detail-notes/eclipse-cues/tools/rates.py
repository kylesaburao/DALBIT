"""Replay ClubRig's drop and peak detector on b4's per-track rms logs; compare with the cue maps' rates.
Run from the repo root: python3 docs/detail-notes/eclipse-cues/tools/rates.py"""
import csv, math, re, sys

repo = sys.argv[1] if len(sys.argv) > 1 else "."
kit = open(f"{repo}/studio/build/Kit.luau").read()
def k(name):
    return float(re.search(rf"\n\s*{name}\s*=\s*([\d.]+)", kit).group(1))
FAST, SLOW, RATIO, DTIME, COOL = k("DROP_FAST"), k("DROP_SLOW"), k("DROP_RATIO"), k("DROP_TIME"), k("DROP_COOLDOWN")
QUIET = k("CLUB_QUIET")
BR, BS, BH, BC = k("CLUB_BURST_RATIO"), k("CLUB_BURST_SWELL"), k("CLUB_BURST_HOLD"), k("CLUB_BURST_COOL")
LO, HI, TAU = k("HALO_LEVEL_LO"), k("HALO_LEVEL_HI"), k("HALO_SWELL_TAU")
block = re.search(r"\nKit\.ClubLife\.Cues = \{\n(.*?)\n\}", kit, re.S).group(1)
maps = dict(re.findall(r'(\w+) = "([^"]*)"', block))
DT = 1 / 60
# Kit.ClubLife.Client.CuePeakWindow: no detector peak this near a burst cue's time
WINDOW = BH + BC

def replay(path, bursts=()):
    """the track's length and its detector drops and peaks; with burst cue times, the peaks the rig shows: each cue's
    (it starts a peak's burst, so the detector's cooldown follows it) and the detector's outside WINDOW of any cue"""
    rows = [(float(r["t"]), float(r["rms"])) for r in csv.DictReader(open(path))]
    end = rows[-1][0]
    fast = slow = None
    settle = swell = LO
    clock, drop_until, peak_until = 0.0, -math.inf, -math.inf
    drops = peaks = 0
    pending = sorted(bursts)
    i, level, t = 0, 0.0, 0.0
    while t <= end:
        while i < len(rows) and rows[i][0] <= t:
            level = rows[i][1]
            i += 1
        clock += DT
        e = 1 - math.exp(-DT / (TAU / 2))
        settle += (level - settle) * e
        swell += (settle - swell) * e
        lift = min(max((swell - LO) / (HI - LO), 0), 1)
        fast = level if fast is None else fast
        slow = level if slow is None else slow
        fast += (level - fast) * (1 - math.exp(-DT / FAST))
        slow += (level - slow) * (1 - math.exp(-DT / SLOW))
        if clock > SLOW and clock > drop_until + COOL and slow > QUIET and fast > slow * RATIO:
            drop_until = clock + DTIME
            drops += 1
        while pending and pending[0] <= t:
            pending.pop(0)
            peak_until = clock + BH
            peaks += 1
        held = any(abs(t - b) < WINDOW for b in bursts)
        if not held and clock > SLOW and clock > peak_until + BC and fast > slow * BR and lift > BS:
            peak_until = clock + BH
            peaks += 1
        t += DT
    return end, drops, peaks

print("track                 min   old drops/min  new drops/min  old peaks/min  new peaks/min  (new peaks; counts: old drops, new drops, old peaks, new peaks)")
tot = [0] * 5
for key in ["MusicEclipse", "EclipseDarkTechno", "EclipseDarkHouse", "EclipseTechnoPulse", "EclipseMinimalTechno"]:
    path = f"{repo}/docs/detail-notes/eclipse-cues/{key}.csv"
    end, drops, peaks = replay(path)
    entries = [e.split() for e in maps[key].split(",") if e.strip()]
    nd = sum(1 for _, kind in entries if kind == "drop")
    bursts = [float(t) for t, kind in entries if kind == "burst"]
    _, _, new_peaks = replay(path, bursts)
    src = f"{len(bursts)} cued + {new_peaks - len(bursts)} detected"
    m = end / 60
    print(f"{key:<21} {m:4.2f}  {drops/m:13.2f}  {nd/m:13.2f}  {peaks/m:13.2f}  {new_peaks/m:13.2f}  ({src}: {drops} {nd} {peaks} {new_peaks})")
    for j, v in enumerate((m, drops, nd, peaks, new_peaks)):
        tot[j] += v
m = tot[0]
print(f"{'all five':<21} {m:4.2f}  {tot[1]/m:13.2f}  {tot[2]/m:13.2f}  {tot[3]/m:13.2f}  {tot[4]/m:13.2f}")
