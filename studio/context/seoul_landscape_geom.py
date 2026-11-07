#!/usr/bin/env python3
"""Plan geometry for the stadium's site (seoul_landscape): oriented rects (cx, cy, hu, hv, yaw in degrees, CCW from
plan +x), polygons (lists of plan points), their overlaps, cuts and distances, and a grid index of rects. Pure Python 3,
stdlib only; no design values but MIN_PIECE.

Polygons: in_poly, dist_pt_poly, dist_poly_poly, band_xrange, band_overlap_xrange, band_yrange, edge_hit, clip_half
(a convex window) and strip_reach take any simple polygon, convex or concave (a tower's footprint clipped to the drum's
line is concave); overlap, clip, carve, cut_round, clip_fit and fit_all take convex ones only (SAT): split a concave
one with convex_parts first.

    convex_parts(poly), is_simple(poly), is_convex(poly)
    rect_pts(r), ccw(pts), convex_hull(pts), edges(poly), overlap(a, b, grow), in_poly(p, poly), box_poly(box),
    grow_box(box, g), poly_center(poly) (the vertex mean), poly_centroid(polys) (the area centroid),
    dist_pt_rect(p, r), dist_pt_poly(p, poly), dist_poly_poly(a, b),
    poly_box(poly) (x0, y0, x1, y1), in_poly_boxed(p, poly, box) (in_poly), within_poly(p, poly, box, tol) (whether
    dist_pt_poly(p, poly) <= tol): box is poly's poly_box, which answers for a point well outside it,
    band_xrange(poly, y0, y1), band_overlap_xrange(poly, y0, y1) (None where poly only touches the band),
    band_yrange(poly, x0, x1), edge_hit(poly, x, upper), frange(a, b, step),
    free_spans(a, b, cuts), clip_half(poly, n, c), strip_reach(poly, origin, u, half)
    lower_spans(poly, segments, gap): the x-spans of the segments along poly's lower side, merged
    nearest_in(spans, x, inset): x moved into the nearest span, shrunk by inset (or None)
    clip(r, poly, grow) / clip_all(r, polys, grow): r cut back along one of its own axes to clear poly (or None)
    clip_fit(r, polys, grow, tol): as clip_all, halving r where a cut would leave more than tol open beside poly
    fit_all(rects, polys, grow, tol): clip_fit over each of rects, one flat list
    disc_span(centre, radius, p, u, d0, d1) / disc_clear(centre, radius, p, u, t0, t1, d0, d1): a strip along a line
    against a disc (where it meets it, and what of a length of it stays clear)
    carve(r, poly, grow) / carve_all(rects, polys, grow): r less poly's bounding box in r's axes (up to four rects)
    cut_round(rects, polys, grow): each rect clipped or carved, whichever fits its size against the polygon's
    Index(rects, cell): .near(p, reach) indices, .covered(p, tol) whether p lies within tol of any rect
"""
import math

MIN_PIECE = 1.0   # a cut piece narrower than this is left out (the site's overlays cover such cuts)
ON_SEGMENT_EPS = 1e-9   # on_segment's default: how near a segment a point counts as on it
BOX_SLACK = 1e-6  # in_poly_boxed, within_poly: how far outside a polygon's box a point stays undecided by the box
BAND_EPS = 1e-6   # how near a band's edge a vertex counts as on it, and the least height a band overlap has


def rect_pts(r):
    """An oriented rect (cx, cy, hu, hv, yaw) -> its 4 corners, CCW."""
    cx, cy, hu, hv, yaw = r
    a = math.radians(yaw)
    ux, uy, vx, vy = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
    return [(cx + su * hu * ux + sv * hv * vx, cy + su * hu * uy + sv * hv * vy)
            for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def ccw(pts):
    area = sum(pts[i - 1][0] * pts[i][1] - pts[i][0] * pts[i - 1][1] for i in range(len(pts)))
    return list(pts) if area > 0 else list(reversed(pts))


def convex_hull(pts):
    pts = sorted(set((round(x, 6), round(y, 6)) for x, y in pts))
    if len(pts) <= 2:
        return pts

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (p[1] - h[-2][1])
                                   - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0])) <= 0:
                h.pop()
            h.append(p)
        return h
    lo, hi = half(pts), half(list(reversed(pts)))
    return lo[:-1] + hi[:-1]


