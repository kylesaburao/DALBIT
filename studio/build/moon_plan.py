#!/usr/bin/env python3
"""The moon as a moon jar (brief 15 item 33): the tile plans Build/Moon builds.

Usage (from the repo root): python3 studio/build/moon_plan.py SOURCE.jpg [OUT_DIR]
SOURCE.jpg is NASA's LROC colour map (SOURCE_URL, public domain), checked against SOURCE_SHA256; only its luminance
is used, blurred to the maria's soft shadows. Download it into a folder of its own, as untrusted data; the script
only decodes it. Under `python3 -I` numpy and Pillow must be on the interpreter's own path (-I leaves out the user's
site-packages). It prints the checks (PASS or FAIL lines, as skyceiling_plan.py) and the part counts, writes
studio/build/MoonPlan.luau (which Build/Moon reads) and, given OUT_DIR, the previews:
  jar_a_<cells>.png   each plan flat, as built (the tiles over the two base discs in their tones)
  jar_b_view.png      each plan at the pixel size it shows on a 1080-line screen (Roblox's 70 degree vertical field
                      of view): the hall's moon (Kit.Detail.MOON_D) at HALL_VIEW, a lift hall's (LIFT_HALL_R) at
                      LIFT_HALL_VIEWS
  jar_c_compare.png   the first disc (Kit.Finish.Moon's cream with its four faint maria) beside the hall's plan
  jar_glow.png        a night look: the hall's and a lift hall's plan in Neon, each colour times its use's Scale and
                      NEON_GAIN, with a soft bloom haloing the outline on the dark bay; an approximation for judging
                      the glow
  jar_paint.png       the painted master before quantizing
The a to c previews draw the plan's colours as they are (SmoothPlastic).

The jar (Kit.Moon): an 18th-century Joseon white porcelain moon jar (dalhangari) seen face on. Its outline is the
union of two discs, the halves thrown separately and joined at the waist (Upper, Lower): gently lopsided. The glaze
drifts between milk-white and ivory over seeded low-frequency noise (Drift), turns cool where a second noise passes
PoolAt (the lower half most, PoolFall of it above the waist), flushes apricot at the BlushAt patches and warm at the
StainAt ones; the maria are LROC's near side (orthographic, north up, Mare Crisium on the right) blurred by
MariaBlur to soft shadows at most MariaDrop darker; a crackle (wavy Voronoi edges, CrackCells across) and the wavy
join at the waist are each a tone darker; the glow falls by Limb toward the outline. Each plan averages the master
render (MASTER_MIN) over its cells, blurs them (Smooth, in cells) and quantizes them to the Tones palette, a k-means
in CIELAB over the largest plan's cells, shared by every plan; plans under CrackMin cells take the master without
the crackle. Only cells wholly inside one half get tiles: greedy rectangles of one tone, grown along the row then up.
Each half's base disc takes the tone nearest the mean colour of the cells its edge cuts.

Colour sources (Wikimedia Commons, sampled by the body's median and its warmest 2 % of pixels, then set at the
moon's lightness in Kit.Moon):
  - "백자 달항아리 조선-白磁壺 朝鮮-Moon Jar MET DP231901.jpg" (the Met, CC0): a milk-white body, R:G:B about
    1.01 : 1.01 : 0.98 (Milk), and an apricot kiln flush, 1.11 : 1.01 : 0.88 (Blush)
  - "백자 달항아리(309호).jpg" (National Treasure 309, Cultural Heritage Administration, KOGL Type 1): an ivory
    body, 1.03 : 1.02 : 0.95 (Ivory), and its warm stains, 1.08 : 1.04 : 0.88 (Stain)
  - "White Porcelain Moon Jar (National Treasure No. 262) 01.jpg" (KOGL Type 1): ivory, 1.02 : 1.02 : 0.96, crackle
    in the lower half
  - "Moon jar. 18thC.Joseon Dynasty.British Museum.jpg" (CC BY-SA 4.0): a cool pooled grey-white, 0.98 : 1.01 :
    1.01 (Pool), crackle and a lopsided join; the British Museum's record (1999,0302.1) names clear, pale white glaze
    with crackles, and halves that sag in the firing into a unique asymmetrical shape
Values come read-only from Kit, read through studio/gates/kit_source.py (Kit.Moon; Kit.Detail.MOON_D and the Fabric
palette entry for the previews). Needs numpy and Pillow.
"""
import hashlib
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "gates"))
from kit_source import kit_text  # noqa: E402
KIT_TEXT = kit_text()
PLAN_OUT = HERE / "MoonPlan.luau"

