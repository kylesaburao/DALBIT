"""Shared kit for the five tongs-finish chopsticks (brief 74 item 36; not an item itself): each pair is the house
chopsticks form (_chop_kit: a lofted bar per stick from the dumped Grip/Shank/Tip, flat underside, fine rounded tip)
with its accents (bands, an end cap, a sleeve or a ribbed pad) turned round the grips from their dumped pieces, dressed
in the procedural finish of the tongs item it comes from (_batch4_forms.dress with that module's own settings), so the
copper, moonstone, titanium, gilt and jade read as the tongs did, baked on the chopsticks' own UVs.

Each item is one or two textured meshes: the sticks, with any accent of the same metalness joined in under its own
material (one atlas), and the accents of another metalness as their own mesh (a mesh has one metalness). They are
placed by CatalogueMeshes in the item's frame (unit: the house pair's length) and welded by the runtime to one root;
the runtime scales the pair to the held length (Kit.Food.Eat.Chopsticks).

Ids and upload names: _tong_chop_catalogue."""
import math
from collections import namedtuple

from items import _batch4_forms as F
from items import _chop_kit as K
from items import _tong_chop_catalogue as C
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas
STICK_PIECE = "Grip"  # the dumped piece whose finish the sticks wear and whose span the fingers hold
STATION = 0.012  # item units between a stick's sections
SHOULDER = 0.012  # item units: a long accent's rounded shoulder at each end (a band's: BAND_SHOULDER)
SHOULDER_ROWS = 4  # rows over a long accent's shoulder, which sets its row spacing
BAND_SHOULDER = 0.15  # a band's rounded shoulder at each end, a share of its length: it stands full over most of it,
#                       so a narrow band still reads as a ring at table distance

# one kind of accent piece: the dumped piece's name; long: a sleeve, pad or cap (short rounded shoulders, rows spaced
# by them) rather than a band (BAND_SHOULDER, _chop_kit's rows); crown_of(length) -> crown(t), for ribs or a bead;
# station: item units between a long accent's rows (default SHOULDER / SHOULDER_ROWS, fine enough for ribs)
Accent = namedtuple("Accent", "piece long crown_of station", defaults=(False, None, None))


def item_id(finish):
    return C.IDS[finish]


def sticks_name(finish):
    """The sticks mesh's upload name."""
    return C.UPLOAD[finish]


def mesh_names(finish, accents_part):
    """(sticks mesh, accents mesh) upload names: the finish's name, and that plus the accents' part name."""
    return sticks_name(finish), sticks_name(finish) + accents_part


def grip_span(ctx):
    """The studs along X the fingers hold: the dumped grips' span."""
    g = K.pieces(ctx, STICK_PIECE)[0]
    cx, sx = g["cf"]["pos"][0], g["size"][0]
    return ((cx - sx / 2) * ctx.unit, (cx + sx / 2) * ctx.unit)


def on_grip(ctx, opts):
    """A tongs finish's dress() options with its handled band (grip) moved onto the chopsticks' grips."""
    if "grip" not in opts:
        return dict(opts)
    return dict(opts, grip=dict(opts["grip"], x=grip_span(ctx)))


def tuned(opts, **changes):
    """A tongs finish's dress() options with some of its settings changed: each change a dict merged into that option
    (tuned(STEEL, streak={"amount": 0.12})), or a whole value."""
    out = dict(opts)
    for k, v in changes.items():
        out[k] = dict(out.get(k) or {}, **v) if isinstance(v, dict) else v
    return out


def stick_finish(ctx):
    return K.pieces(ctx, STICK_PIECE)[0]["finish"]


def accent_finish(ctx, accents):
    """The accents' one finish (they share a mesh, so they must share it)."""
    finishes = {p["finish"] for a in accents for p in K.pieces(ctx, a.piece)}
    assert len(finishes) == 1, "accents in more than one finish: %s" % sorted(finishes)
    return finishes.pop()


def sticks(ctx, name, mat, corner, segments, extra=()):
    """The pair's sticks as one mesh in `mat`, with the convexity, Wear and Cavity attributes the finishes read.
    extra: (material, parts) groups joined into the same mesh (accents with the sticks' metalness, accent_parts)."""
    knots = K.stick_knots(ctx)
    parts = []
    for i, g in enumerate(K.pieces(ctx, STICK_PIECE)):
        o = K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, g["cf"]["pos"][2], STATION),
                   lambda w, h, x: K.rounded_profile(w, h, corner, segments))
        o.data.materials.append(mat)
        parts.append(o)
    mats = [mat]
    for m, more in extra:
        if m not in mats:
            mats.append(m)
        parts += more
    return F.wear_attributes(K.finish_mesh(name, parts, tuple(mats)))


def ribs(period, depth):
    """crown_of for a pad: fine grip ribs `period` item units apart, `depth` of its section (the tongs' pads' RIB)."""
    return lambda length: lambda t: 1.0 - depth * (0.5 + 0.5 * math.cos(2 * math.pi * t * length / period))


def bead(amount):
    """crown_of for a sleeve: a slight swelling (`amount` of its section) toward both ends, over the tongs' sleeves'
    run (_batch4_forms.SLEEVE_BEAD_RUN)."""
    run = F.SLEEVE_BEAD_RUN

    def crown_of(length):
        def crown(t):
            d = min(t, 1 - t) * length
            return 1.0 + amount * (1 - d / run) ** 2 if d < run else 1.0
        return crown
    return crown_of


def accents(ctx, name, mat, corner, segments, kinds):
    """Every dumped piece of each Accent in `kinds`, turned round its stick, as one mesh in `mat`, with the Wear and
    Cavity attributes."""
    return F.wear_attributes(K.finish_mesh(name, accent_parts(ctx, mat, corner, segments, kinds), (mat,)))