def edges(poly):
    """(outward unit normal, offset) per edge of a CCW convex polygon: outside is n.p > c."""
    out = []
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % len(poly)]
        ln = math.hypot(x1 - x0, y1 - y0)
        if ln > 1e-9:
            n = ((y1 - y0) / ln, -(x1 - x0) / ln)
            out.append((n, n[0] * x0 + n[1] * y0))
    return out


def overlap(a, b, grow=0.0):
    """Whether convex polygons a and b overlap by more than -grow on every separating axis (SAT)."""
    for poly in (a, b):
        for n, _ in edges(ccw(poly)):
            pa = [n[0] * x + n[1] * y for x, y in a]
            pb = [n[0] * x + n[1] * y for x, y in b]
            if max(pa) + grow <= min(pb) or max(pb) + grow <= min(pa):
                return False
    return True


def clip(r, poly, grow):
    """r cut back along one of its own axes so it lies wholly outside the convex polygon poly grown by `grow` (the cut
    that keeps the most), r itself when they don't meet, or None when less than min_piece is left."""
    if not overlap(rect_pts(r), poly, grow):
        return r
    cx, cy, hu, hv, yaw = r
    a = math.radians(yaw)
    axes = ((math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a)))
    best, best_area = None, 0.0
    for n, c in edges(ccw(poly)):
        need = c + grow - (n[0] * cx + n[1] * cy)
        for k in (0, 1):
            ax, other = axes[k], axes[1 - k]
            h, ho = (hu, hv) if k == 0 else (hv, hu)
            dot = n[0] * ax[0] + n[1] * ax[1]
            slack = need + ho * abs(n[0] * other[0] + n[1] * other[1])
            if abs(dot) < 1e-9:
                lo, hi = (-h, h) if slack <= 0 else (1.0, 0.0)
            elif dot > 0:
                lo, hi = max(-h, slack / dot), h
            else:
                lo, hi = -h, min(h, slack / dot)
            if hi - lo >= MIN_PIECE and (hi - lo) * ho > best_area:
                m = (lo + hi) / 2
                best_area = (hi - lo) * ho
                nx, ny = cx + ax[0] * m, cy + ax[1] * m
                best = (nx, ny, (hi - lo) / 2, hv, yaw) if k == 0 else (nx, ny, hu, (hi - lo) / 2, yaw)
    return best


def carve(r, poly, grow):
    """r less the bounding box (in r's own axes) of the convex polygon poly grown by `grow`: up to four rects round it
    (two the full height either side, two between them), each at least min_piece; [r] when they don't meet."""
    if not overlap(rect_pts(r), poly, grow):
        return [r]
    cx, cy, hu, hv, yaw = r
    a = math.radians(yaw)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    pu = [(x - cx) * u[0] + (y - cy) * u[1] for x, y in poly]
    pv = [(x - cx) * v[0] + (y - cy) * v[1] for x, y in poly]
    u0, u1 = max(-hu, min(pu) - grow), min(hu, max(pu) + grow)
    v0, v1 = max(-hv, min(pv) - grow), min(hv, max(pv) + grow)
    if v0 + hv < MIN_PIECE:   # no strip too thin to keep beside it: the middle pieces run to the edge instead
        v0 = -hv
    if hv - v1 < MIN_PIECE:
        v1 = hv
    out = []

    def add(ua, ub, va, vb):
        if ub - ua >= MIN_PIECE and vb - va >= MIN_PIECE:
            mu, mv = (ua + ub) / 2, (va + vb) / 2
            out.append((cx + u[0] * mu + v[0] * mv, cy + u[1] * mu + v[1] * mv, (ub - ua) / 2, (vb - va) / 2, yaw))
    add(-hu, hu, -hv, v0)
    add(-hu, hu, v1, hv)
    add(-hu, u0, v0, v1)
    add(u1, hu, v0, v1)
    return out


