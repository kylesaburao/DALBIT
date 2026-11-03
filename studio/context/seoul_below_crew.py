#!/usr/bin/env python3
"""The crew rooms below the Seoul 2100 stadium (brief 42 answers 23 and 33, builder s5): the show control room under
NEEDLE's podium, the headliner's suite and the DJs' green room, the wardrobe and the artist lounge in lower HWA's
language (walnut, charcoal wool, cognac leather, brass, a Charcoal ceiling with coves), and the staff rooms (lounge,
canteen, changing, first aid, security, crew office). Python 3, stdlib only; not run by Rojo (.py). The contract: s5's
contract.md and the kit it names (seoul_below_kit.py); every helper the kit has is the kit's.

API
    ROOM_KINDS                  the Room kinds this module fits out (every other kind is skipped)
    build(ctx, layout, w, kit)  for each of layout["rooms"] whose kind is one of ROOM_KINDS: a model named for the
                                room, kit.room_shell, then the fit-out rows into the writer w. Returns None.
    rooms_of(layout)            the layout's Room records (the one place the layout's key is read)

How a room is fitted
    1. A plan (pure, room-local u, v; class Plan): the show control's screen wall, the headliner's WC in a corner,
       then the wall pieces (counters, lockers, racks, shelves, fridges, showers), each where it leaves the most for
       the seating (every candidate scored by a trial packing of the group slots), clear of every door's approach;
       then the floating groups (lounges, tables, desks, benches, the show control's tiers with the producer's
       booth) packed from the front wall, CLEAR_AISLE from every wall piece, door approach and other group,
       SPACE_BEHIND off bare walls, and moved together toward the room's middle. A required piece or group that
       finds no room warns; optional pieces (opt) and fill slots take what room is left, silently: the room's
       capacity at CLEAR_AISLE.
    2. The shell (kit.room_shell; floor cuts under the WC's partitions), then each piece's rows, the coves, the
       downlights over the seats and a bilingual plate beside every door on its corridor face.
Lights: the shell's glow lines carry HwaWalkDown; HwaDown over every seating group, bar and bench; Cove in each cove
run; Panel on each screen of a screen wall.
Seats are "S" rows where a player sits. Heights are the kit's: relative to the room's finished floor.

The suite: python3 studio/context/tests/seoul_below_crew_test.py
"""
import math

import seoul_rows as SR

# ---------------------------------------------------------------- names (one definition each)
KIND_SHOW = "show_control"
KIND_HEADLINER = "green_headliner"
KIND_GREEN = "green_dj"
KIND_WARDROBE = "wardrobe"
KIND_ARTIST = "artist_lounge"
KIND_STAFF_LOUNGE = "staff_lounge"
KIND_CANTEEN = "canteen"
KIND_CHANGING = "changing"
KIND_FIRST_AID = "first_aid"
KIND_SECURITY = "security"
KIND_OFFICE = "crew_office"
ROOM_KINDS = (KIND_SHOW, KIND_HEADLINER, KIND_GREEN, KIND_WARDROBE, KIND_ARTIST, KIND_STAFF_LOUNGE, KIND_CANTEEN,
              KIND_CHANGING, KIND_FIRST_AID, KIND_SECURITY, KIND_OFFICE)
HWA_KINDS = frozenset((KIND_HEADLINER, KIND_GREEN, KIND_WARDROBE, KIND_ARTIST))  # walnut, wool, leather, coves

# Door plates, Korean over English (screen text upper case; never the middle dot).
SIGNS = {
    KIND_SHOW: ("쇼 컨트롤", "SHOW CONTROL"),
    KIND_HEADLINER: ("헤드라이너 스위트", "HEADLINER SUITE"),
    KIND_GREEN: ("그린룸", "GREEN ROOM"),
    KIND_WARDROBE: ("의상실", "WARDROBE"),
    KIND_ARTIST: ("아티스트 라운지", "ARTIST LOUNGE"),
    KIND_STAFF_LOUNGE: ("직원 휴게실", "STAFF LOUNGE"),
    KIND_CANTEEN: ("구내식당", "CANTEEN"),
    KIND_CHANGING: ("탈의실", "CHANGING ROOM"),
    KIND_FIRST_AID: ("의무실", "FIRST AID"),
    KIND_SECURITY: ("보안실", "SECURITY"),
    KIND_OFFICE: ("크루 사무실", "CREW OFFICE"),
}

LAYOUT_ROOMS = "rooms"  # the layout's list of Room records
R_NAME, R_KIND, R_DOORS, R_H = "name", "kind", "doors", "h"  # Room record fields (contract "Layout records")
D_SIDE, D_S, D_WIDTH = "side", "s", "width"                  # a door's fields
SIDE_UM, SIDE_UP, SIDE_VM, SIDE_VP = "u-", "u+", "v-", "v+"
SIDES = (SIDE_UM, SIDE_UP, SIDE_VM, SIDE_VP)
INWARD = {SIDE_UM: 0, SIDE_UP: 180, SIDE_VM: 90, SIDE_VP: 270}  # frame yaw into the room from each wall
F_FRAME = "frame"      # room_shell's returned frame
F_GLOW = "glow"        # room_shell's returned glow lines
ROLE = "crew_%s"                       # Meta role of a crew piece: house.basement.crew_<piece>.<nnn>
MODEL_FIT, MODEL_WALLS = "Fit", "WallFit"  # the room's child models: floating groups, wall pieces
LIGHT_DOWN, LIGHT_WALK, LIGHT_COVE, LIGHT_PANEL = "HwaDown", "HwaWalkDown", "Cove", "Panel"  # Kit.Light kinds
FACE_DOWN, FACE_UP, FACE_FRONT = "Bottom", "Top", "Front"  # NormalId names a light shines from
KIT_LIGHT_UNUSED = 0                   # a kit light's range, angle and brightness: Kit.Light's own values win

# Palette entries the crew rooms use beyond the kit's FIN roles (contract "The row writer": basement entries only).
PAL = {
    "mirror": "Water",        # Kit.Finish.HwaMirror
    "ceramic": "Ceramic",     # Kit.Finish.Wc and the medical cabinets
    "screen": "PolishedBlack",  # a dark glass screen face
    "linen": "OatmealLinen",  # rugs' fields, lamp shades, coats
    "lacquer": "Lacquer",     # vending fronts' frames
}

# The house's values this module reads (Plan.luau and Kit.Detail, through kit.house(); never retyped).
PLAN_KEYS = ("SEAT_Z", "BAR_SEAT_Z", "COUNTER_Z", "FOOTREST_Z", "CLEAR_AISLE", "CHAIR_W", "CHAIR_DEPTH", "CHAIR_GAP",
             "STOOL_PITCH", "STOOL_HALF", "SEAT_PITCH", "TABLE_TOP_Z", "TABLE_TOP_T", "LOUNGE_TABLE_H",
             "LOUNGE_SOFA_H", "BAR_DEPTH", "BAR_STOOL_SET", "PEDESTAL_W", "RR_STALL_W", "RR_STALL_D", "RR_VANITY_D",
             "RR_WALL")
DETAIL_KEYS = ("SEAT_T", "BACK_T", "CUSHION_T", "SOFA_BACK_T", "SOFA_ARM_W", "SOFA_ARM_H", "BASE_INSET", "MIRROR_T",
               "RUG_T", "RUG_BAND", "STOOL_BACK_H", "CLUB_BACK_H", "RR_STALL_T", "RR_STALL_GAP", "RR_STALL_TOP",
               "WC_W", "WC_D", "WC_CISTERN_D", "WC_CISTERN_H", "WC_SEAT_T", "RR_VANITY_Z", "GLASS_T", "TAP", "TAP_H",
               "PLAQUE_Z")

# ---------------------------------------------------------------- the crew rooms' own sizes (each with why)
SPACE_BEHIND = 2.5     # why: a floating group's back off a bare wall: an avatar's 2 across and a half
ITEM_GAP = 1.0         # why: a stud between neighbouring wall pieces, so each reads on its own and no faces meet
LOUNGE_SEAT_D = 2.6    # why: a lounge seat's depth before its back: a seated R15's thigh and the cushion's front roll
LOW_TABLE_L = 5.0      # why: a low table across a two-seat sofa
LOW_TABLE_D = 2.5      # why: within reach of the seats either side
SEAT_GAP = 2.2         # why: seat front to table edge: an avatar's 2 across and a little slack, the way to each seat
TABLE_INSET = 0.5      # why: a table's plinth or pedestal set back under its top
DINING_TABLE_D = 3.5   # why: two places face to face across a staff table
PLATE_T = 0.2          # why: a stool's or office chair's foot plate
LAMP_H, LAMP_SHADE_H, LAMP_SHADE_D, LAMP_BASE = 6.0, 1.2, 1.4, 1.0  # why: a floor lamp's shade over a seated head
DESK_L, DESK_D = 6.0, 2.5  # why: a console or office position: two monitors side by side and elbow room
DESK_GAP = 1.0         # why: between neighbouring desks, room for the floor box and cable drops
PANEL_T = 0.3          # why: a desk's end and modesty panels
MONITOR_W, MONITOR_H, MONITOR_T = 2.2, 1.4, 0.2  # why: a 27-inch class monitor at 0.3 m a stud
MONITOR_LIFT = 0.6     # why: a monitor's foot to its screen's bottom edge
CONSOLE_H = 0.6        # why: a console's sloped control surface at its back edge, under a seated sightline
CTRL_L = 7.0           # why: the lighting and the sound desks: a position and a bit, faders for two operators
FADERS = 12            # why: a fader bank's channels read as a desk at a glance
SCREEN_D = 0.6         # why: a screen's frame depth off the wall
SCREEN_W = 6.0         # why: one screen of the wall: three to four across a 40-stud room
SCREEN_BEZEL = 0.3     # why: the black frame round each dark glass face
CLOCK_W, CLOCK_H, CLOCK_D = 4.0, 1.4, 0.4  # why: the show clock beside the screens, legible across the room
CLOCK_DIGITS = 4       # why: hours and minutes
RACK_W, RACK_D, RACK_H = 2.0, 2.0, 7.5   # why: a 19-inch equipment rack, 600 mm deep, at 0.3 m a stud
RACK_LEDS = 4          # why: status rows down a rack's door
PLATFORM_BACK = 2.0    # why: the console tier runs this far behind its chairs, so a chair never rolls off its edge
FLOOR_BOX = 1.0        # why: a cable floor box's lid, flush under each desk
TIER_GAP = 3.5         # why: the walkway between the front consoles' chairs and the tier, a control room's row pitch
LOCKER_W, LOCKER_D, LOCKER_H = 1.5, 1.8, 7.0  # why: a full-height locker at 0.3 m a stud
LOCKER_GAP = 2.5       # why: a locker's open door and the avatar in front of it, before the bench
BENCH_D = 2.0          # why: a changing bench's depth
BENCH_END = 1.0        # why: a bench stops short of its locker row at both ends
BENCH_L = 8.0          # why: a free-standing bench of two seat pitches
FRIDGE_W, FRIDGE_D, FRIDGE_H = 3.0, 2.5, 7.0  # why: a glass-fronted drinks fridge
VEND_W, VEND_D, VEND_H = 3.5, 3.0, 7.0        # why: a vending fridge
COAT_RAIL_L, COAT_RAIL_D, COAT_RAIL_H = 6.0, 2.0, 6.0  # why: a coat rail: coats over an avatar's shoulder
COAT_PITCH, COAT_T, COAT_L = 1.0, 0.4, 3.0    # why: coats on the rail, each a hanging length under it
POST = 0.3             # why: rail posts, uprights and feet
DECKS_L, DECKS_D = 6.0, 2.5  # why: a practice table for two decks and a mixer
CDJ_W, CDJ_D, CDJ_H = 1.3, 1.5, 0.3  # why: a deck at 0.3 m a stud
MIXER_W, MIXER_H = 1.1, 0.25  # why: a two-channel club mixer between the decks, a little lower than them
PLATTER_D = 0.9        # why: a deck's jog wheel, two thirds of its width
CUP_D = 0.45           # why: a headphone ear cup
PULL_L = 2.0           # why: a fridge or cabinet door's pull bar, centred at counter height
SHOWER_HEAD_OVER = 1.0  # why: a shower head a stud over a standing avatar's head
MIRROR_H = 4.0         # why: a mirror from counter to over a standing head
MIRROR_GAP = 0.5       # why: a mirror's foot over the counter it hangs above
MAKEUP_PITCH = 4.0     # why: one makeup place per mirror, a seat pitch apart
MAKEUP_MIRROR_W = 2.8  # why: a makeup mirror between its two bulb strips
FULL_MIRROR_W = 3.0    # why: a full-length mirror
SHELF_D, SHELF_H, SHELF_BOARDS = 1.2, 7.5, 5  # why: a wall of office shelving
BINDER_W = 0.4         # why: a file binder's spine
CABINET_W, CABINET_D, CABINET_H = 3.0, 2.0, 7.0  # why: a medical cabinet
SINK_L = 4.0           # why: a sink counter with one basin
BASIN = 1.6            # why: a basin's top
KEY_CAB_W, KEY_CAB_H, KEY_CAB_D, KEY_CAB_Z = 3.0, 3.0, 0.6, 3.5  # why: a key cabinet at chest height
MON_WALL_W = 3.5       # why: one security screen on the wall
SERVERY_MAX = 16.0     # why: a servery counter: four stations
SNEEZE_H = 1.5         # why: a sneeze guard's glass over the servery's top
WELL_W = 2.5           # why: one heated well per station
COUCH_L, COUCH_W = 7.0, 2.6  # why: an examination couch at 0.3 m a stud
PLAN_TABLE_L, PLAN_TABLE_D = 8.0, 5.0  # why: a plan table for an unrolled drawing
WC_L, WC_DEPTH = 12.0, 9.0  # why: the suite's WC: an 8 door in its partition, the WC and basin clear of the leaf
REQUIRED, FILL = "required", "fill"  # a group slot's mode (_recipe)
FILL_MAX = 12          # why: a fill slot's most groups, more than any crew room holds at CLEAR_AISLE
CENTRE_TRIES = (1.0, 0.75, 0.5, 0.25)  # why: how far toward the room's middle the groups try to move, as fractions
BLOCK_WC = "wc"        # the headliner's WC, the one corner block
RACKS = "racks"
SCREENS = "screens"    # the screen wall's piece name
BESIDE_SCREENS = frozenset((SCREENS, RACKS))  # the pieces the screen wall's side takes: its racks flank the screens
DOWN_PITCH = 8.0       # why: one downlight per this run of seats, half the HWA ceiling's tile
FLOOR_BOX_T = 0.05     # why: a floor box's lid proud of the tiles
DODGE_TOL = 1e-6       # why: float noise; a point closer than this to a glow line sits on it
PROUD = 0.5            # why: room in a wall piece's band for what stands proud of its front (glass, glow, pulls)


