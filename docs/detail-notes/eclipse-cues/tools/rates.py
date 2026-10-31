"""Replay ClubRig's drop and peak detector on b4's per-track rms logs; compare with the cue maps' rates.
Run from the repo root: python3 docs/detail-notes/eclipse-cues/tools/rates.py
The tracks are ECLIPSE's, from Kit: its Kit.Sound.Playlists list (the club set) and its Kit.Sound.Party list (the party
set), each with a total. "bursts/min" is the rig's burst signal (drops, plus peaks): the detector's alone (old) and with
the maps (new); DECISIONS 14j set the club set's rule at about 5 a minute."""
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
def eclipse(table):
    """the keys of Kit.Sound.<table>.Eclipse"""
    body = re.search(rf"\nKit\.Sound\.{table} = \{{(.*?)\n\}}", kit, re.S).group(1)
    return re.findall(r'"(\w+)"', re.search(r"\bEclipse = \{([^}]*)\}", body).group(1))
SETS = [("club set", eclipse("Playlists")), ("party set", eclipse("Party"))]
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

def row(name, m, drops, nd, peaks, new_peaks, src=""):
    print(f"{name:<27} {m:5.2f}  {drops/m:9.2f} {nd/m:9.2f}  {peaks/m:9.2f} {new_peaks/m:9.2f}  "
          f"{(drops + peaks)/m:9.2f} {(nd + new_peaks)/m:9.2f}  {src}")

print(f"{'':<27} {'':5}  {'drops/min':^19}  {'peaks/min':^19}  {'bursts/min':^19}")
print(f"{'track':<27} {'min':>5}  {'old':>9} {'new':>9}  {'old':>9} {'new':>9}  {'old':>9} {'new':>9}  "
      "(new peaks; counts: old drops, new drops, old peaks, new peaks)")
for name, keys in SETS:
    tot = [0] * 5
    for key in keys:
        path = f"{repo}/docs/detail-notes/eclipse-cues/{key}.csv"
        end, drops, peaks = replay(path)
        entries = [e.split() for e in maps.get(key, "").split(",") if e.strip()]
        nd = sum(1 for _, kind, *_ in entries if kind == "drop")
        bursts = [float(t) for t, kind, *_ in entries if kind == "burst"]
        _, _, new_peaks = replay(path, bursts)
        m = end / 60
        row(key, m, drops, nd, peaks, new_peaks,
            f"({len(bursts)} cued + {new_peaks - len(bursts)} detected: {drops} {nd} {peaks} {new_peaks})")
        for j, v in enumerate((m, drops, nd, peaks, new_peaks)):
            tot[j] += v
    row(f"{name} ({len(keys)})", *tot)