def carve_all(rects, polys, grow):
    for poly in polys:
        rects = [q for r in rects for q in carve(r, poly, grow)]
    return rects


def cut_round(rects, polys, grow):
    """rects clear of each convex polygon grown by grow: a rect no longer than the polygon is narrow is cut back along
    one axis (clip: no gap but on the cut side), a longer one carved round it (carve: the polygon may sit inside it)."""
    for poly in polys:
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        small = min(max(xs) - min(xs), max(ys) - min(ys))
        out = []
        for r in rects:
            if 2 * max(r[2], r[3]) <= small:
                q = clip(r, poly, grow)
                out += [] if q is None else [q]
            else:
                out += carve(r, poly, grow)
        rects = out
    return rects


def clip_all(r, polys, grow):
    for poly in polys:
        if r is None:
            return None
        r = clip(r, poly, grow)
    return r


def removed_part(r, q):
    """The corners of what clip took off r to leave q (q None: all of r): clip cuts one end off along one axis."""
    if q is None:
        return rect_pts(r)
    cx, cy, hu, hv, yaw = r
    a = math.radians(yaw)
    u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    du = (q[0] - cx) * u[0] + (q[1] - cy) * u[1]
    dv = (q[0] - cx) * v[0] + (q[1] - cy) * v[1]
    if q[2] < hu - 1e-9:
        lo, hi = (-hu, du - q[2]) if du - q[2] > -hu + 1e-9 else (du + q[2], hu)
        m, h = (lo + hi) / 2, (hi - lo) / 2
        return rect_pts((cx + u[0] * m, cy + u[1] * m, h, hv, yaw))
    if q[3] < hv - 1e-9:
        lo, hi = (-hv, dv - q[3]) if dv - q[3] > -hv + 1e-9 else (dv + q[3], hv)
        m, h = (lo + hi) / 2, (hi - lo) / 2
        return rect_pts((cx + v[0] * m, cy + v[1] * m, hu, h, yaw))
    return []


def halves(r):
    """r halved across its longer side."""
    cx, cy, hu, hv, yaw = r
    a = math.radians(yaw)
    if hu >= hv:
        dx, dy = math.cos(a) * hu / 2, math.sin(a) * hu / 2
        return [(cx - dx, cy - dy, hu / 2, hv, yaw), (cx + dx, cy + dy, hu / 2, hv, yaw)]
    dx, dy = -math.sin(a) * hv / 2, math.cos(a) * hv / 2
    return [(cx - dx, cy - dy, hu, hv / 2, yaw), (cx + dx, cy + dy, hu, hv / 2, yaw)]


def clip_fit(r, polys, grow, tol):
    """r clear of each convex polygon grown by grow, as clip_all, except that where a cut would leave more than tol
    open between what it keeps and the polygon (a cut across r at a slant to the polygon's edge), r is halved across
    its longer side and each half fitted again, down to halves MIN_PIECE long: a list of rects whose cut ends all lie
    within tol of the polygons, so an overlay tol wide along their edges covers every cut."""
    out, todo = [], [r]
    while todo:
        cur = todo.pop()
        for poly in polys:
            q = clip(cur, poly, grow)
            if q is cur:
                continue
            gap = max((dist_pt_poly(p, poly) for p in removed_part(cur, q)), default=0.0)
            if gap > tol and max(cur[2], cur[3]) > MIN_PIECE:
                todo += halves(cur)
                cur = None
                break
            cur = q
            if cur is None:
                break
        if cur is not None:
            out.append(cur)
    return out



def fit_all(rects, polys, grow, tol):
    """Each of rects through clip_fit(r, polys, grow, tol): every cut end within tol of the polygons, at any angle
    between a rect and a polygon (where carve leaves the polygon's bounding box in the rect's axes open)."""
    return [q for r in rects for q in clip_fit(r, polys, grow, tol)]