SOURCE_URL = "https://svs.gsfc.nasa.gov/vis/a000000/a004700/a004720/lroc_color_2k.jpg"
SOURCE_SHA256 = "f7130a1822681fa7512d7dcfd40db8c10b9ba4f06777910348698260ed7a2170"
MASTER_MIN = 512      # the master render's least side in pixels: a whole multiple of every plan's cells
KMEANS_ITERS = 60     # k-means rounds: it settles well inside this on these grids
PLAN_ROW = 12         # RECTS rows per line in the export
NOISE_OCTAVES = 3     # value-noise octaves, each twice the frequency at half the weight


def kit_moon():
    """Kit.Moon's numbers, lists, colours and patch lists, read from its table literal in Kit.luau."""
    body = re.search(r"^Kit\.Moon = \{\n(.*?)^\}", KIT_TEXT, re.M | re.S).group(1)
    out = {k: float(v) for k, v in re.findall(r"^\t(\w+) = (-?[0-9.]+),", body, re.M)}
    out.update({k: [float(x) for x in v.split(",")] for k, v in re.findall(r"^\t(\w+) = \{ ([-0-9., ]+) \},", body,
                                                                             re.M)})
    out.update({k: np.array([int(r), int(g), int(b)], np.float64) / 255
                for k, r, g, b in re.findall(r"^\t(\w+) = rgb\((\d+), (\d+), (\d+)\),", body, re.M)})
    for name, rows in re.findall(r"^\t(\w+) = \{\n(.*?)^\t\},", body, re.M | re.S):
        out[name] = [[float(x) for x in row.split(",")] for row in re.findall(r"\{ ([-0-9., ]+) \}", rows)]
    return out


def kit_use(name):
    m = re.search(r"^Kit\.Moon\." + name + r" = \{ Cells = (\d+), Scale = ([0-9.]+) \}", KIT_TEXT, re.M)
    return int(m.group(1)), float(m.group(2))


MOON = kit_moon()
CELLS = [int(c) for c in MOON["Cells"]]
TONES = int(MOON["Tones"])
HALVES = (("Upper", MOON["Upper"]), ("Lower", MOON["Lower"]))
MOON_D = float(re.search(r"^Kit\.Detail\.MOON_D = ([0-9.]+)", KIT_TEXT, re.M).group(1))
FABRIC = tuple(int(v) for v in re.search(r"^\tFabric = \{ M\.\w+, rgb\((\d+), (\d+), (\d+)\)", KIT_TEXT,
                                         re.M).groups())
HALL = kit_use("Hall")
LIFT = kit_use("LiftHall")

# previews only: the lift halls' radius on hall-zone (Kit.LiftHall.moon there, b3), the viewing distances, the dark
# bay behind the moon, and the night look's rough Neon gain (the Sky Garden ceiling's Play look: Neon at half the
# colour reads about as the full colour) and bloom
LIFT_HALL_R = 2.125
HALL_VIEW = 25
LIFT_HALL_VIEWS = (6, 10, 15)
SCREEN_H, FOV = 1080, 70
BAY = (22, 20, 18)
NEON_GAIN = 2.0
BLOOM_SIGMA, BLOOM = 0.06, 0.45   # the bloom's blur (a share of the disc across) and its weight
# previews only: the first disc's four maria ({across, up, radius} in the moon's radius) and their RGB step from the
# cream
OLD_MARIA = ((-0.3, 0.25, 0.22), (0.22, 0.32, 0.15), (0.08, -0.2, 0.28), (-0.28, -0.38, 0.12))
OLD_MARE_TONE = -12


