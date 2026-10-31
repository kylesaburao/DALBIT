#!/usr/bin/env python3
"""The detailed moon (brief 15 item 32): the tile plans of the near side, which Build/Moon builds.

Usage (from the repo root): python3 studio/build/moon_plan.py SOURCE.jpg [OUT_DIR]
SOURCE.jpg is NASA's LROC colour map (SOURCE_URL, public domain), checked against SOURCE_SHA256: download it into a
folder of its own, as untrusted data. The script only decodes it. Under `python3 -I` numpy and Pillow must be on the
interpreter's own path (-I leaves out the user's site-packages). It prints the checks (PASS or FAIL lines, as
skyceiling_plan.py) and the part counts, writes studio/build/MoonPlan.luau (which Build/Moon reads) and, given
OUT_DIR, the previews:
  moon_a_<cells>.png      each plan flat, as built (the tiles on the base disc in its limb tone)
  moon_b_view.png         each plan at the pixel size it shows on a 1080-line screen (Roblox's 70 degree vertical
                          field of view): the hall's moon (Kit.Detail.MOON_D) at HALL_VIEW, a lift hall's
                          (LIFT_HALL_R) at LIFT_HALL_VIEWS
  moon_c_compare.png      the old disc (Kit.Finish.Moon's cream with its four faint maria) beside the hall's plan
  moon_d_orientation.png  the projected, coloured source before quantizing, with the named features marked
The previews draw the plan's colours as they are (SmoothPlastic); in the build Neon takes each times its use's Scale.

The disc: an orthographic projection of the near side as seen from Earth, centred on latitude 0, longitude 0, north
up, east (Mare Crisium) on the right. Unit radius; a plan of n cells across splits the square round it into n x n
cells, column i from the viewer's left, row j from the bottom. Colour (Kit.Moon): each source pixel's luminance,
between the disc's Lo and Hi percentiles and pushed off its neighbourhood's by Sharpen (local contrast, so the
crater rims and rays hold), picks a colour on the Gradient (cool blue-grey maria to warm grey-white highlands); the
source's own colour (each channel over the luminance, against the disc's mean) is amplified HueGain over it; then
the limb darkening, times 1 - Limb * (1 - mu). Each plan averages a master render (MASTER_MIN) over its cells, blurs
them (Smooth, in cells) and quantizes them to the Tones palette, a k-means in CIELAB (its lightness times Lightness)
over the largest plan's cells, shared by every plan. Only cells wholly inside the circle get tiles: greedy
rectangles of one tone, grown along the row then up. A tone's relief level (0 mare, 1 highland, 2 bright) is its
cells' mean gradient position against HighlandAt and BrightAt. The limb tone (the base disc's, which shows in the
stepped sliver at the rim) is the tone nearest the mean colour of the cells the circle cuts.
Values come read-only from studio/build/Kit.luau (Kit.Moon; Kit.Detail.MOON_D and Kit.Finish.Moon's palette entry
for the previews). Needs numpy and Pillow.
"""
import hashlib
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
KIT_TEXT = (HERE / "Kit.luau").read_text()
PLAN_OUT = HERE / "MoonPlan.luau"

SOURCE_URL = "https://svs.gsfc.nasa.gov/vis/a000000/a004700/a004720/lroc_color_2k.jpg"
SOURCE_SHA256 = "f7130a1822681fa7512d7dcfd40db8c10b9ba4f06777910348698260ed7a2170"
MASTER_MIN = 512      # the master render's least side in pixels: a whole multiple of every plan's cells, and about
                      # the source's own resolution over the disc (2048 px round the equator: 652 across the disc)
KMEANS_ITERS = 60     # k-means rounds: it settles well inside this on these grids
PLAN_ROW = 12         # RECTS rows per line in the export


def kit_moon():
    """Kit.Moon's numbers, lists and Gradient, read from its table literal in Kit.luau."""
    body = re.search(r"^Kit\.Moon = \{\n(.*?)^\}", KIT_TEXT, re.M | re.S).group(1)
    out = {k: float(v) for k, v in re.findall(r"^\t(\w+) = (-?[0-9.]+),", body, re.M)}
    out.update({k: [float(x) for x in v.split(",")] for k, v in re.findall(r"^\t(\w+) = \{ ([0-9., ]+) \},", body,
                                                                             re.M)})
    grad = re.search(r"^\tGradient = \{\n(.*?)^\t\},", body, re.M | re.S).group(1)
    out["Gradient"] = [(float(p), (int(r), int(g), int(b)))
                       for p, r, g, b in re.findall(r"\{ ([0-9.]+), rgb\((\d+), (\d+), (\d+)\) \}", grad)]
    return out