def disc_span(centre, radius, p, u, d0, d1):
    """The (t0, t1) along the line p + u t (u a unit vector) where a strip on it, d0 <= d <= d1 along n = (u.y, -u.x)
    (u turned right), meets the disc (centre, radius), or None."""
    n = (u[1], -u[0])
    fx, fy = centre[0] - p[0], centre[1] - p[1]
    tc, dc = fx * u[0] + fy * u[1], fx * n[0] + fy * n[1]
    m = min(max(dc, d0), d1)
    h2 = radius * radius - (dc - m) ** 2
    if h2 <= 0:
        return None
    h = math.sqrt(h2)
    return tc - h, tc + h


def disc_clear(centre, radius, p, u, t0, t1, d0, d1):
    """What of the strip length t0..t1, d0..d1 (as disc_span's) stays clear of the disc: a list of (d0, d1) ranges
    across it, each at least MIN_PIECE."""
    n = (u[1], -u[0])
    fx, fy = centre[0] - p[0], centre[1] - p[1]
    tc, dc = fx * u[0] + fy * u[1], fx * n[0] + fy * n[1]
    near = min(max(tc, t0), t1) - tc
    if near * near >= radius * radius:
        return [(d0, d1)]
    w = math.sqrt(radius * radius - near * near)
    keep = [(d0, min(d1, dc - w)), (max(d0, dc + w), d1)]
    return [(a, b) for a, b in keep if b - a >= MIN_PIECE]


def dist_pt_rect(p, r):
    cx, cy, hu, hv, yaw = r
    a = math.radians(yaw)
    dx, dy = p[0] - cx, p[1] - cy
    u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
    return math.hypot(max(abs(u) - hu, 0.0), max(abs(v) - hv, 0.0))


def on_segment(p, a, b, eps=ON_SEGMENT_EPS):
    """Whether p lies on the segment a-b (within eps)."""
    if not (min(a[0], b[0]) - eps <= p[0] <= max(a[0], b[0]) + eps
            and min(a[1], b[1]) - eps <= p[1] <= max(a[1], b[1]) + eps):
        return False
    return abs((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) <= eps * max(1.0, math.dist(a, b))


def in_poly(p, poly):
    """Whether p lies inside a simple polygon (either winding, convex or not) or on its boundary: a crossing count
    along a ray to +x. An edge wholly over or under p by more than 2 ON_SEGMENT_EPS is neither touched nor crossed; the
    second eps is slack over on_segment's own rounding at plan sizes, so the skip only ever drops edges it would refuse."""
    inside = False
    py = p[1]
    above, under = py + 2 * ON_SEGMENT_EPS, py - 2 * ON_SEGMENT_EPS
    for i in range(len(poly)):
        a, b = poly[i - 1], poly[i]
        if (a[1] > above and b[1] > above) or (a[1] < under and b[1] < under):
            continue
        if on_segment(p, a, b):
            return True
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            inside = not inside
    return inside


def _edge_distances(p, poly):
    """p's distance to each edge of poly, in edge order."""
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % len(poly)]
        dx, dy = x1 - x0, y1 - y0
        t = max(0.0, min(1.0, ((p[0] - x0) * dx + (p[1] - y0) * dy) / ((dx * dx + dy * dy) or 1.0)))
        yield math.hypot(p[0] - x0 - t * dx, p[1] - y0 - t * dy)


def dist_pt_poly(p, poly):
    if in_poly(p, poly):
        return 0.0
    return min(_edge_distances(p, poly), default=math.inf)


def poly_box(poly):
    xs, ys = [q[0] for q in poly], [q[1] for q in poly]
    return (min(xs), min(ys), max(xs), max(ys))