# ======================================================================================
# the maria source
def load_source(path):
    data = Path(path).read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    assert digest == SOURCE_SHA256, f"moon_plan: {path} is not {SOURCE_URL} (sha256 {digest})"
    img = Image.open(path)
    img.load()
    return np.asarray(img.convert("RGB"), np.float64) / 255


def luminance(rgb):
    return 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]


def project(src, u, v):
    """The source's luminance on the orthographic near side at unit-disc points (u right, v up), bilinear."""
    h, w, _ = src.shape
    mu = np.sqrt(np.clip(1 - u * u - v * v, 0, 1))
    lat = np.arcsin(np.clip(v, -1, 1))
    lon = np.arctan2(u, mu)
    # the map is equirectangular, longitude -180 at its left edge and 0 at its middle, north at the top
    x = (lon / (2 * np.pi) + 0.5) * w - 0.5
    y = (0.5 - lat / np.pi) * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    xa, xb = x0 % w, (x0 + 1) % w
    ya, yb = np.clip(y0, 0, h - 1), np.clip(y0 + 1, 0, h - 1)
    lum = luminance(src)
    return (lum[ya, xa] * (1 - fx) + lum[ya, xb] * fx) * (1 - fy) + (lum[yb, xa] * (1 - fx) + lum[yb, xb] * fx) * fy


# ======================================================================================
# noise and fields
def blur(grid, weight, sigma):
    """Gaussian blur of grid [n, n, ...] over the cells with weight > 0, normalised by the weight."""
    rad = max(1, int(math.ceil(3 * sigma)))
    k = np.exp(-0.5 * (np.arange(-rad, rad + 1) / sigma) ** 2)
    k /= k.sum()

    def conv(a):
        pad = np.pad(a, [(rad, rad), (rad, rad)] + [(0, 0)] * (a.ndim - 2))
        a = sum(k[i] * pad[i:i + a.shape[0]] for i in range(len(k)))
        return sum(k[i] * a[:, i:i + grid.shape[1]] for i in range(len(k)))

    wt = weight.reshape(weight.shape + (1,) * (grid.ndim - 2))
    num = conv(grid * wt)
    den = conv(weight)
    return num / np.maximum(den, 1e-9).reshape(den.shape + (1,) * (grid.ndim - 2))


def value_noise(u, v, freq, rng):
    """Smooth value noise in 0-1 over the unit square round the disc: NOISE_OCTAVES of a seeded random lattice,
    smoothstep-interpolated, the first at freq cycles across the diameter."""
    total, weight, amp, f = 0, 0, 1.0, freq
    for _ in range(NOISE_OCTAVES):
        n = int(math.ceil(f)) + 2
        lattice = rng.random((n + 1, n + 1))
        x, y = (np.clip(u, -1, 1) + 1) / 2 * f, (np.clip(v, -1, 1) + 1) / 2 * f
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        sx, sy = x - x0, y - y0
        sx, sy = sx * sx * (3 - 2 * sx), sy * sy * (3 - 2 * sy)
        a = lattice[y0, x0] * (1 - sx) + lattice[y0, x0 + 1] * sx
        b = lattice[y0 + 1, x0] * (1 - sx) + lattice[y0 + 1, x0 + 1] * sx
        total = total + amp * (a * (1 - sy) + b * sy)
        weight += amp
        amp, f = amp / 2, f * 2
    return total / weight


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def halves_mu(u, v):
    """Inside the outline (either half's disc), and mu: the cosine of the view angle on the nearer half's sphere."""
    inside = np.zeros(u.shape, bool)
    best = np.full(u.shape, np.inf)
    for _, (cu, cv, r) in HALVES:
        d2 = ((u - cu) ** 2 + (v - cv) ** 2) / (r * r)
        inside |= d2 <= 1
        best = np.minimum(best, d2)
    return inside, np.sqrt(np.clip(1 - best, 0, 1))