def kit_use(name):
    m = re.search(r"^Kit\.Moon\." + name + r" = \{ Cells = (\d+), Scale = ([0-9.]+) \}", KIT_TEXT, re.M)
    return int(m.group(1)), float(m.group(2))


MOON = kit_moon()
CELLS = [int(c) for c in MOON["Cells"]]
TONES = int(MOON["Tones"])
MOON_D = float(re.search(r"^Kit\.Detail\.MOON_D = ([0-9.]+)", KIT_TEXT, re.M).group(1))
FABRIC = tuple(int(v) for v in re.search(r"^\tFabric = \{ M\.\w+, rgb\((\d+), (\d+), (\d+)\)", KIT_TEXT,
                                         re.M).groups())
HALL_CELLS = kit_use("Hall")[0]
LIFT_CELLS = kit_use("LiftHall")[0]

# previews only: the lift halls' radius on hall-zone (Kit.LiftHall.moon there, b3) and the viewing distances
LIFT_HALL_R = 2.125
HALL_VIEW = 25
LIFT_HALL_VIEWS = (6, 10, 15)
SCREEN_H, FOV = 1080, 70
# previews only: the old disc's four maria ({across, up, radius} in the moon's radius) and their RGB step from the
# cream, as the hall built them before this plan
OLD_MARIA = ((-0.3, 0.25, 0.22), (0.22, 0.32, 0.15), (0.08, -0.2, 0.28), (-0.28, -0.38, 0.12))
OLD_MARE_TONE = -12
# the orientation check (degrees: latitude north, longitude east); the first four are the brief's
FEATURES = (("Tycho", -43.3, -11.2), ("Copernicus", 9.6, -20.1), ("Mare Crisium", 17, 59), ("Mare Imbrium", 33, -16),
            ("Serenitatis", 28, 17.5), ("Tranquillitatis", 8.5, 31.4), ("Fecunditatis", -7.8, 51.3),
            ("Nubium", -21.3, -16.6), ("Procellarum", 18.4, -57.4))


# ======================================================================================
# the source and its projection
def load_source(path):
    data = Path(path).read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    assert digest == SOURCE_SHA256, f"moon_plan: {path} is not {SOURCE_URL} (sha256 {digest})"
    img = Image.open(path)
    img.load()
    return np.asarray(img.convert("RGB"), np.float64) / 255


def project(src, n):
    """The orthographic near side on an n x n grid over [-1, 1] (row 0 at the top): the source's colour (bilinear),
    the disc mask, mu (the cosine of the view angle) and r, per pixel centre."""
    h, w, _ = src.shape
    c = (np.arange(n) + 0.5) / n * 2 - 1
    u, v = np.meshgrid(c, -c)
    r2 = u * u + v * v
    inside = r2 <= 1
    mu = np.sqrt(np.clip(1 - r2, 0, 1))
    lat = np.arcsin(np.clip(v, -1, 1))
    lon = np.arctan2(u, mu)
    # the map is equirectangular, longitude -180 at its left edge and 0 at its middle, north at the top
    x = (lon / (2 * np.pi) + 0.5) * w - 0.5
    y = (0.5 - lat / np.pi) * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    xa, xb = x0 % w, (x0 + 1) % w
    ya, yb = np.clip(y0, 0, h - 1), np.clip(y0 + 1, 0, h - 1)
    rgb = ((src[ya, xa] * (1 - fx) + src[ya, xb] * fx) * (1 - fy) + (src[yb, xa] * (1 - fx) + src[yb, xb] * fx) * fy)
    return rgb, inside, mu, np.sqrt(r2)


def luminance(rgb):
    return 0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]


def gradient(t):
    stops = MOON["Gradient"]
    pos = np.array([p for p, _ in stops])
    cols = np.array([c for _, c in stops], np.float64) / 255
    return np.stack([np.interp(t, pos, cols[:, k]) for k in range(3)], -1)