def in_poly_boxed(p, poly, box):
    """in_poly(p, poly), box being poly_box(poly). Exact: more than BOX_SLACK outside the box p is on no edge (on_segment
    allows only its eps, far under BOX_SLACK), and its crossing count is even: above, below or to the right of the box its
    ray crosses nothing, and to the left it crosses every edge straddling its y, an even number on a closed loop."""
    if (p[0] < box[0] - BOX_SLACK or p[0] > box[2] + BOX_SLACK
            or p[1] < box[1] - BOX_SLACK or p[1] > box[3] + BOX_SLACK):
        return False
    return in_poly(p, poly)


def within_poly(p, poly, box, tol):
    """dist_pt_poly(p, poly) <= tol, box being poly_box(poly), stopping at the first edge within tol. Exact: more than
    tol + BOX_SLACK outside the box p is further than that from poly, and BOX_SLACK is far over the rounding of a
    computed distance at plan sizes, so that distance is over tol too; min(ds) <= tol is any(d <= tol for d in ds)."""
    reach = tol + BOX_SLACK
    if p[0] < box[0] - reach or p[0] > box[2] + reach or p[1] < box[1] - reach or p[1] > box[3] + reach:
        return False
    if in_poly(p, poly):
        return 0.0 <= tol
    return any(d <= tol for d in _edge_distances(p, poly))


def segments_meet(a, b, c, d):
    """Whether the segments a-b and c-d touch or cross."""
    def side(p, q, r):
        v = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
        return 0 if abs(v) <= 1e-12 else (1 if v > 0 else -1)
    s1, s2, s3, s4 = side(a, b, c), side(a, b, d), side(c, d, a), side(c, d, b)
    if s1 != s2 and s3 != s4 and 0 not in (s1, s2, s3, s4):
        return True
    return on_segment(c, a, b) or on_segment(d, a, b) or on_segment(a, c, d) or on_segment(b, c, d)


def polys_meet(a, b):
    """Whether two simple polygons (or a polygon and a segment, two points) touch or overlap."""
    if any(segments_meet(a[i - 1], a[i], b[j - 1], b[j]) for i in range(len(a)) for j in range(len(b))):
        return True
    return in_poly(a[0], b) or in_poly(b[0], a)


def dist_poly_poly(a, b):
    """The least distance between simple polygons a and b, convex or not (0 where they meet): a vertex of one against
    the other's edges."""
    if polys_meet(a, b):
        return 0.0
    return min(min(dist_pt_poly(p, b) for p in a), min(dist_pt_poly(q, a) for q in b))


def turn_cross(a, b, c):
    return (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])


def is_convex(poly, eps=1e-9):
    """Whether a CCW polygon is convex (no right turn beyond eps)."""
    return all(turn_cross(poly[i - 2], poly[i - 1], poly[i]) >= -eps for i in range(len(poly)))


def is_simple(poly):
    """Whether a polygon of three or more points has non-zero area and no two of its edges meet but neighbours at
    their shared vertex."""
    n = len(poly)
    area = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(n)) / 2
    if n < 3 or abs(area) <= 1e-9:
        return False
    for i in range(n):
        for j in range(i + 1, n):
            if j == i + 1 or (i == 0 and j == n - 1):
                continue
            if segments_meet(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n]):
                return False
    return True


def drop_collinear(poly, eps=1e-9):
    out = list(poly)
    i = 0
    while len(out) > 3 and i < len(out):
        a, b, c = out[i - 1], out[i], out[(i + 1) % len(out)]
        if abs(turn_cross(a, b, c)) <= eps * max(1.0, math.dist(a, b)):
            out.pop(i)
            i = max(0, i - 1)
        else:
            i += 1
    return out


def triangulate(poly):
    """Ear clipping of a simple CCW polygon without collinear vertices: a list of CCW triangles."""
    rest, out = list(poly), []
    while len(rest) > 3:
        for i in range(len(rest)):
            a, b, c = rest[i - 1], rest[i], rest[(i + 1) % len(rest)]
            if turn_cross(a, b, c) <= 1e-12:
                continue
            tri = [a, b, c]
            if any(in_poly(q, tri) for q in rest if q not in tri):
                continue
            out.append(tri)
            rest.pop(i)
            break
        else:
            raise ValueError(f"seoul_landscape_geom: no ear in {rest} (not a simple CCW polygon)")
    return out + [rest]


