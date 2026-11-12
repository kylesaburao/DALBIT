#!/usr/bin/env python3
"""The crew rooms' shared layer below the Seoul 2100 stadium (brief 42, builder s5; seoul_below_crew.py is the module
the section calls): the name tables (room kinds, door plates, Room record fields, sides, models, light kinds, palette
entries), the house values the crew rooms read (PLAN_KEYS, DETAIL_KEYS), every crew size with its why, a piece's frame
in the room (Sub) and one room's writer context (Fit: boxes, wedges, rails, posts, lights, and downlights kept clear
of the shell's glow lines). Python 3, stdlib only; not run by Rojo (.py). Imports seoul_rows, seoul_below_signs (the
plates' words) and seoul_below_locks (the flag sets) only; the other seoul_below_crew_* modules import from it.

The suite: python3 studio/context/tests/seoul_below_crew_test.py
"""
import math

import seoul_rows as SR
from seoul_below_locks import DECOR_LOCKED, LIT, LOCKED
from seoul_below_signs import room_sign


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

# Door plates, Korean over English (screen text upper case; never the middle dot): a kind seoul_below_signs' ROOM_SIGNS
# names reads its words there (one name per room, answer 135); the rest are the crew rooms' own.
SIGNS = {kind: room_sign(kind, own) for kind, own in (
    (KIND_SHOW, None), (KIND_HEADLINER, None), (KIND_GREEN, None), (KIND_WARDROBE, None), (KIND_ARTIST, None),
    (KIND_STAFF_LOUNGE, ("직원 휴게실", "STAFF LOUNGE")), (KIND_CANTEEN, None), (KIND_CHANGING, None),
    (KIND_FIRST_AID, None), (KIND_SECURITY, None), (KIND_OFFICE, ("크루 사무실", "CREW OFFICE")))}
assert all(v is not None for v in SIGNS.values()), "seoul_below_crew_base: every crew kind has its door plate"

LAYOUT_ROOMS = "Rooms"  # the layout's list of Room records
# Room record fields (contract "Layout records")
R_NAME, R_KIND, R_DOORS, R_H, R_W, R_D = "name", "kind", "doors", "h", "w", "d"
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
# A piece's flags (seoul_below_locks): every part locked, what gives light too (LIT, LIT_DECOR: an LED face, a screen
# with its Panel light). SOLID is Fit's default.
SOLID, DECOR, SEAT = LOCKED, DECOR_LOCKED, SR.FLAG_SEAT + LOCKED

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
REQUIRED, FILL = "required", "fill"  # a group slot's mode (recipe)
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

    def bx(self, s, a0, b0, a1, b1, z0, z1, fin, m, model, flags=SOLID):
        """A box over a0..a1 by b0..b1 in s's frame, z0..z1 over s's floor."""
        u, v = s.at((a0 + a1) / 2, (b0 + b1) / 2)
        return self.f.box(self.w, u, v, s.z + z0, a1 - a0, b1 - b0, z1 - z0, finish=self.fin(fin), model=model,
                          flags=flags, meta=m, yaw=s.face - 90)

    def wedge(self, s, a0, b0, a1, b1, z0, z1, fin, m, model, flags=SOLID, high_front=False):
        """A wedge over the rect, its full height at -b (at +b when high_front), sloping to the other edge."""
        u, v = s.at((a0 + a1) / 2, (b0 + b1) / 2)
        return self.f.wedge(self.w, u, v, s.z + z0, a1 - a0, b1 - b0, z1 - z0, finish=self.fin(fin), model=model,
                            flags=flags, meta=m, yaw=s.face - 90 + (180 if high_front else 0))

    def rail(self, s, a0, a1, b, z, d, fin, m, model, flags=SOLID):
        """A horizontal cylinder d across along a from a0 to a1, its axis at (b, z)."""
        u, v = s.at((a0 + a1) / 2, b)
        return self.f.cyl(self.w, u, v, s.z + z - d / 2, a1 - a0, d, d, finish=self.fin(fin), model=model,
                          flags=flags, meta=m, yaw=s.face - 90)

    def post(self, s, a, b, z0, z1, d, fin, m, model, flags=SOLID):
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
            print("seoul_below_crew_base: WARN %s: a downlight at (%.1f, %.1f) finds no room clear of the glow lines; "
                  "left out" % (self.name, u, v))
            return None
        u, v = p
        sq = Sub(u, v, 0)
        dl, dh = H["DOWNLIGHT"], H["DOWNLIGHT_H"]
        dh += H["COPLANAR_SET"]  # why: its face never coplanar with the shell's glow channels (DOWNLIGHT_H deep)
        self.bx(sq, -dl / 2, -dl / 2, dl / 2, dl / 2, self.h - dh, self.h, "hood", m, model, DECOR)
        r = dl / 2 - H["DOWNLIGHT_RING"]
        lens = self.bx(sq, -r, -r, r, r, self.h - dh - H["DIFFUSER_T"], self.h - dh, "glow", m, model,
                       LIT)
        self.light(lens, kind, FACE_DOWN)
        return lens