def colour(rgb, inside, mu):
    """Kit.Moon's colour per pixel: (sRGB 0-1, the gradient position before the limb darkening)."""
    y = luminance(rgb)
    lo, hi = np.percentile(y[inside], [MOON["Lo"], MOON["Hi"]])
    t = (y - lo) / (hi - lo)
    # local contrast: the position pushed off its neighbourhood's (a Gaussian SharpenR of the disc's radius across)
    t = np.clip(t + MOON["Sharpen"] * (t - blur(t, inside.astype(np.float64), MOON["SharpenR"] * len(t) / 2)), 0, 1)
    ratio = rgb / np.maximum(y, 1e-6)[..., None]
    mean = ratio[inside].mean(0)
    col = gradient(t) * (1 + MOON["HueGain"] * (ratio / mean - 1))
    col *= (1 - MOON["Limb"] * (1 - mu))[..., None]
    return np.clip(col, 0, 1), t


# ======================================================================================
# CIELAB (D65) for the k-means
def to_lab(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = (lin[..., None, :] * m).sum(-1) / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > (6 / 29) ** 3, np.cbrt(xyz), xyz / (3 * (6 / 29) ** 2) + 4 / 29)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def space(rgb):
    """The k-means space: CIELAB with its lightness times Kit.Moon.Lightness."""
    lab = to_lab(rgb)
    lab[..., 0] *= MOON["Lightness"]
    return lab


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


def cell_grid(col, t, inside, n):
    """A plan's cells (row 0 at the top) from the master: the mean colour and gradient position over each cell's
    disc pixels, blurred by Smooth; the disc share of each cell; and the tiled cells (all four corners in the
    circle)."""
    s = col.shape[0] // n
    w = inside.astype(np.float64)
    share = w.reshape(n, s, n, s).mean((1, 3))
    num = (col * w[..., None]).reshape(n, s, n, s, 3).sum((1, 3))
    tn = (t * w).reshape(n, s, n, s).sum((1, 3))
    den = np.maximum(w.reshape(n, s, n, s).sum((1, 3)), 1e-9)
    cells = blur(num / den[..., None], share, MOON["Smooth"])
    tcell = blur(tn / den, share, MOON["Smooth"])
    e = np.arange(n + 1) / n * 2 - 1
    cu, cv = np.meshgrid(e, -e)
    corner = cu * cu + cv * cv <= 1 + 1e-12
    tiled = corner[:-1, :-1] & corner[:-1, 1:] & corner[1:, :-1] & corner[1:, 1:]
    return cells, tcell, share, tiled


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
    rgb, inside, mu, rad = project(src, master)
    col, t = colour(rgb, inside, mu)
    grids = {n: cell_grid(col, t, inside, n) for n in CELLS}
    big = max(CELLS)
    cells, tcell, share, tiled = grids[big]
    centres = kmeans(space(cells[tiled]), TONES)
    # each tone's sRGB colour is its cells' mean; tones run darkest to lightest
    label = np.argmin(((space(cells[tiled])[:, None, :] - centres[None]) ** 2).sum(-1), 1)
    srgb = np.array([cells[tiled][label == k].mean(0) for k in range(TONES)])
    tmean = np.array([tcell[tiled][label == k].mean() for k in range(TONES)])
    order = np.argsort(space(srgb)[:, 0], kind="stable")
    srgb, tmean = srgb[order], tmean[order]
    tones = np.round(srgb * 255).astype(int)
    level = np.where(tmean >= MOON["BrightAt"], 2, np.where(tmean >= MOON["HighlandAt"], 1, 0))
    lab_tones = space(tones / 255)
    plans = {}
    for n in CELLS:
        cells, tcell, share, tiled = grids[n]
        codes = np.argmin(((space(cells)[..., None, :] - lab_tones) ** 2).sum(-1), -1)
        cut = (share > 0) & ~tiled
        rim = space((cells[cut] * share[cut][:, None]).sum(0) / share[cut].sum())
        limb = int(np.argmin(((lab_tones - rim) ** 2).sum(-1)))
        plans[n] = dict(codes=codes, tiled=tiled, rects=merge_rects(codes, tiled), limb=limb)
    return dict(tones=tones, level=level, tmean=tmean, plans=plans, col=col, inside=inside, master=master)