def merged(a, b):
    """The union of two CCW polygons sharing an edge (u, v in a, v, u in b), or None when they share none."""
    for i in range(len(a)):
        u, v = a[i], a[(i + 1) % len(a)]
        for j in range(len(b)):
            if b[j] == v and b[(j + 1) % len(b)] == u:
                ar = a[i + 1:] + a[:i + 1]                  # from v round to u
                br = b[j + 1:] + b[:j + 1]                  # from u round to v
                return ar + br[1:-1]
    return None


def convex_parts(poly):
    """A simple polygon (any winding) as convex CCW pieces whose union it is: itself when convex, else its ear-clipped
    triangles merged across shared edges while the union stays convex (Hertel-Mehlhorn)."""
    p = drop_collinear(ccw(list(poly)))
    if is_convex(p):
        return [p]
    parts = triangulate(p)
    joined = True
    while joined:
        joined = False
        for i in range(len(parts)):
            for j in range(i + 1, len(parts)):
                m = merged(parts[i], parts[j])
                if m is not None and is_convex(m):
                    parts[i] = drop_collinear(m)
                    parts.pop(j)
                    joined = True
                    break
            if joined:
                break
    return parts


def band_xrange(poly, y0, y1):
    """The x extent of a convex polygon within the band y0..y1, or None. The band's edges count: a vertex on one, or a
    side lying along one, is within it."""
    xs = []
    pts = list(poly)
    e = BAND_EPS
    for i in range(len(pts)):
        a, b = pts[i - 1], pts[i]
        if y0 - e <= b[1] <= y1 + e:
            xs.append(b[0])
        for y in (y0, y1):
            if (a[1] - y) * (b[1] - y) < 0 and y0 - e < y < y1 + e:
                xs.append(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]))
    return (min(xs), max(xs)) if xs else None


def band_overlap_xrange(poly, y0, y1):
    """band_xrange where the polygon overlaps the band y0..y1 with some height, else None: a polygon that only touches
    the band (a vertex or a side on one of its edges) does not overlap it."""
    ys = [p[1] for p in poly]
    if min(max(ys), y1) - max(min(ys), y0) <= BAND_EPS:
        return None
    return band_xrange(poly, y0, y1)


def band_yrange(poly, x0, x1):
    """The y extent of a convex polygon within the band x0..x1, or None."""
    return band_xrange([(y, x) for x, y in poly], x0, x1)


def clip_half(poly, n, c):
    """The convex polygon poly cut to the half-plane n.p <= c (Sutherland-Hodgman), possibly empty."""
    out = []
    for i in range(len(poly)):
        a, b = poly[i - 1], poly[i]
        sa, sb = n[0] * a[0] + n[1] * a[1] - c, n[0] * b[0] + n[1] * b[1] - c
        if sa <= 0:
            out.append(a)
        if sa * sb < 0:
            t = sa / (sa - sb)
            out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
    return out


def strip_reach(poly, origin, u, half):
    """The least t >= 0 at which the strip origin + u t, half wide either side, meets the convex polygon, or None."""
    n = (-u[1], u[0])
    c = n[0] * origin[0] + n[1] * origin[1]
    part = clip_half(clip_half(poly, n, c + half), (-n[0], -n[1]), half - c)
    ts = [(x - origin[0]) * u[0] + (y - origin[1]) * u[1] for x, y in part]
    ts = [t for t in ts if t >= 0]
    return min(ts) if ts else None


def box_poly(b):
    x0, y0, x1, y1 = b
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def grow_box(b, g):
    return (b[0] - g, b[1] - g, b[2] + g, b[3] + g)


def poly_center(poly):
    """The vertex mean: a sort key for which polygon stands where, not its centre (a dense run of vertices, as a
    footprint cut along the drum's arc, pulls it that way); poly_centroid gives the centre."""
    return sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)