def rooms_of(layout):
    return layout[LAYOUT_ROOMS]


def _house(kit):
    """kit.house(), which carries every house value this module reads (PLAN_KEYS, DETAIL_KEYS); a missing one is a
    kit fault, raised."""
    h = kit.house()
    missing = [n for n in PLAN_KEYS + DETAIL_KEYS if n not in h]
    if missing:
        raise KeyError("seoul_below_crew: kit.house() lacks %s" % ", ".join(missing))
    return h


def _fin(kit, key):
    return kit.FIN[key] if key in kit.FIN else SR.FINISH_PALETTE + PAL[key]


# ---------------------------------------------------------------- geometry
def _dir(angle):
    """A unit (u, v) at a multiple of 90 degrees, exact."""
    a = math.radians(angle)
    return (round(math.cos(a)), round(math.sin(a)))


class Sub:
    """A piece's frame in the room: origin (u, v), facing `face` (a multiple of 90, frame yaw), its local a to the
    right of the facing and b along it, standing on z (room heights)."""

    def __init__(self, u, v, face, z=0.0):
        self.u, self.v, self.face, self.z = u, v, face % 360, z
        self.fu, self.fv = _dir(self.face)
        self.ru, self.rv = _dir(self.face - 90)

    def at(self, a, b):
        return (self.u + a * self.ru + b * self.fu, self.v + a * self.rv + b * self.fv)

    def sub(self, a, b, dface=0, dz=0.0):
        u, v = self.at(a, b)
        return Sub(u, v, self.face + dface, self.z + dz)

    def rect(self, a0, b0, a1, b1):
        (u0, v0), (u1, v1) = self.at(a0, b0), self.at(a1, b1)
        return (min(u0, u1), min(v0, v1), max(u0, u1), max(v0, v1))


def _hit(r, q):
    return r[0] < q[2] - 1e-6 and q[0] < r[2] - 1e-6 and r[1] < q[3] - 1e-6 and q[1] < r[3] - 1e-6


def _grow(r, d):
    return (r[0] - d, r[1] - d, r[2] + d, r[3] + d)