# ======================================================================================
# checks and the export
def report(ok, label):
    print(f"  {'PASS' if ok else 'FAIL'}  {label}")
    return ok


def check(res):
    ok = True
    tones, level = res["tones"], res["level"]
    ok &= report(len(tones) == TONES and len({tuple(t) for t in tones}) == TONES,
                 f"{TONES} distinct tones, darkest to lightest")
    ok &= report(set(level.tolist()) == {0, 1, 2},
                 f"relief levels per tone {level.tolist()}: maria, highlands and bright rims all present")
    mare, high = tones[level == 0].mean(0), tones[level >= 1].mean(0)
    ok &= report(mare[2] - mare[0] > high[2] - high[0],
                 f"maria cooler than highlands (blue minus red: maria {mare[2] - mare[0]:.1f}, highlands "
                 f"{high[2] - high[0]:.1f})")
    for n in CELLS:
        p = res["plans"][n]
        cover = np.zeros((n, n), int)
        bad = 0
        e = np.arange(n + 1) / n * 2 - 1
        for c0, r0, c1, r1, k in p["rects"]:
            cover[r0:r1 + 1, c0:c1 + 1] += 1
            bad += int(np.any(p["codes"][r0:r1 + 1, c0:c1 + 1] != k))
            for cc in (c0, c1 + 1):
                for rr in (r0, r1 + 1):
                    bad += int(e[cc] ** 2 + e[rr] ** 2 > 1 + 1e-12)
        ok &= report(bool(np.all(cover[p["tiled"]] == 1)) and bool(np.all(cover[~p["tiled"]] == 0)) and bad == 0,
                     f"{n} cells: {len(p['rects'])} tiles cover the {int(p['tiled'].sum())} cells wholly inside the "
                     f"circle once each, in one tone each, every corner inside; limb tone {p['limb'] + 1}")
    return ok


def write_plan(res):
    lines = [
        "-- Generated by studio/build/moon_plan.py (brief 15 item 32: the detailed moon) from NASA's LROC colour",
        "-- map (SOURCE, public domain; SHA256 its checksum). Never hand-edit: change Kit.Moon or the script and",
        "-- re-run it. The near side as seen from Earth (orthographic, north up, Mare Crisium on the right) on a unit",
        "-- disc. TONES rows: r, g, b, level (the relief: 0 mare, 1 highland, 2 bright), darkest to lightest; every",
        "-- plan's.",
        "-- PLANS[cells]: LIMB, the base disc's tone (an index into TONES); RECTS rows, PLAN_ROW to a line: i0, j0,",
        "-- i1, j1, tone: one tile over the cells i0 to i1 - 1 (columns from the viewer's left) and j0 to j1 - 1 (rows",
        "-- from the bottom), cell k spanning -1 + 2k / cells to -1 + 2(k + 1) / cells; their union is every cell",
        "-- wholly inside the unit circle, once.",
        "return {",
        f'\tSOURCE = "{SOURCE_URL}",',
        f'\tSHA256 = "{SOURCE_SHA256}",',
        "\tTONES = {",
    ]
    lines += ["\t\t{%d, %d, %d, %d}," % (r, g, b, l) for (r, g, b), l in zip(res["tones"], res["level"])]
    lines += ["\t},", "\tPLANS = {"]
    for n in CELLS:
        p = res["plans"][n]
        lines += [f"\t\t[{n}] = {{", f"\t\t\tLIMB = {p['limb'] + 1},", "\t\t\tRECTS = {"]
        rows = ["{%d,%d,%d,%d,%d}," % (c0, n - 1 - r1, c1 + 1, n - r0, k + 1) for c0, r0, c1, r1, k in p["rects"]]
        lines += ["\t\t\t\t" + "".join(rows[k:k + PLAN_ROW]) for k in range(0, len(rows), PLAN_ROW)]
        lines += ["\t\t\t},", "\t\t},"]
    lines += ["\t},", "}", ""]
    PLAN_OUT.write_text("\n".join(lines))