def crackle(u, v, rng):
    """The craze: 1 on the cracks (wavy Voronoi edges, CrackCells across the diameter, CrackW half width), fading
    to 0 off them."""
    n = int(MOON["CrackCells"])
    side = 2 / n
    # jittered seeds, one a grid cell, with a ring of cells round the square so the edges near the rim are whole
    jitter = rng.random((n + 2, n + 2, 2))
    warp = MOON["CrackWarp"]
    wu = u + warp * (value_noise(u, v, 2 * n, rng) - 0.5) * 2
    wv = v + warp * (value_noise(u, v, 2 * n, rng) - 0.5) * 2
    gx = np.floor((wu + 1) / side).astype(int)
    gy = np.floor((wv + 1) / side).astype(int)
    f1, f2 = np.full(u.shape, np.inf), np.full(u.shape, np.inf)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            cx, cy = np.clip(gx + dx, -1, n), np.clip(gy + dy, -1, n)
            j = jitter[cy + 1, cx + 1]
            px, py = -1 + (cx + j[..., 0]) * side, -1 + (cy + j[..., 1]) * side
            d = np.hypot(wu - px, wv - py)
            f2 = np.where(d < f1, f1, np.minimum(f2, d))
            f1 = np.minimum(f1, d)
    edge = (f2 - f1) / 2
    w = MOON["CrackW"]
    # full strength to half the width, fading to nothing at the width
    return 1 - smoothstep(w / 2, w, edge)


def paint(src, n):
    """The jar on an n x n master over [-1, 1] (row 0 at the top): (colour without the crackle, the crackle's
    luminance factor, the outline mask)."""
    rng = np.random.default_rng(int(MOON["Seed"]))
    c = (np.arange(n) + 0.5) / n * 2 - 1
    u, v = np.meshgrid(c, -c)
    inside, mu = halves_mu(u, v)
    # the glaze: milk to ivory, then the pools, the blush and the stain
    spread = MOON["DriftSpread"]
    drift = smoothstep(0.5 - spread, 0.5 + spread, value_noise(u, v, MOON["Drift"], rng))
    col = MOON["Milk"] * (1 - drift[..., None]) + MOON["Ivory"] * drift[..., None]
    soft = MOON["PoolSoft"]
    pool = smoothstep(MOON["PoolAt"] - soft, MOON["PoolAt"] + soft, value_noise(u, v, MOON["Drift"], rng))
    # the pools: PoolFall of their strength at the waist and above, the whole at the foot
    pool *= MOON["PoolFall"] + (1 - MOON["PoolFall"]) * smoothstep(MOON["JoinV"], -1, v)
    col = col * (1 - pool[..., None]) + MOON["Pool"] * pool[..., None]
    for tint, patches in (("Blush", MOON["BlushAt"]), ("Stain", MOON["StainAt"])):
        # a patch: a Gaussian round its centre, its edge broken by noise (PatchDetail cycles across)
        shape = value_noise(u, v, MOON["PatchDetail"], rng)
        for pu, pv, r, s in patches:
            w = s * np.exp(-((u - pu) ** 2 + (v - pv) ** 2) / (2 * r * r)) * shape
            col = col * (1 - w[..., None]) + MOON[tint] * w[..., None]
    # the maria, the join and the glow's fall to the outline, as a luminance factor
    lum = project(src, np.clip(u, -1, 1), np.clip(v, -1, 1))
    disc = u * u + v * v <= 1
    soft = blur(np.where(disc, lum, 0), disc.astype(np.float64), MOON["MariaBlur"] * n / 2)
    lo, hi = np.percentile(soft[disc], [MOON["MariaLo"], MOON["MariaHi"]])
    maria = np.clip((hi - soft) / (hi - lo), 0, 1)
    phase = rng.random() * 2 * np.pi
    join = np.exp(-((v - MOON["JoinV"] - MOON["JoinWave"] * np.sin(np.pi * u + phase)) / MOON["JoinW"]) ** 2)
    fac = (1 - MOON["MariaDrop"] * maria) * (1 - MOON["JoinDrop"] * join) * (1 - MOON["Limb"] * (1 - mu))
    crack = 1 - MOON["CrackDrop"] * crackle(u, v, rng)
    return np.clip(col * fac[..., None], 0, 1), crack, inside