def poly_centroid(polys):
    """The area centroid of one or more simple polygons with area (each convex or not), weighted by area: where the
    shape's centre is, whatever its vertices' spacing. Raises when they enclose no area."""
    total = sx = sy = 0.0
    for poly in polys:
        for i in range(len(poly)):
            (x0, y0), (x1, y1) = poly[i - 1], poly[i]
            c = x0 * y1 - x1 * y0
            total += c / 2
            sx += (x0 + x1) * c / 6
            sy += (y0 + y1) * c / 6
    if abs(total) < 1e-12:
        raise ValueError(f"seoul_landscape_geom: poly_centroid of polygons with no area: {polys}")
    return sx / total, sy / total


def frange(a, b, step):
    out, x = [], a
    while x <= b + 1e-9:
        out.append(x)
        x += step
    return out


def free_spans(a, b, cuts):
    spans = [(a, b)]
    for c0, c1 in cuts:
        nxt = []
        for s0, s1 in spans:
            if c1 <= s0 or c0 >= s1:
                nxt.append((s0, s1))
                continue
            if c0 > s0:
                nxt.append((s0, c0))
            if c1 < s1:
                nxt.append((c1, s1))
        spans = nxt
    return [(s0, s1) for s0, s1 in spans if s1 - s0 >= MIN_PIECE]


def edge_hit(poly, x, upper):
    """Where the vertical line x meets poly's upper (or lower) side: (y, that side's unit direction), or None."""
    hits = []
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i - 1], poly[i]
        if x0 != x1 and (x0 - x) * (x1 - x) <= 0:
            ln = math.hypot(x1 - x0, y1 - y0)
            hits.append((y0 + (x - x0) / (x1 - x0) * (y1 - y0), ((x1 - x0) / ln, (y1 - y0) / ln)))
    if not hits:
        return None
    return max(hits) if upper else min(hits)


def lower_spans(poly, segments, gap):
    """The x-spans (lo, hi), west to east, of the segments ((x, y), (x, y)) that run along poly's lower side (each one's
    midpoint south of where a vertical line through it meets that side, edge_hit), merged where they lie within gap of
    each other."""
    spans = []
    for a, b in segments:
        mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        hit = edge_hit(poly, mx, False)
        if hit is not None and my < hit[0]:
            spans.append((min(a[0], b[0]), max(a[0], b[0])))
    out = []
    for lo, hi in sorted(spans):
        if out and lo <= out[-1][1] + gap:
            out[-1] = (out[-1][0], max(out[-1][1], hi))
        else:
            out.append((lo, hi))
    return out


def nearest_in(spans, x, inset):
    """x moved into the nearest of spans, each shrunk by inset at both ends, or None when none is longer than that."""
    best = None
    for lo, hi in spans:
        if hi - lo < 2 * inset:
            continue
        q = min(max(x, lo + inset), hi - inset)
        if best is None or abs(q - x) < abs(best - x):
            best = q
    return best


class Index:
    """A grid hash of oriented rects' bounding boxes."""

    def __init__(self, rects, cell):
        self.cell, self.rects, self.grid = cell, rects, {}
        for i, r in enumerate(rects):
            pts = rect_pts(r)
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            for gx in range(math.floor(min(xs) / cell), math.floor(max(xs) / cell) + 1):
                for gy in range(math.floor(min(ys) / cell), math.floor(max(ys) / cell) + 1):
                    self.grid.setdefault((gx, gy), []).append(i)

    def near(self, p, reach):
        c, out = self.cell, set()
        for gx in range(math.floor((p[0] - reach) / c), math.floor((p[0] + reach) / c) + 1):
            for gy in range(math.floor((p[1] - reach) / c), math.floor((p[1] + reach) / c) + 1):
                out.update(self.grid.get((gx, gy), ()))
        return out

    def covered(self, p, tol=0.0):
        return any(dist_pt_rect(p, self.rects[i]) <= tol for i in self.near(p, tol))