def accent_parts(ctx, mat, corner, segments, kinds):
    """Every dumped piece of each Accent in `kinds`, turned round its stick, in `mat`: the unjoined parts."""
    knots = K.stick_knots(ctx)
    parts = []
    for a in kinds:
        for p in K.pieces(ctx, a.piece):
            sx = p["size"][0]
            opts = {}
            if a.crown_of:
                opts["crown"] = a.crown_of(sx)
            if a.long:
                opts["steps"] = math.ceil(sx / (a.station or SHOULDER / SHOULDER_ROWS))
                opts["shoulder"] = SHOULDER / sx
            else:
                opts["shoulder"] = BAND_SHOULDER
            o = K.collar(ctx, a.piece, p, knots, corner, segments, **opts)
            o.data.materials.append(mat)
            parts.append(o)
    return parts


# the shape of a smooth sleeve's rows (smooth_sleeves): few where the section is constant, many over the shoulders
SHOULDER_POWER = 0.8  # the shoulder's rise, section scale = sin(pi/2 * d) ** this (_chop_kit.collar's is 0.6: gentler)
SHOULDER_EASE = 1.2  # rows over a shoulder crowd toward its start, where the section rises fastest


def smooth_sleeves(ctx, mat, corner, segments, kinds, shoulder_rows, bead_rows):
    """Like accent_parts for long accents with a crown over a bead run (bead): rows only where the section changes
    (shoulder_rows over each shoulder, bead_rows over the rest of the bead run, none over the constant middle), so a
    smooth sleeve gets dense shoulders for the triangles a uniform spacing spends on its flat middle."""
    knots = K.stick_knots(ctx)
    parts = []
    for a in kinds:
        assert a.long and a.crown_of, "smooth_sleeves is for long accents with a crown: %s" % (a,)
        for p in K.pieces(ctx, a.piece):
            sx, sy, sz = p["size"]
            cx, _, cz = p["cf"]["pos"]
            shoulder = SHOULDER / sx
            run = F.SLEEVE_BEAD_RUN / sx
            ds = [shoulder * (k / shoulder_rows) ** SHOULDER_EASE for k in range(shoulder_rows + 1)]
            ds += [shoulder + (run - shoulder) * j / bead_rows for j in range(1, bead_rows + 1)]
            ts = sorted({round(d, 6) for d in ds} | {round(1 - d, 6) for d in ds})
            crown = a.crown_of(sx)
            rows = []
            for t in ts:
                x = cx - sx / 2 + sx * t
                bw, bh = K.size_at(knots, x)
                b = math.sin(math.pi / 2 * min(min(t, 1 - t) / shoulder, 1.0)) ** SHOULDER_POWER
                k = crown(t)
                w = (bw * K.COLLAR_INSET + (sz - bw * K.COLLAR_INSET) * b) * k
                h = (bh * K.COLLAR_INSET + (sy - bh * K.COLLAR_INSET) * b) * k
                rows.append((x, cz, w, h + K.COLLAR_WRAP * b, -K.COLLAR_WRAP * b))
            o = K.loft(ctx, a.piece, rows, lambda w, h, x: K.rounded_profile(w, h, corner, segments))
            o.data.materials.append(mat)
            parts.append(o)
    return parts


MILKY_DETAIL, MILKY_ROUGHNESS = 2.0, 0.5  # the cloud noise's octaves and falloff: few and soft
MILKY_EDGES = (0.3, 0.7)  # the noise values the clouds' smoothstep runs between


def milky(ctx, finish, mat, *, scale, offset, value, gain, cool, rough_swing):
    """Milky depth for a dressed stone material (after dressed()): soft clouds, stretched along the stick by `scale`
    (cells per unit on each axis), lighten the stone toward a pearl (the finish's own luminance without its hue,
    `cool` of the way at the clouds' cores) and scale its value from gain[0] (between clouds) to gain[1] (cores); the
    cores are also glossier (roughness lower by `rough_swing` across the clouds' range). Wired on top of whatever
    dress() drove, so the veins and the rubbed edges stay. `value` is the material's own value shift."""
    g = F._Graph(mat)
    base, rough = g.b.inputs["Base Color"], g.b.inputs["Roughness"]
    col = base.links[0].from_socket
    r = rough.links[0].from_socket if rough.links else rough.default_value
    for socket in (base, rough):
        for link in list(socket.links):
            g.nt.links.remove(link)
    soft = g.ramp(g.noise(scale, detail=MILKY_DETAIL, rough=MILKY_ROUGHNESS, offset=offset), *MILKY_EDGES)
    pearl = F.tone(F.finish_rgb(ctx, finish), value, 0.0)
    col = g.mix_rgb(col, pearl, g.math("MULTIPLY", soft, cool))
    col = g.scale_rgb(col, g.math("ADD", gain[0], g.math("MULTIPLY", soft, gain[1] - gain[0])))
    g.link(col, base)
    g.put(rough, g.math("SUBTRACT", r, g.math("MULTIPLY", g.math("SUBTRACT", soft, 0.5), rough_swing)))


def tag(ctx, obj, finish, maps=(), rough=None):
    """Tags a mesh: the maps it bakes (colour only when none are named), metalness (and roughness unless baked) one
    value from its finish (or `rough`)."""
    f_rough, metal = F.surface(ctx, finish)
    uniform = {MAP_METALNESS: metal}
    if MAP_ROUGHNESS not in maps:
        uniform[MAP_ROUGHNESS] = f_rough if rough is None else rough
    return ctx.tag(obj, KIND_TEXTURED, maps=maps or None, uniform=uniform)