# ======================================================================================
# CIELAB (D65) for the k-means
def to_lab(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = (lin[..., None, :] * m).sum(-1) / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > (6 / 29) ** 3, np.cbrt(xyz), xyz / (3 * (6 / 29) ** 2) + 4 / 29)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def kmeans(lab, k):
    """Deterministic k-means: seeded at the lightness quantiles. Returns the centres."""
    order = np.argsort(lab[:, 0], kind="stable")
    centres = lab[order[((np.arange(k) + 0.5) / k * len(lab)).astype(int)]].copy()
    for _ in range(KMEANS_ITERS):
        label = np.argmin(((lab[:, None, :] - centres[None]) ** 2).sum(-1), 1)
        new = np.array([lab[label == c].mean(0) if np.any(label == c) else centres[c] for c in range(k)])
        if np.allclose(new, centres):
            break
        centres = new
    return centres


# ======================================================================================
# the plans
def lcm(values):
    out = 1
    for v in values:
        out = out * v // math.gcd(out, v)
    return out


def cell_grid(col, inside, n):
    """A plan's cells (row 0 at the top) from the master: the mean colour over each cell's jar pixels, blurred by
    Smooth; the jar share of each cell; the tiled cells (wholly inside one half: all four corners in its disc); and
    each cell's half (0 upper, 1 lower: the nearer centre's)."""
    s = col.shape[0] // n
    w = inside.astype(np.float64)
    share = w.reshape(n, s, n, s).mean((1, 3))
    num = (col * w[..., None]).reshape(n, s, n, s, 3).sum((1, 3))
    den = np.maximum(w.reshape(n, s, n, s).sum((1, 3)), 1e-9)
    cells = blur(num / den[..., None], share, MOON["Smooth"])
    e = np.arange(n + 1) / n * 2 - 1
    cu, cv = np.meshgrid(e, -e)
    tiled = np.zeros((n, n), bool)
    for _, (hu, hv, r) in HALVES:
        corner = (cu - hu) ** 2 + (cv - hv) ** 2 <= r * r * (1 - 1e-12)
        tiled |= corner[:-1, :-1] & corner[:-1, 1:] & corner[1:, :-1] & corner[1:, 1:]
    mid = (e[:-1] + e[1:]) / 2
    mu, mv = np.meshgrid(mid, -mid)
    (_, up), (_, low) = HALVES
    half = (np.hypot(mu - low[0], mv - low[1]) < np.hypot(mu - up[0], mv - up[1])).astype(int)
    return cells, share, tiled, half


def merge_rects(codes, tiled):
    """Greedy rectangles of one tone over the tiled cells, grown along the row then down; codes and tiled are
    [row, col], row 0 at the top. Returns (c0, r0, c1, r1, tone) inclusive."""
    n = codes.shape[0]
    used = ~tiled.copy()
    out = []
    for r in range(n):
        for c in range(n):
            if used[r, c]:
                continue
            k = codes[r, c]
            c1 = c
            while c1 + 1 < n and not used[r, c1 + 1] and codes[r, c1 + 1] == k:
                c1 += 1
            r1 = r
            while r1 + 1 < n and not used[r1 + 1, c:c1 + 1].any() and np.all(codes[r1 + 1, c:c1 + 1] == k):
                r1 += 1
            used[r:r1 + 1, c:c1 + 1] = True
            out.append((c, r, c1, r1, int(k)))
    return out


