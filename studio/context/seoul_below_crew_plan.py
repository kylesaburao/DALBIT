#!/usr/bin/env python3
"""The crew rooms' planner below the Seoul 2100 stadium (brief 42, builder s5), pure (no writer calls; rects in the
room's u, v): what each kind holds (recipe) and where it goes (class Plan: the show control's screen wall, the
headliner's WC in a corner, the wall pieces each scored by a trial packing of the group slots, then the groups packed
from the front wall and moved together toward the room's middle; seoul_below_crew.py's step 1). Python 3, stdlib
only; not run by Rojo (.py). Imports seoul_below_crew_base and seoul_below_crew_pieces (the recipes' pieces and the
screen wall's size).

The suite: python3 studio/context/tests/seoul_below_crew_test.py
"""
from seoul_below_crew_base import (
    BESIDE_SCREENS, BLOCK_WC, CABINET_W, CENTRE_TRIES, COAT_RAIL_L, D_S, D_SIDE, D_WIDTH, FILL, FILL_MAX, INWARD,
    ITEM_GAP, KIND_ARTIST, KIND_CANTEEN, KIND_CHANGING, KIND_FIRST_AID, KIND_GREEN, KIND_HEADLINER, KIND_OFFICE,
    KIND_SECURITY, KIND_SHOW, KIND_STAFF_LOUNGE, KIND_WARDROBE, MAKEUP_PITCH, R_D, R_DOORS, R_W, RACK_W, REQUIRED,
    SCREEN_W, SCREENS, SERVERY_MAX, SIDE_UM, SIDE_UP, SIDE_VM, SIDE_VP, SIDES, SPACE_BEHIND, Sub, WC_DEPTH, WC_L
)
from seoul_below_crew_pieces import (
    bar_item, bench_group, cabinets_item, changing_group, coat_rail_item, couch_group, decks_item, dining_group,
    fridge_item, key_cabinet_item, lockers_item, lounge_group, makeup_item, mirror_item, office_group, opt,
    plan_table_group, racks_item, screens_item, security_item, servery_item, shelves_item, showers_item, sink_item,
    tiers_group
)


# ---------------------------------------------------------------- rects (u0, v0, u1, v1) and blocks
def _hit(r, q):
    return r[0] < q[2] - 1e-6 and q[0] < r[2] - 1e-6 and r[1] < q[3] - 1e-6 and q[1] < r[3] - 1e-6


def _grow(r, d):
    return (r[0] - d, r[1] - d, r[2] + d, r[3] + d)


class Block:
    """A corner block's place (the headliner's WC): its kind, the wall it runs along (`along`) and the wall its
    end meets (`across`), its span a0..a1 along that wall's frame from the corner at `end` (the wall's -L/2 or
    L/2), its depth into the room and its door's a."""

    def __init__(self, kind, along, across, a0, a1, depth, door_a, end):
        self.kind, self.along, self.across = kind, along, across
        self.a0, self.a1, self.depth, self.door_a, self.end = a0, a1, depth, door_a, end


# ---------------------------------------------------------------- the plan (pure: rects in the room's u, v)
class Plan:
    """Where everything goes in one room: wall pieces, corner blocks and groups as (Sub, piece) pairs."""

    def __init__(self, room, H):
        self.room, self.H = room, H
        hw, hd = room[R_W] / 2, room[R_D] / 2
        self.inside = (-hw, -hd, hw, hd)
        self.off = H["FIT_OFF"]
        self.A = H["CLEAR_AISLE"]
        self.walls = []        # (Sub, WallItem)
        self.groups = []       # (Sub, Group)
        self.blocks = []       # Block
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
                    best = (cost, Block(kind=kind, along=along, across=across, a0=a0, a1=a1, depth=bd, door_a=door_a,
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
    def a_of(ws, p):
        return (p[0] - ws.u) * ws.ru + (p[1] - ws.v) * ws.rv

    @staticmethod
    def b_of(ws, p):
        return (p[0] - ws.u) * ws.fu + (p[1] - ws.v) * ws.fv

    def _a_span(self, ws, r):
        ends = [self.a_of(ws, (x, y)) for x in (r[0], r[2]) for y in (r[1], r[3])]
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
        ends = [self.b_of(ws, (x, y)) for x in (r[0], r[2]) for y in (r[1], r[3])]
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
            if bl.kind != BLOCK_WC:
                continue
            for _, rect in self.partitions(bl, t):
                cuts.append(rect)
        return cuts

    def partitions(self, bl, t):
        """A block's two partitions: along its wall at `depth` out, and across at its free end; each a pair (its centre
        line (u0, v0, u1, v1), its footprint rect)."""
        ws = self.wall_sub(bl.along)
        free = bl.a1 if bl.end < 0 else bl.a0
        corner = bl.a0 if bl.end < 0 else bl.a1
        k = 1 if bl.end < 0 else -1
        a_c, b_c = corner + k * self.off, bl.depth - t / 2
        long_ = (ws.at(a_c, b_c), ws.at(free - k * t / 2, b_c))
        across = (ws.at(free - k * t / 2, self.off), ws.at(free - k * t / 2, bl.depth - t))
        out = []
        for (p0, p1) in (long_, across):
            r = (min(p0[0], p1[0]), min(p0[1], p1[1]), max(p0[0], p1[0]), max(p0[1], p1[1]))
            out.append(((p0[0], p0[1], p1[0], p1[1]), _grow(r, t / 2)))
        return out


# ---------------------------------------------------------------- recipes (what each kind holds)
def recipe(kind, H):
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