# ======================================================================================
# previews
def render_plan(res, n, px, sub=4):
    """The plan as built, px across (antialiased): the base disc in the limb tone, the tiles over it, black round."""
    p = res["plans"][n]
    tones = res["tones"].astype(np.float64)
    m = px * sub
    c = (np.arange(m) + 0.5) / m * 2 - 1
    u, v = np.meshgrid(c, -c)
    disc = u * u + v * v <= 1
    col = np.floor((u + 1) / 2 * n).astype(int).clip(0, n - 1)
    row = np.floor((1 - v) / 2 * n).astype(int).clip(0, n - 1)
    img = np.zeros((m, m, 3))
    img[disc] = tones[p["limb"]]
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


def previews(res, out_dir):
    d = Path(out_dir)
    d.mkdir(parents=True, exist_ok=True)
    for n in CELLS:
        Image.fromarray(render_plan(res, n, n * 12)).save(d / f"moon_a_{n}.png")
    rows = []
    hall, small = view_px(MOON_D, HALL_VIEW), [(s, view_px(2 * LIFT_HALL_R, s)) for s in LIFT_HALL_VIEWS]
    for n in CELLS:
        imgs = [render_plan(res, n, hall)] + [render_plan(res, n, px) for _, px in small]
        labels = [f"{n} cells: hall {MOON_D:g} across at {HALL_VIEW} studs ({hall} px, "
                  f"{MOON_D / n:.3g}-stud tiles)"] + [f"lift hall r {LIFT_HALL_R} at {s} studs ({px} px)"
                                                     for s, px in small]
        rows.append(sheet(imgs, labels=labels))
    w = max(r.width for r in rows)
    out = Image.new("RGB", (w, sum(r.height for r in rows)), (24, 24, 28))
    y = 0
    for r in rows:
        out.paste(r, (0, y))
        y += r.height
    out.save(d / "moon_b_view.png")
    px = HALL_CELLS * 10
    sheet([render_old(px), render_plan(res, HALL_CELLS, px)],
          labels=["the old disc (Kit.Finish.Moon, four maria)", f"the new moon ({HALL_CELLS} cells)"]
          ).save(d / "moon_c_compare.png")
    m = res["master"]
    img = np.zeros((m, m, 3))
    img[res["inside"]] = res["col"][res["inside"]]
    im = Image.fromarray(np.round(img * 255).astype(np.uint8)).resize((2 * m, 2 * m), Image.BICUBIC)
    dr = ImageDraw.Draw(im)
    for name, la, lo in FEATURES:
        la, lo = math.radians(la), math.radians(lo)
        x = (math.cos(la) * math.sin(lo) + 1) / 2 * 2 * m
        y = (1 - math.sin(la)) / 2 * 2 * m
        dr.ellipse([x - 7, y - 7, x + 7, y + 7], outline=(255, 40, 40), width=2)
        dr.text((x + 10, y - 6), name, fill=(255, 80, 80))
    dr.text((10, 10), "N up, E right: orthographic near side, lat 0 lon 0 at the centre", fill=(230, 230, 230))
    im.save(d / "moon_d_orientation.png")
    print(f"  wrote moon_a_<cells>.png, moon_b_view.png, moon_c_compare.png and moon_d_orientation.png in {d}")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return False
    res = build_plans(load_source(sys.argv[1]))
    print(f"moon: {TONES} tones; plans of {CELLS} cells across")
    print("  tones (r, g, b, level, mean gradient position): " +
          "; ".join(f"{k + 1} ({r}, {g}, {b}) L{l} t{t:.2f}"
                    for k, ((r, g, b), l, t) in enumerate(zip(res["tones"], res["level"], res["tmean"]))))
    ok = check(res)
    for n in CELLS:
        rects = res["plans"][n]["rects"]
        print(f"  {n} cells: {len(rects)} tiles + 1 base disc = {len(rects) + 1} parts a moon; tile "
              f"{MOON_D / n:.4g} studs on the hall's {MOON_D:g}, {2 * LIFT_HALL_R / n:.4g} on a lift hall's")
    write_plan(res)
    print(f"  wrote {PLAN_OUT.name}")
    if len(sys.argv) > 2:
        previews(res, sys.argv[2])
    print("\nchecks", "PASS" if ok else "FAIL")
    return ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