def build_plans(src):
    master = lcm(CELLS) * math.ceil(MASTER_MIN / lcm(CELLS))
    col, crack, inside = paint(src, master)
    cracked = col * crack[..., None]
    grids = {n: cell_grid(cracked if n >= MOON["CrackMin"] else col, inside, n) for n in CELLS}
    cells, share, tiled, half = grids[max(CELLS)]
    lab = to_lab(cells[tiled])
    centres = kmeans(lab, TONES)
    label = np.argmin(((lab[:, None, :] - centres[None]) ** 2).sum(-1), 1)
    srgb = np.array([cells[tiled][label == k].mean(0) for k in range(TONES)])
    srgb = srgb[np.argsort(to_lab(srgb)[:, 0], kind="stable")]
    tones = np.round(srgb * 255).astype(int)
    lab_tones = to_lab(tones / 255)
    plans = {}
    for n in CELLS:
        cells, share, tiled, half = grids[n]
        codes = np.argmin(((to_lab(cells)[..., None, :] - lab_tones) ** 2).sum(-1), -1)
        bases = []
        for h in range(len(HALVES)):
            cut = (share > 0) & ~tiled & (half == h)
            rim = to_lab((cells[cut] * share[cut][:, None]).sum(0) / share[cut].sum())
            bases.append(int(np.argmin(((lab_tones - rim) ** 2).sum(-1))))
        plans[n] = dict(codes=codes, tiled=tiled, rects=merge_rects(codes, tiled), bases=bases,
                        crackle=n >= MOON["CrackMin"])
    return dict(tones=tones, plans=plans, col=cracked, inside=inside, master=master)


# ======================================================================================
# checks and the export
def report(ok, label):
    print(f"  {'PASS' if ok else 'FAIL'}  {label}")
    return ok


def check(res):
    ok = True
    tones = res["tones"]
    ok &= report(len(tones) == TONES and len({tuple(t) for t in tones}) == TONES,
                 f"{TONES} distinct tones, darkest to lightest")
    for name, (hu, hv, r) in HALVES:
        ok &= report(math.hypot(hu, hv) + r <= 1, f"the {name} half inside the unit circle (reach "
                                                  f"{math.hypot(hu, hv) + r:.3f})")
    for n in CELLS:
        p = res["plans"][n]
        cover = np.zeros((n, n), int)
        bad = 0
        for c0, r0, c1, r1, k in p["rects"]:
            cover[r0:r1 + 1, c0:c1 + 1] += 1
            bad += int(np.any(p["codes"][r0:r1 + 1, c0:c1 + 1] != k))
        ok &= report(bool(np.all(cover[p["tiled"]] == 1)) and bool(np.all(cover[~p["tiled"]] == 0)) and bad == 0,
                     f"{n} cells: {len(p['rects'])} tiles cover the {int(p['tiled'].sum())} cells wholly inside a "
                     f"half once each, in one tone each; base tones {[b + 1 for b in p['bases']]}; crackle "
                     f"{'painted' if p['crackle'] else 'left out'}")
    return ok


def write_plan(res):
    lines = [
        "--!strict",
        "-- Generated by studio/build/moon_plan.py (brief 15 item 33: the moon as a moon jar, its maria from NASA's",
        "-- LROC colour map: SOURCE, public domain; SHA256 its checksum). Never hand-edit: change Kit.Moon or the",
        "-- script and re-run it. HALVES: the outline's two discs, {u, v, radius} in the unit disc (Kit.Moon.Upper",
        "-- and Lower, which Build/Moon checks against them). TONES rows: r, g, b, darkest to lightest; every plan's.",
        "-- PLANS[cells]: BASES, each half's base disc tone (an index into TONES); RECTS rows, PLAN_ROW to a line:",
        "-- i0, j0, i1, j1, tone: one tile over the cells i0 to i1 - 1 (columns from the viewer's left) and j0 to",
        "-- j1 - 1 (rows from the bottom), cell k spanning -1 + 2k / cells to -1 + 2(k + 1) / cells; their union is",
        "-- every cell wholly inside one half, once.",
        "return {",
        f'\tSOURCE = "{SOURCE_URL}",',
        f'\tSHA256 = "{SOURCE_SHA256}",',
        "\tHALVES = {" + ", ".join("{%s}" % ", ".join(f"{x:g}" for x in h) for _, h in HALVES) + "},",
        "\tTONES = {",
    ]
    lines += ["\t\t{%d, %d, %d}," % tuple(t) for t in res["tones"]]
    lines += ["\t},", "\tPLANS = {"]
    for n in CELLS:
        p = res["plans"][n]
        lines += [f"\t\t[{n}] = {{", "\t\t\tBASES = {" + ", ".join(str(b + 1) for b in p["bases"]) + "},",
                  "\t\t\tRECTS = {"]
        rows = ["{%d,%d,%d,%d,%d}," % (c0, n - 1 - r1, c1 + 1, n - r0, k + 1) for c0, r0, c1, r1, k in p["rects"]]
        lines += ["\t\t\t\t" + "".join(rows[k:k + PLAN_ROW]) for k in range(0, len(rows), PLAN_ROW)]
        lines += ["\t\t\t},", "\t\t},"]
    lines += ["\t},", "}", ""]
    PLAN_OUT.write_text("\n".join(lines))