class Fit:
    """One room's writer context: the kit, the frame, the house values, the room's models and its id counters."""

    def __init__(self, w, kit, H, room, ids):
        self.w, self.kit, self.H, self.room, self.ids = w, kit, H, room, ids
        self.name, self.kind, self.h = room[R_NAME], room[R_KIND], room[R_H]
        self.f = None
        self.glow = []  # the shell's glow lines (room-local), which the downlights keep clear of
        self.top = self.h - H["COVE_DROP"] - H["RECESS"]  # why: tall pieces stop under the coves and the services

    def fin(self, key):
        return _fin(self.kit, key)

    def meta(self, piece):
        role = ROLE % piece
        self.ids[role] = self.ids.get(role, 0) + 1
        return self.kit.meta(self.w, role, self.ids[role], piece, self.name)

    def bx(self, s, a0, b0, a1, b1, z0, z1, fin, m, model, flags=""):
        """A box over a0..a1 by b0..b1 in s's frame, z0..z1 over s's floor."""
        u, v = s.at((a0 + a1) / 2, (b0 + b1) / 2)
        return self.f.box(self.w, u, v, s.z + z0, a1 - a0, b1 - b0, z1 - z0, finish=self.fin(fin), model=model,
                          flags=flags, meta=m, yaw=s.face - 90)

    def wedge(self, s, a0, b0, a1, b1, z0, z1, fin, m, model, flags="", high_front=False):
        """A wedge over the rect, its full height at -b (at +b when high_front), sloping to the other edge."""
        u, v = s.at((a0 + a1) / 2, (b0 + b1) / 2)
        return self.f.wedge(self.w, u, v, s.z + z0, a1 - a0, b1 - b0, z1 - z0, finish=self.fin(fin), model=model,
                            flags=flags, meta=m, yaw=s.face - 90 + (180 if high_front else 0))

    def rail(self, s, a0, a1, b, z, d, fin, m, model, flags=""):
        """A horizontal cylinder d across along a from a0 to a1, its axis at (b, z)."""
        u, v = s.at((a0 + a1) / 2, b)
        return self.f.cyl(self.w, u, v, s.z + z - d / 2, a1 - a0, d, d, finish=self.fin(fin), model=model,
                          flags=flags, meta=m, yaw=s.face - 90)

    def post(self, s, a, b, z0, z1, d, fin, m, model, flags=""):
        u, v = s.at(a, b)
        return self.f.vcyl(self.w, u, v, s.z + z0, s.z + z1, d, finish=self.fin(fin), model=model, flags=flags,
                           meta=m)

    def light(self, part, kind, face):
        self.w.light(part, SR.LIGHT_KIT + kind, face, KIT_LIGHT_UNUSED, KIT_LIGHT_UNUSED, KIT_LIGHT_UNUSED, "")

    def dodge(self, p, reach):
        """p, or p moved square off the nearest glow line it is too near to, so a fitting `reach` across its centre
        keeps the kit's clearance (kit.clear_of_lines); None when no such point is clear of every line."""
        if self.kit.clear_of_lines(p, self.glow, reach):
            return p
        need = reach + self.H["GLOW_CLEAR"] + DODGE_TOL  # just past the clearance, so float noise can't fall short
        u0, v0, u1, v1 = min(self.glow, key=lambda seg: self.kit.seg_dist(p, seg))
        du, dv = u1 - u0, v1 - v0
        n = math.hypot(du, dv)
        k = max(0.0, min(1.0, ((p[0] - u0) * du + (p[1] - v0) * dv) / (n * n)))
        cu, cv = u0 + k * du, v0 + k * dv
        off = math.hypot(p[0] - cu, p[1] - cv)
        nu, nv = ((p[0] - cu) / off, (p[1] - cv) / off) if off > DODGE_TOL else (-dv / n, du / n)
        q = (cu + nu * need, cv + nv * need)
        return q if self.kit.clear_of_lines(q, self.glow, reach) else None

    def downlight(self, s, a, b, model, kind=LIGHT_DOWN):
        """A hidden downlight under the ceiling over (a, b): a Hood trim ring DOWNLIGHT square, a Glow lens under it."""
        H = self.H
        m = self.meta("downlight")
        u, v = s.at(a, b)
        p = self.dodge((u, v), H["DOWNLIGHT"] / 2)
        if p is None:
            print("seoul_below_crew: WARN %s: a downlight at (%.1f, %.1f) finds no room clear of the glow lines; "
                  "left out" % (self.name, u, v))
            return None
        u, v = p
        sq = Sub(u, v, 0)
        dl, dh = H["DOWNLIGHT"], H["DOWNLIGHT_H"]
        dh += H["COPLANAR_SET"]  # why: its face never coplanar with the shell's glow channels (DOWNLIGHT_H deep)
        self.bx(sq, -dl / 2, -dl / 2, dl / 2, dl / 2, self.h - dh, self.h, "hood", m, model, SR.FLAG_DECOR)
        r = dl / 2 - H["DOWNLIGHT_RING"]
        lens = self.bx(sq, -r, -r, r, r, self.h - dh - H["DIFFUSER_T"], self.h - dh, "glow", m, model,
                       SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
        self.light(lens, kind, FACE_DOWN)
        return lens


# ---------------------------------------------------------------- pieces (each in its own Sub, b its front)
def chair(fx, s, model, seat="seat", frame="wood", back_top=None, office=False):
    """A chair CHAIR_W by CHAIR_DEPTH facing +b: a back, a base (or an office chair's plate and post) and the Seat."""
    H = fx.H
    W, D, bt, st, bi, sz = H["CHAIR_W"], H["CHAIR_DEPTH"], H["BACK_T"], H["SEAT_T"], H["BASE_INSET"], H["SEAT_Z"]
    top = H["CLUB_BACK_H"] if back_top is None else back_top
    m = fx.meta("chair")
    if office:
        p = H["PEDESTAL_W"] / 2
        fx.bx(s, -W / 2 + bi, -D / 2 + bi, W / 2 - bi, D / 2 - bi, 0, PLATE_T, "hood", m, model)
        fx.bx(s, -p / 2, -p / 2, p / 2, p / 2, PLATE_T, sz - st, "steel", m, model)
        fx.bx(s, -W / 2, -D / 2, W / 2, -D / 2 + bt, sz - st, top, frame, m, model)
    else:
        fx.bx(s, -W / 2, -D / 2, W / 2, -D / 2 + bt, 0, top, frame, m, model)
        fx.bx(s, -W / 2 + bi, -D / 2 + bt, W / 2 - bi, D / 2 - bi, 0, sz - st, frame, m, model)
    return fx.bx(s, -W / 2, -D / 2 + bt, W / 2, D / 2, sz - st, sz, seat, m, model, SR.FLAG_SEAT)


def stool(fx, s, model, z_seat, seat="seat", back=True):
    """A square stool STOOL_HALF each way facing +b: a foot plate, a post, the Seat and a low back."""
    H = fx.H
    hf, st, bi, p = H["STOOL_HALF"], H["SEAT_T"], H["BASE_INSET"], H["PEDESTAL_W"] / 2
    m = fx.meta("stool")
    fx.bx(s, -hf + bi, -hf + bi, hf - bi, hf - bi, 0, PLATE_T, "trim", m, model)
    fx.bx(s, -p / 2, -p / 2, p / 2, p / 2, PLATE_T, z_seat - st, "hood", m, model)
    seat_part = fx.bx(s, -hf, -hf, hf, hf, z_seat - st, z_seat, seat, m, model, SR.FLAG_SEAT)
    if back:
        fx.bx(s, -hf, -hf, hf, -hf + H["BACK_T"], z_seat, z_seat + H["STOOL_BACK_H"], "wood", m, model)
    return seat_part


def sofa(fx, s, model, n, seat_w, up="seat", back_h=None):
    """A sofa (or with n 1, an armchair) facing +b, centred on s: a back, two arms, a walnut plinth, n Seats, brass
    piping on the back's top (Fitout.sofa and seatBlock's shape). Returns (length, depth)."""
    H = fx.H
    arm, sbt, ct, bi = H["SOFA_ARM_W"], H["SOFA_BACK_T"], H["CUSHION_T"], H["BASE_INSET"]
    L, D = n * seat_w + 2 * arm, sbt + LOUNGE_SEAT_D
    bh = H["LOUNGE_SOFA_H"] if back_h is None else back_h
    m = fx.meta("sofa" if n > 1 else "armchair")
    b0, b1 = -D / 2, D / 2
    fx.bx(s, -L / 2, b0, L / 2, b0 + sbt, 0, bh, up, m, model)
    fx.bx(s, -L / 2, b0 + sbt, -L / 2 + arm, b1, 0, H["SOFA_ARM_H"], up, m, model)
    fx.bx(s, L / 2 - arm, b0 + sbt, L / 2, b1, 0, H["SOFA_ARM_H"], up, m, model)
    fx.bx(s, -L / 2 + arm, b0 + sbt, L / 2 - arm, b1 - bi, 0, H["SEAT_Z"] - ct, "wood", m, model)
    for i in range(n):
        a0 = -L / 2 + arm + i * seat_w
        fx.bx(s, a0, b0 + sbt, a0 + seat_w, b1, H["SEAT_Z"] - ct, H["SEAT_Z"], up, m, model, SR.FLAG_SEAT)
    fx.bx(s, -L / 2, b0, L / 2, b0 + sbt, bh, bh + H["BRASS_LINE_D"], "trim", m, model, SR.FLAG_DECOR)
    return L, D


def low_table(fx, s, model, l, d):
    """A low table: a BlackStone top on a walnut plinth."""
    H = fx.H
    m = fx.meta("lowtable")
    z1 = H["LOUNGE_TABLE_H"]
    fx.bx(s, -l / 2, -d / 2, l / 2, d / 2, z1 - H["TABLE_TOP_T"], z1, "floor", m, model)
    fx.bx(s, -l / 2 + TABLE_INSET, -d / 2 + TABLE_INSET, l / 2 - TABLE_INSET, d / 2 - TABLE_INSET, 0,
          z1 - H["TABLE_TOP_T"], "wood", m, model)


def table(fx, s, model, l, d, top="oak", z1=None):
    """A table l by d, its top at TABLE_TOP_Z + TABLE_TOP_T (or z1), on two pedestals with feet across it."""
    H = fx.H
    m = fx.meta("table")
    tt = H["TABLE_TOP_T"]
    zt = H["TABLE_TOP_Z"] + tt if z1 is None else z1
    fx.bx(s, -l / 2, -d / 2, l / 2, d / 2, zt - tt, zt, top, m, model)
    p = H["PEDESTAL_W"] / 2
    for k in (-1, 1):
        a = k * (l / 2 - TABLE_INSET - p)
        fx.bx(s, a - p, -d / 2 + TABLE_INSET, a + p, d / 2 - TABLE_INSET, 0, PLATE_T, "hood", m, model)
        fx.bx(s, a - p / 2, -p / 2, a + p / 2, p / 2, PLATE_T, zt - tt, "hood", m, model)


def rug(fx, s, model, a0, b0, a1, b1):
    """A rug (decor, walkable): an oatmeal border round a charcoal wool field."""
    H = fx.H
    m = fx.meta("rug")
    t, band = H["RUG_T"], H["RUG_BAND"]
    fx.bx(s, a0, b0, a1, b1, 0, t, "linen", m, model, SR.FLAG_DECOR)
    fx.bx(s, a0 + band, b0 + band, a1 - band, b1 - band, t, 2 * t, "seat", m, model, SR.FLAG_DECOR)


def lamp(fx, s, model):
    m = fx.meta("lamp")
    hb = LAMP_BASE / 2
    fx.bx(s, -hb, -hb, hb, hb, 0, PLATE_T, "trim", m, model)
    fx.post(s, 0, 0, PLATE_T, LAMP_H - LAMP_SHADE_H, fx.H["ROD"], "trim", m, model)
    fx.post(s, 0, 0, LAMP_H - LAMP_SHADE_H, LAMP_H, LAMP_SHADE_D, "linen", m, model)


def desk(fx, s, model, l, d, top="wood", body="wood"):
    """A desk facing +b (its user at +b): top, two end panels and a modesty panel at -b. Returns the top's z."""
    H = fx.H
    m = fx.meta("desk")
    tt = H["TABLE_TOP_T"]
    z1 = H["TABLE_TOP_Z"] + tt
    fx.bx(s, -l / 2, -d / 2, l / 2, d / 2, z1 - tt, z1, top, m, model)
    for k in (-1, 1):
        fx.bx(s, min(k * l / 2, k * (l / 2 - PANEL_T)), -d / 2, max(k * l / 2, k * (l / 2 - PANEL_T)), d / 2, 0,
              z1 - tt, body, m, model)
    fx.bx(s, -l / 2 + PANEL_T, -d / 2, l / 2 - PANEL_T, -d / 2 + PANEL_T, H["SEAT_Z"], z1 - tt, body, m, model)
    return z1


def monitor(fx, s, model, z0):
    """A monitor standing at z0 facing +b: foot, neck, a Black body and a dark glass face (decor)."""
    H = fx.H
    m = fx.meta("monitor")
    fx.bx(s, -MONITOR_W / 4, -MONITOR_T * 2, MONITOR_W / 4, MONITOR_T * 2, z0, z0 + PLATE_T / 2, "hood", m, model)
    fx.bx(s, -POST / 2, -MONITOR_T * 2, POST / 2, -MONITOR_T, z0 + PLATE_T / 2, z0 + MONITOR_LIFT + MONITOR_H / 2,
          "hood", m, model)
    z = z0 + MONITOR_LIFT
    fx.bx(s, -MONITOR_W / 2, -MONITOR_T, MONITOR_W / 2, 0, z, z + MONITOR_H, "black", m, model)
    bz = SCREEN_BEZEL / 2
    fx.bx(s, -MONITOR_W / 2 + bz, 0, MONITOR_W / 2 - bz, H["DIFFUSER_T"], z + bz, z + MONITOR_H - bz, "screen", m,
          model, SR.FLAG_DECOR)


# ---------------------------------------------------------------- floating groups (s at the group's centre, +b open)
class Group:
    """A floating group's footprint (gw along a, gd along b) and its builder fn(fx, s, model)."""

    def __init__(self, name, gw, gd, fn, turn=True):
        self.name, self.gw, self.gd, self.fn, self.turn = name, gw, gd, fn, turn


def lounge_group(H, n, arms, with_lamp=True):
    """A sofa of n seats facing +b across a low table, `arms` (0 or 2) armchairs at the table's ends facing in, a rug
    under the seats' fronts and (with_lamp) a floor lamp by the sofa's end."""
    arm = H["SOFA_ARM_W"]
    sl, sd = n * H["SEAT_PITCH"] + 2 * arm, H["SOFA_BACK_T"] + LOUNGE_SEAT_D
    aw, ad = H["CHAIR_W"] + 2 * arm, sd
    tl = max(LOW_TABLE_L, (n - 1) * H["SEAT_PITCH"])
    bs = -(LOW_TABLE_D / 2 + SEAT_GAP + sd / 2)
    ax = tl / 2 + SEAT_GAP + ad / 2
    half = max(sl / 2 + (LAMP_BASE + ITEM_GAP if with_lamp else 0), ax + ad / 2 if arms else 0)
    front = aw / 2 if arms else LOW_TABLE_D / 2
    gd = front - (bs - sd / 2)
    b_mid = (front + bs - sd / 2) / 2

    def fn(fx, s, model):
        c = s.sub(0, -b_mid)  # the table's centre
        low_table(fx, c, model, tl, LOW_TABLE_D)
        sofa(fx, c.sub(0, bs), model, n, H["SEAT_PITCH"])
        if arms:
            for k in (-1, 1):
                sofa(fx, c.sub(k * ax, 0, 90 if k > 0 else -90), model, 1, H["CHAIR_W"], "leather", H["CLUB_BACK_H"])
        ra = ax if arms else sl / 2
        rug(fx, c, model, -ra, bs, ra, front)
        if with_lamp:
            lamp(fx, c.sub(sl / 2 + ITEM_GAP / 2 + LAMP_BASE / 2, bs - sd / 2 + LAMP_BASE / 2), model)
        fx.downlight(c, 0, 0, model)
        if n > 2:
            fx.downlight(c, 0, bs, model)

    return Group("lounge%d_%d%s" % (n, arms, "" if with_lamp else "c"), 2 * half, gd, fn)


def dining_group(H, k, top="oak"):
    """A table with k chairs a side facing it across its long sides."""
    cw, cg, cd = H["CHAIR_W"], H["CHAIR_GAP"], H["CHAIR_DEPTH"]
    tl = k * cw + (k + 1) * cg
    gd = DINING_TABLE_D + 2 * (cg + cd)

    def fn(fx, s, model):
        table(fx, s, model, tl, DINING_TABLE_D, top)
        for side in (-1, 1):
            for i in range(k):
                a = -tl / 2 + cg + cw / 2 + i * (cw + cg)
                b = side * (DINING_TABLE_D / 2 + cg + cd / 2)
                chair(fx, s.sub(a, b, 0 if side < 0 else 180), model, back_top=H["SEAT_Z"] + H["STOOL_BACK_H"] * 2)
        fx.downlight(s, 0, 0, model)

    return Group("dining%d" % k, tl, gd, fn)


def changing_group(H, n):
    """A double-sided row of n lockers a side, back to back along a, with a bench on each side facing it."""
    gd = 2 * (LOCKER_D + LOCKER_GAP + BENCH_D)
    gw = n * LOCKER_W

    def fn(fx, s, model):
        for side in (-1, 1):
            row = s.sub(0, side * LOCKER_D / 2, 0 if side > 0 else 180)
            lockers(fx, row.sub(0, -LOCKER_D / 2), model, gw, "wood")
            bench = s.sub(0, side * (LOCKER_D + LOCKER_GAP + BENCH_D / 2), 180 if side > 0 else 0)
            _bench(fx, bench, model, gw - 2 * BENCH_END)
            fx.downlight(s, 0, side * (LOCKER_D + LOCKER_GAP), model)

    return Group("changing%d" % n, gw, gd, fn)


def bench_group(H, double):
    """A free-standing changing bench BENCH_L long (two back to back when double) between locker rows."""
    gd = BENCH_D * (2 if double else 1)

    def fn(fx, s, model):
        if double:
            for k in (-1, 1):
                _bench(fx, s.sub(0, k * BENCH_D / 2, 0 if k > 0 else 180), model, BENCH_L)
        else:
            _bench(fx, s, model, BENCH_L)
        fx.downlight(s, 0, 0, model)

    return Group("bench%d" % (2 if double else 1), BENCH_L, gd, fn)


def _bench(fx, s, model, l):
    """A backless bench l long facing +b: a walnut plinth and Seats SEAT_PITCH long."""
    H = fx.H
    m = fx.meta("bench")
    n = max(1, int(l // H["SEAT_PITCH"]))
    sz, ct, bi = H["SEAT_Z"], H["CUSHION_T"], H["BASE_INSET"]
    fx.bx(s, -l / 2 + bi, -BENCH_D / 2 + bi, l / 2 - bi, BENCH_D / 2 - bi, 0, sz - ct, "wood", m, model)
    for i in range(n):
        a0 = -l / 2 + i * l / n
        fx.bx(s, a0, -BENCH_D / 2, a0 + l / n, BENCH_D / 2, sz - ct, sz, "seat", m, model, SR.FLAG_SEAT)


def tiers_group(H, n):
    """The show control's tiered consoles, facing the screens at +b: a row of n console desks (two monitors each,
    office chairs), a TIER_GAP walkway, then a tier one riser up holding the lighting desk and the sound desk (faders,
    two operators each) and the producer's glazed booth at its end (glass on its front and both sides in Black
    mullions, open at the back onto the tier's walkway; a console, its chair)."""
    pitch = DESK_L + DESK_GAP
    zone = H["CHAIR_GAP"] + H["CHAIR_DEPTH"]
    mu = H["MULLION"]
    row1 = n * pitch - DESK_GAP
    ctrl = 2 * CTRL_L + DESK_GAP
    booth = DESK_L + 2 * DESK_GAP + 2 * mu
    row2 = ctrl + DESK_GAP + booth
    gw = max(row1, row2)
    r1, r2 = DESK_D + zone, DESK_D + zone + PLATFORM_BACK
    gd = r1 + TIER_GAP + r2

    def fn(fx, s, model):
        for i in range(n):
            a = -row1 / 2 + DESK_L / 2 + i * pitch
            _console(fx, s.sub(a, gd / 2 - DESK_D / 2), model, DESK_L, 2)
            chair(fx, s.sub(a, gd / 2 - r1 + H["CHAIR_DEPTH"] / 2), model, office=True)
            if i % 2 == 0:
                fx.downlight(s, a + pitch / 2 if i + 1 < n else a, gd / 2 - DESK_D, model)
        p = s.sub(0, -gd / 2 + r2 / 2)
        _platform(fx, p, model, gw, r2)
        top = p.sub(0, 0, 0, H["STAIR_RISER"])
        x0 = -row2 / 2
        for k in range(2):
            a = x0 + CTRL_L / 2 + k * (CTRL_L + DESK_GAP)
            _console(fx, top.sub(a, r2 / 2 - DESK_D / 2), model, CTRL_L, 2, faders=FADERS)
            for j in (-1, 1):
                chair(fx, top.sub(a + j * CTRL_L / 4, r2 / 2 - DESK_D - zone + H["CHAIR_DEPTH"] / 2), model,
                      office=True)
            fx.downlight(top, a, r2 / 2 - DESK_D, model)
        _glazed_booth(fx, top, model, x0 + ctrl + DESK_GAP, booth, r2)

    return Group("tiers%d" % n, gw, gd, fn, turn=False)


def _glazed_booth(fx, s, model, a0, bw, depth):
    """The producer's booth on the tier from a0, bw wide, filling the tier's depth less its back walkway: glass
    panes (GLASS_T) on the front and both sides between Black mullions, to under the ceiling services; a console
    behind the front glass facing the screens and its chair; a downlight."""
    H = fx.H
    mu, gt = H["MULLION"], H["GLASS_T"]
    top = fx.h - s.z - H["RECESS"] * 3  # why: under the ceiling services' deepest piece, a shadow gap at the lining
    m = fx.meta("booth")
    a1, bf, bb = a0 + bw, depth / 2, -depth / 2 + PLATFORM_BACK
    for a in (a0, a1 - mu):
        for b in (bf - mu, bb):
            fx.bx(s, a, b, a + mu, b + mu, 0, top, "black", m, model)
        fx.bx(s, a + (mu - gt) / 2, bb + mu, a + (mu + gt) / 2, bf - mu, 0, top, "glass", m, model)
    fx.bx(s, a0 + mu, bf - (mu + gt) / 2, a1 - mu, bf - (mu - gt) / 2, 0, top, "glass", m, model)
    ac = (a0 + a1) / 2
    _console(fx, s.sub(ac, bf - mu - DESK_GAP / 2 - DESK_D / 2), model, DESK_L, 2)
    chair(fx, s.sub(ac, bf - mu - DESK_GAP / 2 - DESK_D - H["CHAIR_GAP"] - H["CHAIR_DEPTH"] / 2), model,
          office=True)
    fx.downlight(s, ac, (bf + bb) / 2, model)


def _platform(fx, s, model, gw, gd):
    """A tier one riser high over the group's footprint, a glow nosing along its front and back edges."""
    H = fx.H
    m = fx.meta("tier")
    r = H["STAIR_RISER"]
    fx.bx(s, -gw / 2, -gd / 2, gw / 2, gd / 2, 0, r, "floor", m, model)
    for k in (-1, 1):
        b = k * (gd / 2 + H["DIFFUSER_T"] / 2)
        fx.bx(s, -gw / 2, b - H["DIFFUSER_T"] / 2, gw / 2, b + H["DIFFUSER_T"] / 2, r - H["GLOW_W"], r, "glow", m,
              model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)


def _console(fx, s, model, l, monitors, faders=0):
    """A console desk centred on s, its operator at -b: the desk (modesty panel toward +b), a sloped control surface
    rising to +b, an LED line before it, monitors at its far edge, a floor box under it; `faders` caps in a bank."""
    H = fx.H
    ds = s.sub(0, 0, 180)  # the desk's own frame faces its operator
    z1 = desk(fx, ds, model, l, DESK_D, "black", "black")
    m = fx.meta("console")
    far = DESK_D / 2
    mon_b = far - MONITOR_T * 2
    fx.wedge(s, -l / 2 + PANEL_T, -far + PANEL_T, l / 2 - PANEL_T, mon_b - MONITOR_T * 3, z1, z1 + CONSOLE_H, "hood",
             m, model, high_front=True)
    fx.bx(s, -l / 2 + PANEL_T, -far, l / 2 - PANEL_T, -far + PANEL_T, z1, z1 + H["DIFFUSER_T"], "led", m, model,
          SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
    for i in range(monitors):
        a = -l / 2 + (i + 0.5) * l / monitors
        monitor(fx, s.sub(a, mon_b, 180), model, z1)
    for i in range(faders):
        a = -l / 2 + PANEL_T + (i + 0.5) * (l - 2 * PANEL_T) / faders
        fx.bx(s, a - H["RECESS"], -far + PANEL_T * 2, a + H["RECESS"], -far + PANEL_T * 3, z1 + CONSOLE_H / 3,
              z1 + CONSOLE_H / 3 + H["RECESS"], "led", m, model, SR.FLAG_DECOR)
    fx.bx(s, -FLOOR_BOX / 2, -FLOOR_BOX / 2, FLOOR_BOX / 2, FLOOR_BOX / 2, 0, FLOOR_BOX_T, "steel", m, model,
          SR.FLAG_DECOR)


def office_group(H, n):
    """n pairs of desks face to face, each with its chair and a monitor."""
    zone = H["CHAIR_GAP"] + H["CHAIR_DEPTH"]
    pitch = DESK_L + DESK_GAP
    gw = n * pitch - DESK_GAP
    gd = 2 * (DESK_D + zone)

    def fn(fx, s, model):
        for i in range(n):
            a = -gw / 2 + DESK_L / 2 + i * pitch
            for k in (-1, 1):
                side = s.sub(a, k * (DESK_D / 2), 0 if k > 0 else 180)
                z1 = desk(fx, side, model, DESK_L, DESK_D)
                monitor(fx, side.sub(0, -DESK_D / 2 + MONITOR_T * 3), model, z1)
                chair(fx, side.sub(0, DESK_D / 2 + zone - H["CHAIR_DEPTH"] / 2, 180), model, office=True)
            fx.downlight(s, a, 0, model)

    return Group("office%d" % n, gw, gd, fn)


def security_item(H, places):
    """The security desk against its monitor wall: `places` positions DESK_L each, a monitor per half position on
    the desk, an office chair each facing the wall, and the wall of screens (Panel lights) above."""
    zone = H["CHAIR_GAP"] + H["CHAIR_DEPTH"]
    l = places * DESK_L
    wall = screens_item(H, l, H["AVATAR_H"], MON_WALL_W, 2)

    def fn(fx, s, model):
        wall.fn(fx, s, model)
        d = s.sub(0, DESK_D / 2)
        z1 = desk(fx, d, model, l, DESK_D, "floor")
        n = 2 * places
        for i in range(n):
            monitor(fx, d.sub(-l / 2 + (i + 0.5) * l / n, -DESK_D / 2 + MONITOR_T * 3), model, z1)
        for i in range(places):
            chair(fx, s.sub(-l / 2 + (i + 0.5) * DESK_L, DESK_D + zone - H["CHAIR_DEPTH"] / 2, 180), model,
                  office=True)
        fx.downlight(s, 0, DESK_D + zone / 2, model)

    return WallItem(SCREENS, l, DESK_D + zone, fn)


def couch_group(H, with_stool=True):
    """The examination couch, with a stool beside its head end (with_stool)."""
    gw = COUCH_L + (ITEM_GAP + 2 * H["STOOL_HALF"] if with_stool else 0)

    def fn(fx, s, model):
        c = s.sub(-gw / 2 + COUCH_L / 2, 0)
        m = fx.meta("couch")
        zs, ct, bi = H["BAR_SEAT_Z"], H["CUSHION_T"], H["BASE_INSET"]
        fx.bx(c, -COUCH_L / 2 + bi, -COUCH_W / 2 + bi, COUCH_L / 2 - bi, COUCH_W / 2 - bi, 0, zs - ct, "steel", m,
              model)
        cw = H["CHAIR_W"]
        fx.bx(c, -COUCH_L / 2, -COUCH_W / 2, -cw / 2, COUCH_W / 2, zs - ct, zs, "leather", m, model)
        fx.bx(c, -cw / 2, -COUCH_W / 2, cw / 2, COUCH_W / 2, zs - ct, zs, "leather", m, model, SR.FLAG_SEAT)
        fx.bx(c, cw / 2, -COUCH_W / 2, COUCH_L / 2, COUCH_W / 2, zs - ct, zs, "leather", m, model)
        fx.wedge(c, -COUCH_L / 2, -COUCH_W / 2, -COUCH_L / 2 + cw, COUCH_W / 2, zs, zs + ct, "linen", m, model,
                 SR.FLAG_DECOR)
        if with_stool:
            stool(fx, s.sub(gw / 2 - H["STOOL_HALF"], 0, 90), model, H["SEAT_Z"], back=False)
        fx.downlight(s, 0, 0, model)

    return Group("couch" if with_stool else "couchonly", gw, COUCH_W, fn)


def plan_table_group(H):
    def fn(fx, s, model):
        table(fx, s, model, PLAN_TABLE_L, PLAN_TABLE_D, "oak", H["COUNTER_Z"])
        m = fx.meta("drawing")
        z = H["COUNTER_Z"]
        fx.bx(s, -PLAN_TABLE_L / 3, -PLAN_TABLE_D / 3, PLAN_TABLE_L / 3, PLAN_TABLE_D / 3, z, z + H["RUG_T"],
              "ceramic", m, model, SR.FLAG_DECOR)
        fx.downlight(s, 0, 0, model, LIGHT_WALK)

    return Group("plantable", PLAN_TABLE_L, PLAN_TABLE_D, fn)


# ---------------------------------------------------------------- wall pieces (s at the piece's middle on the wall
# line, FIT_OFF out from the face; b from 0 at the wall side to `depth` into the room)
class WallItem:
    def __init__(self, name, length, depth, fn):
        self.name, self.length, self.depth, self.fn = name, length, depth, fn
        self.optional = False


def opt(item):
    """A wall piece the room takes only where a wall already in use has room (never opening a bare wall)."""
    item.optional = True
    return item


def lockers(fx, s, model, l, fin="steel"):
    """A run of lockers l long, LOCKER_D deep (b 0 to LOCKER_D): bodies, a brass pull and a grate vent each."""
    H = fx.H
    n = max(1, int(round(l / LOCKER_W)))
    lw = l / n
    top = min(LOCKER_H, fx.top)
    m = fx.meta("lockers")
    for i in range(n):
        a0 = -l / 2 + i * lw
        fx.bx(s, a0, 0, a0 + lw, LOCKER_D, 0, top, fin, m, model)
        fx.bx(s, a0 + lw - 3 * H["RECESS"], LOCKER_D, a0 + lw - 2 * H["RECESS"], LOCKER_D + H["RECESS"],
              H["COUNTER_Z"] - H["BRASS_LINE"], H["COUNTER_Z"] + H["BRASS_LINE"], "trim", m, model, SR.FLAG_DECOR)
        fx.bx(s, a0 + 2 * H["RECESS"], LOCKER_D, a0 + lw - 4 * H["RECESS"], LOCKER_D + H["RECESS"] / 2,
              top - 2 * H["BRASS_LINE"], top - H["BRASS_LINE"], "grate", m, model, SR.FLAG_DECOR)


def bar_item(H, l):
    depth = H["BAR_DEPTH"] + H["BAR_STOOL_SET"] + H["STOOL_HALF"]

    def fn(fx, s, model):
        H = fx.H
        bd, tt, cz = H["BAR_DEPTH"], H["TABLE_TOP_T"], H["COUNTER_Z"]
        over = H["KICK_D"] * 2
        m = fx.meta("bar")
        fx.bx(s, -l / 2, 0, l / 2, bd - over - H["KICK_D"], 0, H["KICK_H"], "hood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd - over, H["KICK_H"], cz - tt, "wood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd, cz - tt, cz, "floor", m, model)
        fx.bx(s, -l / 2, bd - over, l / 2, bd - over + H["BRASS_LINE_D"], cz - tt - 2 * H["BRASS_LINE"],
              cz - tt - H["BRASS_LINE"], "trim", m, model, SR.FLAG_DECOR)
        fx.rail(s, -l / 2, l / 2, bd - over / 2, H["FOOTREST_Z"], H["ROD"], "trim", m, model, SR.FLAG_DECOR)
        _mirror_run(fx, s, model, l, cz + MIRROR_GAP)
        n = max(1, int(l // H["STOOL_PITCH"]))
        for i in range(n):
            a = -l / 2 + (i + 0.5) * l / n
            stool(fx, s.sub(a, bd + H["BAR_STOOL_SET"], 180), model, H["BAR_SEAT_Z"])
        for a in _pitch_points(l, DOWN_PITCH):
            fx.downlight(s, a, bd + H["BAR_STOOL_SET"], model)

    return WallItem("bar", l, depth, fn)


def _pitch_points(l, pitch):
    n = max(1, int(round(l / pitch)))
    return [-l / 2 + (i + 0.5) * l / n for i in range(n)]


def _mirror_run(fx, s, model, l, z0):
    """A mirror (decor, Water) along the wall over a counter, MIRROR_H high under the coves."""
    H = fx.H
    m = fx.meta("mirror")
    z1 = min(z0 + MIRROR_H, fx.top)
    fx.bx(s, -l / 2, 0, l / 2, H["MIRROR_T"], z0, z1, "mirror", m, model, SR.FLAG_DECOR)


def makeup_item(H, l):
    depth = H["RR_VANITY_D"] + H["CHAIR_GAP"] + 2 * H["STOOL_HALF"]

    def fn(fx, s, model):
        H = fx.H
        vd, tt = H["RR_VANITY_D"], H["TABLE_TOP_T"]
        z1 = H["TABLE_TOP_Z"] + tt
        m = fx.meta("makeup")
        fx.bx(s, -l / 2, 0, l / 2, vd - H["KICK_D"], 0, z1 - tt, "wood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, vd, z1 - tt, z1, "floor", m, model)
        n = max(1, int(l // MAKEUP_PITCH))
        mt, gw = H["MIRROR_T"], H["GLOW_W"]
        z0, zt = z1 + MIRROR_GAP, min(z1 + MIRROR_GAP + MIRROR_H, fx.top)
        for i in range(n):
            a = -l / 2 + (i + 0.5) * l / n
            fx.bx(s, a - MAKEUP_MIRROR_W / 2, 0, a + MAKEUP_MIRROR_W / 2, mt, z0, zt, "mirror", m, model,
                  SR.FLAG_DECOR)
            for k in (-1, 1):  # the bulbs: a Glow strip each side, proud of the glass
                c = a + k * (MAKEUP_MIRROR_W / 2 + H["RECESS"] + gw / 2)
                fx.bx(s, c - gw / 2, 0, c + gw / 2, 2 * mt, z0, zt, "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
            stool(fx, s.sub(a, vd + H["CHAIR_GAP"] + H["STOOL_HALF"], 180), model, H["SEAT_Z"])
        for a in _pitch_points(l, DOWN_PITCH):
            fx.downlight(s, a, vd + H["CHAIR_GAP"] + H["STOOL_HALF"], model)

    return WallItem("makeup", l, depth, fn)


def fridge_item(vending=False):
    w_, d_, h_ = (VEND_W, VEND_D, VEND_H) if vending else (FRIDGE_W, FRIDGE_D, FRIDGE_H)

    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("vending" if vending else "fridge")
        top = min(h_, fx.top)
        fx.bx(s, -w_ / 2, 0, w_ / 2, d_, 0, top, "black" if vending else "steel", m, model)
        b = SCREEN_BEZEL
        fx.bx(s, -w_ / 2 + b, d_, w_ / 2 - b, d_ + H["DIFFUSER_T"], H["KICK_H"] + b, top - b, "led" if vending else
              "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
        fx.bx(s, -w_ / 2 + b, d_ + H["DIFFUSER_T"], w_ / 2 - b, d_ + H["DIFFUSER_T"] + H["GLASS_T"], H["KICK_H"] + b,
              top - b, "glass", m, model, SR.FLAG_DECOR)
        fx.bx(s, w_ / 2 - 2 * b, d_ + H["DIFFUSER_T"] + H["GLASS_T"], w_ / 2 - b,
              d_ + H["DIFFUSER_T"] + H["GLASS_T"] + H["RECESS"], H["COUNTER_Z"] - PULL_L / 2,
              H["COUNTER_Z"] + PULL_L / 2, "trim", m,
              model, SR.FLAG_DECOR)

    return WallItem("vending" if vending else "fridge", w_, d_ + PROUD, fn)


def coat_rail_item(l=COAT_RAIL_L):
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("coatrail")
        b = COAT_RAIL_D / 2
        top = min(COAT_RAIL_H, fx.top)
        for k in (-1, 1):
            a = k * (l / 2 - POST / 2)
            fx.bx(s, a - POST / 2, 0, a + POST / 2, COAT_RAIL_D, 0, POST, "trim", m, model)
            fx.bx(s, a - POST / 2, b - POST / 2, a + POST / 2, b + POST / 2, POST, top, "trim", m, model)
        fx.rail(s, -l / 2 + POST, l / 2 - POST, b, top - POST, H["ROD"] / 2, "trim", m, model)
        n = int((l - 4 * POST) // COAT_PITCH)
        tones = ("seat", "leather", "linen")
        for i in range(n):
            a = -l / 2 + 2 * POST + (i + 0.5) * (l - 4 * POST) / n
            fx.bx(s, a - COAT_T / 2, b - COAT_RAIL_D / 2 + POST, a + COAT_T / 2, b + COAT_RAIL_D / 2 - POST,
                  top - POST - H["ROD"] / 4 - COAT_L, top - POST - H["ROD"] / 4, tones[i % len(tones)], m, model,
                  SR.FLAG_DECOR)

    return WallItem("coatrail", l, COAT_RAIL_D, fn)


def decks_item():
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("decks")
        cz, tt = H["COUNTER_Z"], H["TABLE_TOP_T"]
        fx.bx(s, -DECKS_L / 2, 0, DECKS_L / 2, DECKS_D - H["KICK_D"], 0, cz - tt, "black", m, model)
        fx.bx(s, -DECKS_L / 2, 0, DECKS_L / 2, DECKS_D, cz - tt, cz, "floor", m, model)
        bc = DECKS_D / 2
        for k in (-1, 1):  # two decks, each with its platter
            a = k * (MIXER_W / 2 + H["RECESS"] + CDJ_W / 2)
            fx.bx(s, a - CDJ_W / 2, bc - CDJ_D / 2, a + CDJ_W / 2, bc + CDJ_D / 2, cz, cz + CDJ_H, "hood", m, model,
                  SR.FLAG_DECOR)
            fx.post(s, a, bc, cz + CDJ_H, cz + CDJ_H + H["RECESS"], PLATTER_D, "grate", m, model, SR.FLAG_DECOR)
        fx.bx(s, -MIXER_W / 2, bc - CDJ_D / 2, MIXER_W / 2, bc + CDJ_D / 2, cz, cz + MIXER_H, "hood", m, model,
              SR.FLAG_DECOR)
        for k in (-1, 1):
            fx.bx(s, k * MIXER_W / 4 - H["RECESS"], bc, k * MIXER_W / 4 + H["RECESS"], bc + 2 * H["RECESS"],
                  cz + MIXER_H, cz + MIXER_H + H["RECESS"], "led", m, model, SR.FLAG_DECOR)
        # headphones on the table's end: a band and two cups
        hx = DECKS_L / 2 - CDJ_W / 2
        fx.rail(s, hx - CDJ_W / 3, hx + CDJ_W / 3, bc, cz + CDJ_H, H["ROD"] / 2, "hood", m, model, SR.FLAG_DECOR)
        for k in (-1, 1):
            fx.post(s, hx + k * CDJ_W / 3, bc, cz, cz + CDJ_H, CUP_D, "hood", m, model, SR.FLAG_DECOR)

    return WallItem("decks", DECKS_L, DECKS_D, fn)


def mirror_item():
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("fullmirror")
        z0, z1 = H["KICK_H"], min(H["KICK_H"] + 2 * MIRROR_H, fx.top)
        fx.bx(s, -FULL_MIRROR_W / 2, 0, FULL_MIRROR_W / 2, POST, z0, z1, "wood", m, model)
        fx.bx(s, -FULL_MIRROR_W / 2 + POST, POST, FULL_MIRROR_W / 2 - POST, POST + H["MIRROR_T"], z0 + POST, z1 - POST,
              "mirror", m, model, SR.FLAG_DECOR)
        for k in (-1, 1):
            a = k * (FULL_MIRROR_W / 2 - POST / 2)
            fx.bx(s, a - H["GLOW_W"] / 2, POST, a + H["GLOW_W"] / 2, POST + 2 * H["MIRROR_T"], z0 + POST, z1 - POST,
                  "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)

    return WallItem("fullmirror", FULL_MIRROR_W, POST + PROUD, fn)


def shelves_item(l):
    def fn(fx, s, model):
        m = fx.meta("shelves")
        top = min(SHELF_H, fx.top)
        for k in (-1, 1):
            a = k * (l / 2 - POST / 2)
            fx.bx(s, a - POST / 2, 0, a + POST / 2, SHELF_D, 0, top, "wood", m, model)
        step = top / SHELF_BOARDS
        for i in range(SHELF_BOARDS):
            z = i * step + POST
            fx.bx(s, -l / 2 + POST, 0, l / 2 - POST, SHELF_D, z - POST, z, "wood", m, model)
            if i > 0:
                tones = ("black", "linen", "leather")
                n = int((l - 2 * POST) // (BINDER_W * 3))
                for j in range(0, n, 2):
                    a = -l / 2 + POST + (j + 0.5) * BINDER_W * 3
                    fx.bx(s, a - BINDER_W, POST, a + BINDER_W, SHELF_D - POST, z, z + step * 2 / 3,
                          tones[(i + j) % len(tones)], m, model, SR.FLAG_DECOR)

    return WallItem("shelves", l, SHELF_D, fn)


def cabinets_item(l):
    def fn(fx, s, model):
        H = fx.H
        n = max(1, int(round(l / CABINET_W)))
        cw = l / n
        top = min(CABINET_H, fx.top)
        m = fx.meta("cabinets")
        for i in range(n):
            a0 = -l / 2 + i * cw
            fx.bx(s, a0, 0, a0 + cw, CABINET_D, 0, top, "ceramic", m, model)
            fx.bx(s, a0 + POST, CABINET_D, a0 + cw - POST, CABINET_D + H["GLASS_T"], H["COUNTER_Z"], top - POST,
                  "glass", m, model, SR.FLAG_DECOR)
            fx.bx(s, a0 + cw - 2 * POST, CABINET_D + H["GLASS_T"], a0 + cw - POST,
                  CABINET_D + H["GLASS_T"] + H["RECESS"], H["COUNTER_Z"] - PULL_L / 2, H["COUNTER_Z"] + PULL_L / 2,
                  "trim", m, model,
                  SR.FLAG_DECOR)

    return WallItem("cabinets", l, CABINET_D + PROUD, fn)


def sink_item(H):
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("sink")
        vd, vz, tt = H["RR_VANITY_D"], H["RR_VANITY_Z"], H["TABLE_TOP_T"]
        fx.bx(s, -SINK_L / 2, 0, SINK_L / 2, vd - H["KICK_D"], 0, vz - tt, "ceramic", m, model)
        fx.bx(s, -SINK_L / 2, 0, SINK_L / 2, vd, vz - tt, vz, "floor", m, model)
        fx.bx(s, -BASIN / 2, vd / 2 - BASIN / 2 + H["TAP"] / 2, BASIN / 2, vd / 2 + BASIN / 2 - H["TAP"] / 2, vz,
              vz + H["RECESS"], "steel", m, model, SR.FLAG_DECOR)
        fx.bx(s, -H["TAP"] / 2, H["RECESS"], H["TAP"] / 2, H["RECESS"] + H["TAP"], vz, vz + H["TAP_H"], "steel", m,
              model, SR.FLAG_DECOR)
        _mirror_run(fx, s, model, SINK_L, vz + MIRROR_GAP + H["TAP_H"])

    return WallItem("sink", SINK_L, H["RR_VANITY_D"] + PROUD, fn)


def key_cabinet_item():
    def fn(fx, s, model):
        H = fx.H
        m = fx.meta("keycabinet")
        fx.bx(s, -KEY_CAB_W / 2, 0, KEY_CAB_W / 2, KEY_CAB_D, KEY_CAB_Z, KEY_CAB_Z + KEY_CAB_H, "steel", m, model)
        fx.bx(s, -KEY_CAB_W / 2 + POST, KEY_CAB_D, KEY_CAB_W / 2 - POST, KEY_CAB_D + H["GLASS_T"], KEY_CAB_Z + POST,
              KEY_CAB_Z + KEY_CAB_H - POST, "glass", m, model, SR.FLAG_DECOR)

    return WallItem("keycabinet", KEY_CAB_W, KEY_CAB_D + PROUD, fn)


def screens_item(H, l, z0, cols_w, rows, with_clock=False):
    """A wall of screens l long from z0 to the top: rows of dark glass panels in Black frames with an LED line on each
    lower bezel and a Panel light on each face; a show clock at the run's end when with_clock."""
    def fn(fx, s, model):
        H = fx.H
        top = fx.top
        run = l - (CLOCK_W + ITEM_GAP if with_clock else 0)
        n = max(1, int(run // cols_w))
        pw, ph = run / n, (top - z0) / rows
        bz = SCREEN_BEZEL
        a_first = -l / 2
        for r in range(rows):
            for c in range(n):
                m = fx.meta("screen")
                a0, z = a_first + c * pw, z0 + r * ph
                fx.bx(s, a0, 0, a0 + pw, SCREEN_D, z, z + ph, "black", m, model)
                face = fx.bx(s, a0 + bz, SCREEN_D, a0 + pw - bz, SCREEN_D + H["DIFFUSER_T"], z + bz, z + ph - bz,
                             "screen", m, model, SR.FLAG_DECOR)
                fx.light(face, LIGHT_PANEL, FACE_FRONT)
                fx.bx(s, a0 + bz, SCREEN_D, a0 + pw - bz, SCREEN_D + H["DIFFUSER_T"] / 2, z + bz / 4, z + bz * 3 / 4,
                      "led", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
        if with_clock:
            _clock(fx, s.sub(l / 2 - CLOCK_W / 2, 0), model, z0 + (top - z0) / 2)

    return WallItem(SCREENS, l, SCREEN_D + PROUD, fn)


def _clock(fx, s, model, zc):
    """The show clock: a Black housing with four LED digit blocks and a colon."""
    H = fx.H
    m = fx.meta("clock")
    fx.bx(s, -CLOCK_W / 2, 0, CLOCK_W / 2, CLOCK_D, zc - CLOCK_H / 2, zc + CLOCK_H / 2, "black", m, model)
    dw = (CLOCK_W - 2 * SCREEN_BEZEL) / (CLOCK_DIGITS + 1)
    for i in range(CLOCK_DIGITS):
        k = i if i < CLOCK_DIGITS // 2 else i + 1
        a = -CLOCK_W / 2 + SCREEN_BEZEL + (k + 0.5) * dw
        fx.bx(s, a - dw / 3, CLOCK_D, a + dw / 3, CLOCK_D + H["DIFFUSER_T"], zc - CLOCK_H / 3, zc + CLOCK_H / 3, "led",
              m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
    for k in (-1, 1):
        fx.bx(s, -H["RECESS"], CLOCK_D, H["RECESS"], CLOCK_D + H["DIFFUSER_T"], zc + k * CLOCK_H / 6 - H["RECESS"],
              zc + k * CLOCK_H / 6 + H["RECESS"], "led", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)


def racks_item(l):
    def fn(fx, s, model):
        H = fx.H
        n = max(1, int(l // RACK_W))
        top = min(RACK_H, fx.top)
        for i in range(n):
            m = fx.meta("rack")
            a0 = -l / 2 + i * l / n
            a1 = a0 + l / n
            fx.bx(s, a0, 0, a1, RACK_D, 0, top, "black", m, model)
            fx.bx(s, a0 + POST, RACK_D, a1 - POST, RACK_D + H["DIFFUSER_T"], POST, top - POST, "grate", m, model,
                  SR.FLAG_DECOR)
            for r in range(RACK_LEDS):
                z = top - POST - (r + 1) * (top - 2 * POST) / (RACK_LEDS + 1)
                fx.bx(s, a0 + 2 * POST, RACK_D + H["DIFFUSER_T"], a1 - 2 * POST, RACK_D + 2 * H["DIFFUSER_T"], z,
                      z + H["DIFFUSER_T"], "led", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)

    return WallItem(RACKS, l, RACK_D + PROUD, fn)


def servery_item(H, l):
    def fn(fx, s, model):
        H = fx.H
        bd, cz, tt = H["BAR_DEPTH"], H["COUNTER_Z"], H["TABLE_TOP_T"]
        m = fx.meta("servery")
        fx.bx(s, -l / 2, 0, l / 2, bd - H["KICK_D"], 0, H["KICK_H"], "hood", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd, H["KICK_H"], cz - tt, "steel", m, model)
        fx.bx(s, -l / 2, 0, l / 2, bd, cz - tt, cz, "steel", m, model)
        n = max(1, int(l // (WELL_W + ITEM_GAP)))
        for i in range(n):
            a = -l / 2 + (i + 0.5) * l / n
            fx.bx(s, a - WELL_W / 2, bd / 4, a + WELL_W / 2, bd * 3 / 4, cz, cz + H["RECESS"], "grate", m, model,
                  SR.FLAG_DECOR)
        fx.bx(s, -l / 2 + POST, bd - POST, l / 2 - POST, bd - POST + H["GLASS_T"], cz + SNEEZE_H - POST,
              cz + SNEEZE_H, "glass", m, model, SR.FLAG_DECOR)
        for a in (-l / 2 + POST / 2, l / 2 - POST / 2):
            fx.bx(s, a - POST / 2, bd - POST, a + POST / 2, bd, cz, cz + SNEEZE_H, "steel", m, model, SR.FLAG_DECOR)
        fx.rail(s, -l / 2, l / 2, bd + H["ROD"], cz - tt - H["ROD"], H["ROD"], "steel", m, model, SR.FLAG_DECOR)
        for a in _pitch_points(l, DOWN_PITCH):
            fx.downlight(s, a, bd, model)

    return WallItem("servery", l, H["BAR_DEPTH"] + 2 * H["ROD"], fn)


def showers_item(H, n):
    sw, sd = H["RR_STALL_W"], H["RR_STALL_D"]
    l = n * sw

    def fn(fx, s, model):
        H = fx.H
        t, gap, top = H["RR_STALL_T"], H["RR_STALL_GAP"], min(H["RR_STALL_TOP"], fx.top)
        m = fx.meta("showers")
        for i in range(n + 1):
            a = -l / 2 + i * sw
            a0, a1 = max(-l / 2, a - t / 2), min(l / 2, a + t / 2)
            fx.bx(s, a0, 0, a1, sd, gap, top, "floor", m, model)
        head_z = H["AVATAR_H"] + SHOWER_HEAD_OVER
        for i in range(n):
            a = -l / 2 + (i + 0.5) * sw
            fx.bx(s, a - sw / 2 + t, 0, a + sw / 2 - t, sd, 0, H["RUG_T"], "floor", m, model, SR.FLAG_DECOR)
            fx.bx(s, a - H["TAP"], 0, a + H["TAP"], H["TAP"], head_z, head_z + H["TAP"], "steel",
                  m, model, SR.FLAG_DECOR)
            fx.bx(s, a - H["TAP"] / 2, 0, a + H["TAP"] / 2, H["TAP"] / 2, H["COUNTER_Z"], H["COUNTER_Z"] + H["TAP"],
                  "trim", m, model, SR.FLAG_DECOR)
            fx.rail(s, a - sw / 2 + t, a + sw / 2 - t, sd - H["ROD"], top - H["ROD"], H["ROD"] / 2, "steel", m, model,
                    SR.FLAG_DECOR)
            fx.bx(s, a - sw / 2 + t, sd - H["ROD"] * 1.5, a - sw / 6, sd - H["ROD"] / 2, gap, top - 2 * H["ROD"],
                  "linen", m, model, SR.FLAG_DECOR)
            fx.downlight(s, a, sd / 2, model, LIGHT_WALK)

    return WallItem("showers", l, sd, fn)


# ---------------------------------------------------------------- recipes (what each kind holds)
def _recipe(kind, H):
    """(corner blocks, wall pieces, group slots, wants a screen wall). A slot is (variants largest first, mode):
    REQUIRED places one or warns; FILL places as many as fit, the room's capacity at CLEAR_AISLE. Wall pieces marked
    opt() go only where a wall in use has room."""
    lounges = [lounge_group(H, 3, 2), lounge_group(H, 2, 2), lounge_group(H, 2, 0), lounge_group(H, 2, 0, False)]
    small = lounges[1:]
    if kind == KIND_SHOW:
        return (), [racks_item(2 * RACK_W), racks_item(2 * RACK_W)], [
            ([tiers_group(H, n) for n in (4, 3, 2)], REQUIRED)], True
    if kind == KIND_HEADLINER:
        return (BLOCK_WC,), [opt(bar_item(H, 2 * H["STOOL_PITCH"])), decks_item(), fridge_item(), opt(coat_rail_item()),
                         opt(mirror_item())], [(lounges, REQUIRED)], False
    if kind == KIND_GREEN:
        return (), [makeup_item(H, 3 * MAKEUP_PITCH), decks_item(), fridge_item(), opt(coat_rail_item()),
                    opt(lockers_item(4)), opt(mirror_item())], [(lounges, REQUIRED), (small, FILL)], False
    if kind == KIND_WARDROBE:
        return (), [makeup_item(H, 4 * MAKEUP_PITCH), coat_rail_item(2 * COAT_RAIL_L),
                    opt(coat_rail_item(2 * COAT_RAIL_L)), opt(mirror_item()), opt(mirror_item()),
                    opt(lockers_item(4))], [(small, FILL)], False
    if kind == KIND_ARTIST:
        return (), [bar_item(H, 4 * H["STOOL_PITCH"]), fridge_item(), opt(decks_item()), opt(coat_rail_item()),
                    opt(mirror_item())], [(lounges, REQUIRED), (small, FILL)], False
    if kind == KIND_STAFF_LOUNGE:
        return (), [servery_item(H, SERVERY_MAX / 2), fridge_item(True), opt(fridge_item(True)),
                    opt(lockers_item(6))], [(small, REQUIRED), ([dining_group(H, 2)], FILL)], False
    if kind == KIND_CANTEEN:
        tables = [dining_group(H, 3), dining_group(H, 2)]
        return (), [servery_item(H, SERVERY_MAX), fridge_item(True), opt(fridge_item(True))], [
            (tables, REQUIRED), (tables, FILL)], False
    if kind == KIND_CHANGING:
        benches = [bench_group(H, True), bench_group(H, False)]
        return (), [showers_item(H, 3), lockers_item(8), opt(mirror_item()), opt(sink_item(H))], [
            ([changing_group(H, n) for n in (8, 6, 4)] + benches, REQUIRED), (benches, FILL)], False
    if kind == KIND_FIRST_AID:
        return (), [cabinets_item(3 * CABINET_W), sink_item(H), opt(lockers_item(2))], [
            ([couch_group(H), couch_group(H, False)], REQUIRED)], False
    if kind == KIND_SECURITY:
        return (), [security_item(H, 2), key_cabinet_item(), opt(lockers_item(4)), opt(shelves_item(6.0))], [], False
    if kind == KIND_OFFICE:
        return (), [shelves_item(8.0), opt(shelves_item(8.0)), opt(lockers_item(4))], [
            ([office_group(H, n) for n in (3, 2, 1)], REQUIRED), ([plan_table_group(H)], REQUIRED),
            ([office_group(H, n) for n in (2, 1)], FILL)], False
    raise KeyError(kind)


def lockers_item(n):
    def fn(fx, s, model):
        lockers(fx, s, model, n * LOCKER_W, "wood" if fx.kind in HWA_KINDS else "steel")

    return WallItem("lockers", n * LOCKER_W, LOCKER_D + PROUD, fn)


# ---------------------------------------------------------------- the plan (pure: rects in the room's u, v)
class Plan:
    """Where everything goes in one room: wall pieces, corner blocks and groups as (Sub, piece) pairs."""

    def __init__(self, room, H):
        self.room, self.H = room, H
        hw, hd = room["w"] / 2, room["d"] / 2
        self.inside = (-hw, -hd, hw, hd)
        self.off = H["FIT_OFF"]
        self.A = H["CLEAR_AISLE"]
        self.walls = []        # (Sub, WallItem)
        self.groups = []       # (Sub, Group)
        self.blocks = []       # (kind, rect, door (u, v, wall yaw), wall line ends, open side)
        self.occupied = []     # rects wall pieces and blocks take (wall pieces avoid them)
        self.keepouts = []     # rects groups avoid
        self.band = {sd: 0.0 for sd in SIDES}
        self.doors = []        # (side, a along its wall frame, width)
        self.screen_side = None
        self.dropped = []      # pieces that found no place
        self.slots = []        # the recipe's group slots
        for d in room.get(R_DOORS, ()):
            self.doors.append((d[D_SIDE], self.s_to_a(d[D_SIDE], d[D_S]), d[D_WIDTH]))

    # a wall's frame: origin at its face's middle, facing into the room
    def wall_sub(self, side, out=0.0):
        hw, hd = self.inside[2], self.inside[3]
        u, v = {SIDE_UM: (-hw, 0), SIDE_UP: (hw, 0), SIDE_VM: (0, -hd), SIDE_VP: (0, hd)}[side]
        s = Sub(u, v, INWARD[side])
        return s.sub(0, out)

    def wall_len(self, side):
        return 2 * (self.inside[3] if side[0] == "u" else self.inside[2])

    def s_to_a(self, side, s):
        """A door's s (along +v on the u walls, +u on the v walls) as a along that wall's frame."""
        ws = self.wall_sub(side)
        axis = (0, 1) if side[0] == "u" else (1, 0)
        return s * (ws.ru * axis[0] + ws.rv * axis[1])

    def door_rects(self):
        """Each door's approach: its opening and CLEAR_AISLE / 2 either side, as deep as its leaf's sweep (the kit's
        clear leaf, two for a double) or an aisle."""
        out = []
        for side, a, wd in self.doors:
            ws = self.wall_sub(side)
            leaf = (wd - 2 * self.H["CASING_W"]) / (2 if wd > self.H["DOOR_W_SINGLE"] else 1)
            depth = max(leaf, self.A) + self.off
            out.append(ws.rect(a - wd / 2 - self.A / 2, 0, a + wd / 2 + self.A / 2, depth))
        return out

    def plan(self, recipe):
        blocks, items, slots, screens = recipe
        self.slots = slots
        drs = self.door_rects()
        self.occupied += drs
        self.keepouts += drs
        if screens:
            self._screen_wall()
        for b in blocks:
            self._block(b)
        for it in sorted(items, key=lambda i: (i.optional, -i.depth)):
            self._wall_item(it)
        self._pack(slots)

    def _screen_wall(self):
        """The show control's screens: on the wall, of those with the fewest doors, that leaves the most seating."""
        H = self.H
        doors_on = {sd: sum(1 for d in self.doors if d[0] == sd) for sd in SIDES}
        fewest = min(doors_on.values())
        best = None
        for side in SIDES:
            if doors_on[side] != fewest:
                continue
            item = screens_item(H, self.wall_len(side) - 2 * self.A, H["AVATAR_H"], SCREEN_W, 2, with_clock=True)
            for a0 in self._spots(side, item.length, item.depth):
                foot = self.wall_sub(side).rect(a0, 0, a0 + item.length, self.off + item.depth)
                cost = (self._seating(self.keepouts + [_grow(foot, self.A)], side), -self.wall_len(side))
                if best is None or cost < best[0]:
                    best = (cost, side, item)
        if best is None:
            self.dropped.append(SCREENS)
            return
        self.screen_side = best[1]
        self._wall_item(best[2], sides=(best[1],))

    def _block(self, kind):
        """A corner block (the headliner's WC) in the corner, clear of every door's approach, that leaves the most
        seating. Its partitions keep SPACE_BEHIND from the groups (they are walls); its door keeps an approach."""
        H = self.H
        bw, bd = WC_L, WC_DEPTH
        jamb = H["RR_WALL"] + H["CASING_W"] + H["DOOR_W_SINGLE"] / 2
        best = None
        for along in SIDES:
            ws = self.wall_sub(along)
            L = self.wall_len(along)
            for end in (-L / 2, L / 2):
                a0, a1 = (end, end + bw) if end < 0 else (end - bw, end)
                rect = ws.rect(a0, 0, a1, bd)
                if any(_hit(rect, r) for r in self.occupied):
                    continue
                # the way in: on the long partition (parallel to the wall), next to its free end
                door_a = a1 - jamb if end < 0 else a0 + jamb
                wd = H["DOOR_W_SINGLE"]
                approach = ws.rect(door_a - wd / 2 - self.A / 2, bd, door_a + wd / 2 + self.A / 2,
                                   bd + max(wd, self.A))
                if any(_hit(approach, r) for r in self.occupied):
                    continue
                keep = [_grow(rect, SPACE_BEHIND), approach]
                cost = self._seating(self.keepouts + keep)
                if best is None or cost < best[0]:
                    across = self._across(along, ws, end)
                    best = (cost, dict(kind=kind, along=along, across=across, a0=a0, a1=a1, depth=bd, door_a=door_a,
                                       end=end), rect, approach, keep)
        if best is None:
            self.dropped.append(kind)
            return
        _, bl, rect, approach, keep = best
        self.blocks.append(bl)
        self.occupied += [rect, approach]
        self.keepouts += keep

    def _across(self, along, ws, end):
        """The wall a block's end meets: the side whose face holds the wall frame's point at `end`."""
        u, v = ws.at(end, 0)
        if along[0] == "v":
            return SIDE_UP if u > 0 else SIDE_UM
        return SIDE_VP if v > 0 else SIDE_VM

    def _wall_item(self, it, sides=SIDES):
        """Place a wall piece where it leaves the most for the seating: each free spot on each wall (a gap's either
        end) is scored by the group slots that still fit after it (required ones by their largest variant, then how
        many fill groups), then by the wall: a door's wall first (the aisle in front is the door's own), one already
        holding pieces, a bare one, the shorter first. An optional piece goes only where it costs the seating
        nothing and never opens a bare wall."""
        before = self._seating(self.keepouts)
        best = None
        for side in sides:
            if side == self.screen_side and it.name not in BESIDE_SCREENS:
                continue
            use = 0 if any(d[0] == side for d in self.doors) else 1 if self.band[side] > 0 else 2
            if it.optional and use == 2:
                continue
            for a0 in self._spots(side, it.length, it.depth):
                foot = self.wall_sub(side).rect(a0, 0, a0 + it.length, self.off + it.depth)
                seating = self._seating(self.keepouts + [_grow(foot, self.A)], side if it.name == SCREENS else None)
                if it.optional and seating > before:
                    continue
                cost = (seating, use, self.wall_len(side))
                if best is None or cost < best[0]:
                    best = (cost, side, a0, foot)
        if best is None:
            if not it.optional:
                self.dropped.append(it.name)
            return
        _, side, a0, foot = best
        if it.name == SCREENS:
            self.screen_side = side
        ws = self.wall_sub(side, self.off)
        self.walls.append((ws.sub(a0 + it.length / 2, 0), it))
        self.occupied.append(_grow(foot, ITEM_GAP))
        self.keepouts.append(_grow(foot, self.A))
        self.band[side] = max(self.band[side], self.off + it.depth)

    def _seating(self, keepouts, screen_side=None):
        """How well the group slots fit among these keep-outs: (the sum of each required slot's variant index, its
        variant count when none fits; minus the groups placed in all)."""
        keep = self.screen_side
        if screen_side is not None:
            self.screen_side = screen_side
        placed, misses = self._simulate(self.slots, list(keepouts))
        self.screen_side = keep
        return (sum(misses), -len(placed))

    def _spots(self, side, length, depth):
        """Each free gap's two ends on a wall where a piece `length` long fits clear of every occupied rect."""
        ws = self.wall_sub(side)
        L = self.wall_len(side)
        lo, hi = -L / 2 + self.off, L / 2 - self.off
        q = ws.rect(lo, 0, hi, self.off + depth)
        blocked = sorted(self._a_span(ws, r) for r in self.occupied if _hit(q, r))
        out, a = [], lo
        for b0, b1 in blocked + [(hi, hi)]:
            if b0 - a >= length:
                out += [a, b0 - length]
            a = max(a, b1)
        return out

    @staticmethod
    def _a_of(ws, p):
        return (p[0] - ws.u) * ws.ru + (p[1] - ws.v) * ws.rv

    @staticmethod
    def _b_of(ws, p):
        return (p[0] - ws.u) * ws.fu + (p[1] - ws.v) * ws.fv

    def _a_span(self, ws, r):
        ends = [self._a_of(ws, (x, y)) for x in (r[0], r[2]) for y in (r[1], r[3])]
        return (min(ends), max(ends))

    def _front(self):
        """The side the groups face: the screens', else the one with doors and the deepest band."""
        if self.screen_side is not None:
            return self.screen_side
        return max(SIDES, key=lambda sd: (any(x[0] == sd for x in self.doors), self.band[sd], self.wall_len(sd)))

    def _pack(self, slots):
        """Each slot's first variant that fits, scanning from the front wall's aisle across the room: facing the
        front (or turned a quarter where the group allows), SPACE_BEHIND off bare walls, CLEAR_AISLE from every wall
        piece, block, door approach and other group. Then the groups, together, move toward the room's middle as far
        as they stay clear."""
        base = list(self.keepouts)
        placed, misses = self._simulate(slots, self.keepouts)
        for (variants, mode), miss in zip([sl for sl in slots if sl[1] == REQUIRED], misses):
            if miss == len(variants):
                self.dropped.append(variants[0].name)
        placed = self._centre(placed, self._inner(), base)
        for r, face, g in placed:
            self.groups.append((Sub((r[0] + r[2]) / 2, (r[1] + r[3]) / 2, face), g))

    def _inner(self):
        u0, v0, u1, v1 = self.inside
        return (u0 + SPACE_BEHIND, v0 + SPACE_BEHIND, u1 - SPACE_BEHIND, v1 - SPACE_BEHIND)

    def _simulate(self, slots, keepouts):
        """Pack the slots among keepouts (extended in place). Returns (placed spots, each required slot's chosen
        variant index or its variant count when none fits)."""
        ws = self.wall_sub(self._front())
        inner = self._inner()
        placed, misses = [], []
        for variants, mode in slots:
            for i in range(1 if mode == REQUIRED else FILL_MAX):
                spot = self._scan(ws, inner, variants, keepouts)
                if mode == REQUIRED:
                    misses.append(len(variants) if spot is None else variants.index(spot[2]))
                if spot is None:
                    break
                placed.append(spot)
                keepouts.append(_grow(spot[0], self.A))
        return placed, misses

    def _scan(self, ws, inner, slot, keepouts):
        """The first spot, nearest the front wall then leftmost, among the corners the keep-outs and the inner rect
        offer (bottom-left packing)."""
        ia = self._a_span(ws, inner)
        ib = self._b_span(ws, inner)
        spans = [(self._a_span(ws, k), self._b_span(ws, k)) for k in keepouts]
        for turned in (False, True):
            for g in slot:
                if turned and not g.turn:
                    continue
                ea, eb = (g.gd, g.gw) if turned else (g.gw, g.gd)
                face = ws.face + (90 if turned else 180)
                bs = sorted({ib[0]} | {kb[1] for _, kb in spans} | {kb[0] - eb for _, kb in spans})
                as_ = sorted({ia[0]} | {ka[1] for ka, _ in spans} | {ka[0] - ea for ka, _ in spans})
                for b in bs:
                    if b < ib[0] - 1e-6 or b + eb > ib[1] + 1e-6:
                        continue
                    for a in as_:
                        if a < ia[0] - 1e-6 or a + ea > ia[1] + 1e-6:
                            continue
                        r = ws.rect(a, b, a + ea, b + eb)
                        if self._clear(r, inner, keepouts):
                            return (r, face, g)
        return None

    def _b_span(self, ws, r):
        ends = [self._b_of(ws, (x, y)) for x in (r[0], r[2]) for y in (r[1], r[3])]
        return (min(ends), max(ends))

    @staticmethod
    def _clear(r, inner, keepouts):
        if r[0] < inner[0] - 1e-6 or r[1] < inner[1] - 1e-6 or r[2] > inner[2] + 1e-6 or r[3] > inner[3] + 1e-6:
            return False
        return not any(_hit(r, k) for k in keepouts)

    def _centre(self, placed, inner, base):
        if not placed:
            return placed
        bu = (min(p[0][0] for p in placed) + max(p[0][2] for p in placed)) / 2
        bv = (min(p[0][1] for p in placed) + max(p[0][3] for p in placed)) / 2
        du, dv = (inner[0] + inner[2]) / 2 - bu, (inner[1] + inner[3]) / 2 - bv
        for t in CENTRE_TRIES:
            for su, sv in ((du * t, dv * t), (du * t, 0.0), (0.0, dv * t)):
                moved = [((r[0] + su, r[1] + sv, r[2] + su, r[3] + sv), f, g) for r, f, g in placed]
                if all(self._clear(r, inner, base) for r, _, _ in moved):
                    return moved
        return placed

    def floor_cuts(self):
        """The WC's partitions stand on the slab: their footprints are left untiled."""
        cuts = []
        t = self.H["RR_WALL"]
        for bl in self.blocks:
            if bl["kind"] != BLOCK_WC:
                continue
            for seg in self._partitions(bl, t):
                cuts.append(seg["rect"])
        return cuts

    def _partitions(self, bl, t):
        """A block's two partitions: along its wall at `depth` out, and across at its free end; each a line (u0, v0,
        u1, v1) on its centre and its footprint rect."""
        ws = self.wall_sub(bl["along"])
        free = bl["a1"] if bl["end"] < 0 else bl["a0"]
        corner = bl["a0"] if bl["end"] < 0 else bl["a1"]
        k = 1 if bl["end"] < 0 else -1
        a_c, b_c = corner + k * self.off, bl["depth"] - t / 2
        long_ = (ws.at(a_c, b_c), ws.at(free - k * t / 2, b_c))
        across = (ws.at(free - k * t / 2, self.off), ws.at(free - k * t / 2, bl["depth"] - t))
        out = []
        for (p0, p1) in (long_, across):
            r = (min(p0[0], p1[0]), min(p0[1], p1[1]), max(p0[0], p1[0]), max(p0[1], p1[1]))
            out.append(dict(line=(p0[0], p0[1], p1[0], p1[1]), rect=_grow(r, t / 2)))
        return out


# ---------------------------------------------------------------- building a room
def build(ctx, layout, w, kit):
    """Every crew room of the layout into w (module docstring)."""
    H = _house(kit)
    ids = {}
    rooms = rooms_of(layout)
    mine = [room for room in rooms if room[R_KIND] in ROOM_KINDS]
    for room in mine:
        build_room(w, kit, H, room, ids)
    if rooms and not mine:
        print("seoul_below_crew: WARN none of the layout's %d rooms has a crew kind (%s); kinds seen: %s"
              % (len(rooms), ", ".join(ROOM_KINDS), ", ".join(sorted({r[R_KIND] for r in rooms}))))


def build_room(w, kit, H, room, ids):
    """One room: its plan, shell, pieces, coves, plates. Returns the room's model index."""
    fx = Fit(w, kit, H, room, ids)
    plan = Plan(room, H)
    plan.plan(_recipe(room[R_KIND], H))
    for name in plan.dropped:
        print("seoul_below_crew: WARN %s (%s): no room for %s" % (room[R_NAME], room[R_KIND], name))
    rm = w.model(room[R_NAME])
    staff = room[R_KIND] not in HWA_KINDS and room[R_KIND] != KIND_SHOW
    shell = kit.room_shell(w, room, model=rm, finishes={"wall": kit.FIN["wall"]} if staff else None,
                           lights=LIGHT_WALK, floor_cuts=plan.floor_cuts())
    fx.f = shell[F_FRAME]
    fx.glow = shell[F_GLOW]
    walls_m = w.model(MODEL_WALLS, parent=rm)
    fit_m = w.model(MODEL_FIT, parent=rm)
    for s, it in plan.walls:
        it.fn(fx, s, walls_m)
    for s, g in plan.groups:
        g.fn(fx, s, fit_m)
    for bl in plan.blocks:
        _wc(fx, plan, bl, walls_m)
    if room[R_KIND] in HWA_KINDS:
        _coves(fx, plan, shell, rm)
    _plates(fx, plan, rm)
    return rm


def _wc(fx, plan, bl, model):
    """The headliner's WC in its corner: two partitions RR_WALL thick to under the services (kit.wall, on the slab
    through the floor cut), its door (kit.door), and inside the house's WC (cistern, pan, seat ring), a vanity with a
    basin, tap and mirror, and a downlight."""
    H, kit = fx.H, fx.kit
    t = H["RR_WALL"]
    top = fx.h - H["RECESS"] * 3  # why: under the ceiling services' deepest piece, a shadow gap at the lining
    assert top > H["DOOR_OPENING_H"] + H["CASING_W"], "seoul_below_crew: %s is too low for its WC's door" % fx.name
    parts = plan._partitions(bl, t)
    ws = plan.wall_sub(bl["along"])
    m = fx.meta("wc")
    for i, seg in enumerate(parts):
        u0, v0, u1, v1 = seg["line"]
        ops = []
        if i == 0:
            L = math.hypot(u1 - u0, v1 - v0)
            du = plan._a_of(ws, (u0, v0))
            s_open = abs(bl["door_a"] - du)
            ops = [(s_open, H["DOOR_W_SINGLE"], H["DOOR_OPENING_H"] + H["FINISH_T"])]
            assert 0 < s_open - H["DOOR_W_SINGLE"] / 2 and s_open + H["DOOR_W_SINGLE"] / 2 < L
        kit.wall(fx.w, fx.f, u0, v0, u1, v1, -H["FINISH_T"], top + H["FINISH_T"], t, finish=kit.FIN["wall_dark"],
                 model=model, openings=ops, meta=m)
    du, dv = ws.at(bl["door_a"], bl["depth"] - t / 2)
    kit.door(fx.w, fx.f, du, dv, 0, H["DOOR_W_SINGLE"], ws.face - 90, model=model, wall_t=t, meta=m)
    k = 1 if bl["end"] < 0 else -1
    corner = bl["a0"] if bl["end"] < 0 else bl["a1"]
    zf = 0.0  # the WC stands on the finished floor
    wc_s = Sub(*ws.at(corner + k * plan.off, plan.off + 2 * H["WC_W"]), (ws.face - 90 * k) % 360)
    hwc = H["WC_W"] / 2
    fx.bx(wc_s, -hwc, 0, hwc, H["WC_CISTERN_D"], zf, H["WC_CISTERN_H"], "ceramic", m, model)
    fx.bx(wc_s, -hwc, H["WC_CISTERN_D"], hwc, H["WC_D"], zf, H["SEAT_Z"] - H["WC_SEAT_T"], "ceramic", m, model)
    fx.bx(wc_s, -hwc, H["WC_CISTERN_D"], hwc, H["WC_D"], H["SEAT_Z"] - H["WC_SEAT_T"], H["SEAT_Z"], "ceramic", m,
          model)
    van = Sub(*ws.at(corner + k * plan.off, bl["depth"] - t - plan.off - SINK_L / 2), (ws.face - 90 * k) % 360)
    sink_item(H).fn(fx, van, model)
    fx.downlight(ws, (bl["a0"] + bl["a1"]) / 2 - k * H["DOOR_W_SINGLE"] / 2, bl["depth"] / 2, model, LIGHT_WALK)


def _coves(fx, plan, shell, model):
    """HWA's coves: a Charcoal ledge COVE_DROP under the ceiling, COVE_D out from each wall, a lip rising half the drop
    at its edge, a Glow strip behind the lip with a Cove light shining up; broken at doors and blocks."""
    H = fx.H
    zl, ct, cd = fx.h - H["COVE_DROP"], H["COVE_T"], H["COVE_D"]
    for side in SIDES:
        ws = plan.wall_sub(side)
        L = plan.wall_len(side)
        inset = plan.off if side[0] == "v" else plan.off + cd + H["RECESS"]
        spans = [(-L / 2 + inset, L / 2 - inset)]
        for dside, a, wd in plan.doors:
            if dside == side:
                spans = _cut_spans(spans, a - wd / 2 - H["CASING_W"] * 2, a + wd / 2 + H["CASING_W"] * 2)
        for bl in plan.blocks:
            if bl["along"] == side:
                spans = _cut_spans(spans, bl["a0"], bl["a1"])
            elif bl["across"] == side:
                a_end = plan._a_of(ws, plan.wall_sub(bl["along"]).at(bl["end"], 0))
                k = 1 if a_end < 0 else -1
                spans = _cut_spans(spans, *sorted((a_end, a_end + k * (bl["depth"] + cd))))
        for a0, a1 in spans:
            if a1 - a0 < 2 * cd:
                continue
            m = fx.meta("cove")
            o = plan.off + H["RECESS"]
            fx.bx(ws, a0, o, a1, o + cd - ct, zl, zl + ct, "wall_dark", m, model)
            fx.bx(ws, a0, o + cd - ct, a1, o + cd, zl, zl + H["COVE_DROP"] / 2, "wall_dark", m, model)
            strip = fx.bx(ws, a0 + ct, o + cd - ct - H["RECESS"] - H["GLOW_W"], a1 - ct, o + cd - ct - H["RECESS"],
                          zl + ct, zl + ct + H["DIFFUSER_T"], "glow", m, model, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
            fx.light(strip, LIGHT_COVE, FACE_UP)


def _cut_spans(spans, a, b):
    out = []
    for x0, x1 in spans:
        if b <= x0 or a >= x1:
            out.append((x0, x1))
            continue
        if a > x0:
            out.append((x0, a))
        if b < x1:
            out.append((b, x1))
    return out


def _plates(fx, plan, model):
    """A bilingual plate beside each door on the wall's corridor face, at the house's plaque height, on the side with
    more wall."""
    H = fx.H
    ko, en = SIGNS[fx.kind]
    for side, a, wd in plan.doors:
        ws = plan.wall_sub(side)
        L = plan.wall_len(side)
        k = -1 if a > 0 else 1
        if abs(a + k * (wd / 2 + 2 * H["CASING_W"] + H["SIGN_WIDE_W"])) > L / 2:
            k = -k
        ac = a + k * (wd / 2 + 2 * H["CASING_W"] + H["CASING_D"] + H["SIGN_WIDE_W"] / 2)
        u, v = ws.at(ac, -H["WALL_T"])
        fx.kit.sign(fx.w, fx.f, u, v, H["PLAQUE_Z"], (ws.face + 180) % 360, ko, en, model=model,
                    width=H["SIGN_WIDE_W"], off=H["RECESS"], meta=fx.meta("plate"))