# ======================================================================================
# previews
def render_plan(res, n, px, sub=4, bg=(0, 0, 0)):
    """The plan as built, px across (antialiased): the lower base disc, the upper over it, the tiles over both."""
    p = res["plans"][n]
    tones = res["tones"].astype(np.float64)
    m = px * sub
    c = (np.arange(m) + 0.5) / m * 2 - 1
    u, v = np.meshgrid(c, -c)
    img = np.zeros((m, m, 3)) + np.array(bg, np.float64)
    for h in (1, 0):
        hu, hv, r = HALVES[h][1]
        img[(u - hu) ** 2 + (v - hv) ** 2 <= r * r] = tones[p["bases"][h]]
    col = np.floor((u + 1) / 2 * n).astype(int).clip(0, n - 1)
    row = np.floor((1 - v) / 2 * n).astype(int).clip(0, n - 1)
    tile = p["tiled"][row, col]
    img[tile] = tones[p["codes"][row, col][tile]]
    return np.round(img.reshape(px, sub, px, sub, 3).mean((1, 3))).astype(np.uint8)


def render_old(px, sub=4):
    m = px * sub
    c = (np.arange(m) + 0.5) / m * 2 - 1
    u, v = np.meshgrid(c, -c)
    img = np.zeros((m, m, 3))
    img[u * u + v * v <= 1] = FABRIC
    mare = np.clip(np.array(FABRIC) + OLD_MARE_TONE, 0, 255)
    for x, y, r in OLD_MARIA:
        img[(u - x) ** 2 + (v - y) ** 2 <= r * r] = mare
    return np.round(img.reshape(px, sub, px, sub, 3).mean((1, 3))).astype(np.uint8)


def glow(res, n, px, scale):
    """The night look: the plan in Neon at scale (times NEON_GAIN), with a soft bloom, on the dark bay."""
    pad = px // 4
    flat = render_plan(res, n, px).astype(np.float64)
    c = (np.arange(px) + 0.5) / px * 2 - 1
    u, v = np.meshgrid(c, -c)
    inside, _ = halves_mu(u, v)
    lit = np.zeros((px + 2 * pad, px + 2 * pad, 3))
    lit[pad:pad + px, pad:pad + px][inside] = flat[inside] * scale * NEON_GAIN
    im = Image.fromarray(np.clip(lit, 0, 255).astype(np.uint8))
    bloom = np.asarray(im.filter(ImageFilter.GaussianBlur(BLOOM_SIGMA * px)), np.float64)
    # the bloom as a halo on the bay round the outline; the face shows its own colours
    halo = np.ones(lit.shape[:2], bool)
    halo[pad:pad + px, pad:pad + px] = ~inside
    out = lit + halo[..., None] * (np.array(BAY, np.float64) + BLOOM * bloom)
    return np.clip(out, 0, 255).astype(np.uint8)


def view_px(diameter, dist):
    return int(round(SCREEN_H * diameter / (2 * dist * math.tan(math.radians(FOV / 2)))))


def sheet(images, gap=16, labels=None):
    h = max(i.shape[0] for i in images) + (24 if labels else 0)
    w = sum(i.shape[1] for i in images) + gap * (len(images) + 1)
    out = Image.new("RGB", (w, h + 2 * gap), (24, 24, 28))
    d = ImageDraw.Draw(out)
    x = gap
    for k, i in enumerate(images):
        out.paste(Image.fromarray(i), (x, gap + (24 if labels else 0)))
        if labels:
            d.text((x, gap), labels[k], fill=(230, 230, 230))
        x += i.shape[1] + gap
    return out


def stack(rows):
    out = Image.new("RGB", (max(r.width for r in rows), sum(r.height for r in rows)), (24, 24, 28))
    y = 0
    for r in rows:
        out.paste(r, (0, y))
        y += r.height
    return out


def previews(res, out_dir):
    d = Path(out_dir)
    d.mkdir(parents=True, exist_ok=True)
    for n in CELLS:
        Image.fromarray(render_plan(res, n, n * 10)).save(d / f"jar_a_{n}.png")
    hall, small = view_px(MOON_D, HALL_VIEW), [(s, view_px(2 * LIFT_HALL_R, s)) for s in LIFT_HALL_VIEWS]
    rows = []
    for n in CELLS:
        imgs = [render_plan(res, n, hall)] + [render_plan(res, n, px) for _, px in small]
        labels = [f"{n} cells, {len(res['plans'][n]['rects']) + len(HALVES)} parts: hall {MOON_D:g} across at "
                  f"{HALL_VIEW} studs ({hall} px)"] + [f"lift hall r {LIFT_HALL_R} at {s} studs ({px} px)"
                                                       for s, px in small]
        rows.append(sheet(imgs, labels=labels))
    stack(rows).save(d / "jar_b_view.png")
    px = HALL[0] * 8
    sheet([render_old(px), render_plan(res, HALL[0], px)],
          labels=["the first disc (Kit.Finish.Moon, four maria)", f"the moon jar ({HALL[0]} cells)"]
          ).save(d / "jar_c_compare.png")
    small10 = dict(small)[LIFT_HALL_VIEWS[1]]
    sheet([glow(res, HALL[0], hall, HALL[1]), glow(res, LIFT[0], small10, LIFT[1])],
          labels=[f"hall at {HALL_VIEW} studs: {HALL[0]} cells, Neon x {HALL[1]} (approximate)",
                  f"lift hall at {LIFT_HALL_VIEWS[1]} studs: {LIFT[0]} cells, Neon x {LIFT[1]}"]
          ).save(d / "jar_glow.png")
    m = res["master"]
    img = np.zeros((m, m, 3))
    img[res["inside"]] = res["col"][res["inside"]]
    Image.fromarray(np.round(img * 255).astype(np.uint8)).save(d / "jar_paint.png")
    print(f"  wrote jar_a_<cells>.png, jar_b_view.png, jar_c_compare.png, jar_glow.png and jar_paint.png in {d}")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return False
    res = build_plans(load_source(sys.argv[1]))
    print(f"moon jar: {TONES} tones; plans of {CELLS} cells across")
    print("  tones: " + "; ".join(f"{k + 1} ({r}, {g}, {b})" for k, (r, g, b) in enumerate(res["tones"])))
    ok = check(res)
    for n in CELLS:
        rects = res["plans"][n]["rects"]
        print(f"  {n} cells: {len(rects)} tiles + {len(HALVES)} base discs = {len(rects) + len(HALVES)} parts a "
              f"moon; tile {MOON_D / n:.4g} studs on the hall's {MOON_D:g}, {2 * LIFT_HALL_R / n:.4g} on a lift "
              f"hall's")
    write_plan(res)
    print(f"  wrote {PLAN_OUT.name}")
    if len(sys.argv) > 2:
        previews(res, sys.argv[2])
    print("\nchecks", "PASS" if ok else "FAIL")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
