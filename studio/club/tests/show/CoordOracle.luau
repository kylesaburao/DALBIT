--!strict
-- CoordOracle: the accepted spec's pattern state (docs/detail-notes/85-coordinated-firing/spec/patterns.py, each
-- pattern's fn(venue, tick, red)) ported once, as the oracle the flags-on harnesses judge the live rig by (brief 85
-- round 2; docs/reviews/85-review-verification.md "Structural"). It answers which fixtures are lit, in which colour role
-- and at which level, per layer, for a venue, a tick and the REDUCE MOTION flag; with each lit head's floor target and
-- each lit laser's beam count. Laser beam geometry is not ported (only the lit set, level and count).
-- Every constant below is patterns.py's (the figures' laser names and beam counts, the looks' radii and turns, the level
-- tables); coord_oracle.luau proves the port equal to patterns.py's own output over every case.
-- Pure: no Roblox API, no Kit. Not a suite: the coord tests and harnesses require it.
-- API:
--   CoordOracle.state(rig, pattern, tick, reduced, variant?) -> State
--     rig: one venue's VenueRig (CoordOracleRig[venue id], the spec's rig); pattern: a CoordOracle.Pattern value;
--     tick: a thirty-second note from the pattern's start (8 a beat, TICKS_PER_BEAT), 0-based; reduced: REDUCE MOTION;
--     variant: { mode, reverse } for CAROUSEL (mode 0 ROUND, 1 MIRROR, 2 OPPOSITES; reverse turns the other way) and
--     KICK WAVE (mode 0 OUT, 1 BOUNCE, 2 SIDES), nil for mode 0 forward.
--     State: [layer][fixture id] = Light, lit fixtures only (level above 0). Layers are CoordNames.Layer's: Lasers,
--     Heads, Strobes (ECLIPSE's strobes) or LedBars (the stadium's LED bars, the spec's strobe family there), Wash (pars
--     and washes) and Led (the LED elements, by the rig's led keys). Light: role (CoordOracle.Role: Hero, Accent,
--     White, Mix), level (0 to 1), share (Mix only: the second colour's share, else 0), beams (Lasers only, else 0),
--     target (Heads only: the pool's plan point, the rig's frame)
--   CoordOracle.cycle(pattern, venue) -> (ticks, loops)
--     the pattern's length in ticks at a venue (the rig's kind) and whether it loops
--   CoordOracle.Pattern (the names), CoordOracle.PATTERNS (every one, a list), CoordOracle.Role, CoordOracle.Kind
--     (Room: ECLIPSE, Bowl: the stadium), CoordOracle.TICKS_PER_BEAT
-- Test: studio/club/tests/show/coord_oracle.luau.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local Parts = require("./CoordOracleParts")

export type Point = Parts.Point
export type Site = Parts.Site
export type VenueRig = Parts.VenueRig
export type Rig = Parts.Rig
export type Light = Parts.Light
export type State = Parts.State
export type Variant = { mode: number, reverse: boolean }
type Fan = Parts.Fan
type Tint = Parts.Tint
type St = Parts.St
type Look = Parts.Look
type Pick = Parts.Pick

local LAYER = CoordNames.Layer

local PATTERN = table.freeze({
	Runway = "runway",
	Outro = "outro",
	Carousel = "carousel",
	KickWave = "kickwave",
	Riser = "riser",
	Burst = "burst",
	Canopy = "canopy",
})
local ROLE, KIND, LASER, LED, GROUP = Parts.Role, Parts.Kind, Parts.Laser, Parts.Led, Parts.Group
local TICKS_PER_BEAT, TICKS_PER_BAR = Parts.TICKS_PER_BEAT, Parts.TICKS_PER_BAR
local H, A, W, M = ROLE.Hero, ROLE.Accent, ROLE.White, ROLE.Mix
local FAN_NAMES, FAN24, FAN16, FAN16_RED, SHEET20, MEET =
	Parts.FAN_NAMES, Parts.FAN24, Parts.FAN16, Parts.FAN16_RED, Parts.SHEET20, Parts.MEET
local CROWN, SPREAD, HK, PYLON, ONE_R, TIGHT_R =
	Parts.CROWN, Parts.SPREAD, Parts.HK, Parts.PYLON, Parts.ONE_R, Parts.TIGHT_R
local DECK, ROUT, DOWN, PYL66, PYL72, RIM = GROUP.Deck, GROUP.Rout, GROUP.Down, GROUP.Pyl66, GROUP.Pyl72, GROUP.Rim
local fan, new, clamp, fade, round, tint, put, lid =
	Parts.fan, Parts.new, Parts.clamp, Parts.fade, Parts.round, Parts.tint, Parts.put, Parts.lid
local eFan, eGate, eRung, eFence, eAllLasers = Parts.eFan, Parts.eGate, Parts.eRung, Parts.eFence, Parts.eAllLasers
local lCols, scaled, mix2, sweep, heads, fixed =
	Parts.lCols, Parts.scaled, Parts.mix2, Parts.sweep, Parts.heads, Parts.fixed
local allPars, allStrobes, led, fams, isFront = Parts.allPars, Parts.allStrobes, Parts.led, Parts.fams, Parts.isFront
local by, hoop, deckfan, sIris = Parts.by, Parts.hoop, Parts.deckfan, Parts.sIris
local lookRings, lookOne, lookSpiral = Parts.lookRings, Parts.lookOne, Parts.lookSpiral

-- patterns.py's lengths: (ticks at the room, ticks at the bowl, loops)
local CYCLE: { [string]: { room: number, bowl: number, loops: boolean } } = table.freeze({
	[PATTERN.Runway] = { room = 256, bowl = 256, loops = false },
	[PATTERN.Outro] = { room = 256, bowl = 256, loops = false },
	[PATTERN.Carousel] = { room = 64, bowl = 128, loops = true },
	[PATTERN.KickWave] = { room = 128, bowl = 128, loops = true },
	[PATTERN.Riser] = { room = 128, bowl = 128, loops = false },
	[PATTERN.Burst] = { room = 128, bowl = 128, loops = false },
	[PATTERN.Canopy] = { room = 128, bowl = 128, loops = true },
})

local RUNWAY_PAIRS: { { bar: number, fan: Fan } } = {
	{ bar = 4, fan = fan({ LASER.Booth3, LASER.Booth2 }, { 1, 1 }) },
	{ bar = 5, fan = fan({ LASER.Booth4, LASER.Booth1 }, { 1, 1 }) },
	{ bar = 6, fan = fan({ LASER.Stacks2, LASER.Stacks1 }, { 1, 1 }) },
	{ bar = 7, fan = fan(FAN_NAMES, { 1, 1, 1, 1, 1, 1 }) },
}
-- CAROUSEL's fence, one entry a side (FR, NE, NW, SW, SE): its station and its lasers, one beam each. The REDUCE
-- MOTION fence fires the sides in this order; the lit one from NE round to FR, as patterns.py does
local FENCE: { { station: number, names: { string } } } = {
	{ station = 0, names = { LASER.Stacks1, LASER.Stacks2 } },
	{ station = 1, names = { LASER.Walls4, LASER.Walls4 } },
	{ station = 3, names = { LASER.Walls3, LASER.Walls2 } },
	{ station = 5, names = { LASER.Walls1, LASER.Walls5 } },
	{ station = 7, names = { LASER.Walls6, LASER.Walls6 } },
}
local QUARTER_STATION: { [string]: number } = { E = 0, N = 2, W = 4, S = 6 }
local LK: { [string]: number } = { deck = 0, rout = 1, down = 5, pyl66 = 6, pyl72 = 6, rim = 7 }
local EK: { [string]: number } = { s53 = 1, s68 = 2, s98 = 3, s122 = 4, s146 = 5 }
local KICK_LR: { [string]: number } = { deck = 0, rout = 1, down = 2, pyl66 = 3, pyl72 = 3, rim = 3 }
local KICK_ER: { [string]: number } = { s53 = 0, s68 = 1, s98 = 1, s122 = 2, s146 = 2 }
local DECK_BAR: { [number]: number } =
	{ [144] = 0, [216] = 0, [108] = 1, [252] = 1, [72] = 2, [288] = 2, [36] = 3, [324] = 3 }

-- levels
local RUNWAY_ON, RUNWAY_PAR_STEP, RUNWAY_PAR_RED, RUNWAY_LED = 0.7, 0.15, 0.6, 0.7
local RUNWAY_PAR_RED_TICKS = 128
local RISER_LEVEL = { 0.4, 0.6, 0.8, 1.0 }
local RISER_COLOUR = { 0.3, 0.5, 0.7, 1.0 }
local CANOPY_STEPS, CANOPY_LAG, CANOPY_COLOUR_SIXTEENTHS, CANOPY_COLOUR_LAG = 32, 4, 2, 8
local CANOPY_LEVEL, CANOPY_LEVEL_RED = { 0.25, 0.95 }, { 0.43, 0.77 }
local CANOPY_SPARK = 0.35

-- ---------- 1 RUNWAY ----------
-- each LED element's first bar
type LedBar = { key: string, bar: number }
local RUNWAY_LED_ROOM: { LedBar } = {
	{ key = LED.Dj, bar = 0 },
	{ key = LED.HaloE, bar = 0 },
	{ key = LED.HaloN, bar = 1 },
	{ key = LED.HaloS, bar = 1 },
	{ key = LED.Inner, bar = 2 },
	{ key = LED.HaloW, bar = 3 },
	{ key = LED.Wall, bar = 4 },
	{ key = LED.Corona, bar = 7 },
}
local RUNWAY_LED_BOWL: { LedBar } = {
	{ key = LED.S53, bar = 0 },
	{ key = LED.S68, bar = 0 },
	{ key = LED.S98, bar = 1 },
	{ key = LED.S122, bar = 2 },
	{ key = LED.S146, bar = 3 },
}
local RISER_LED_BOWL: { LedBar } = {
	{ key = LED.S146, bar = 0 },
	{ key = LED.S122, bar = 1 },
	{ key = LED.S98, bar = 2 },
	{ key = LED.S68, bar = 2 },
	{ key = LED.S53, bar = 3 },
}

local function ledFrom(st: St, list: { LedBar }, on: (number) -> number)
	for _, e in list do
		local lv = on(e.bar)
		if lv > 0 then
			st.E[e.key] = tint(H, lv * RUNWAY_LED)
		end
	end
end

local function runway(rig: VenueRig, t: number, red: boolean): St
	local st = new()
	local bar = t // TICKS_PER_BAR
	local function on(b0: number): number
		if red then
			return RUNWAY_ON * fade(t, b0 * TICKS_PER_BAR)
		end
		return if bar >= b0 then RUNWAY_ON else 0
	end
	local function parLevel(b0: number): number
		if red then
			return RUNWAY_PAR_RED * clamp((t - b0 * TICKS_PER_BAR) / RUNWAY_PAR_RED_TICKS)
		end
		return RUNWAY_PAR_STEP * clamp(bar - b0 + 1, 0, 4)
	end
	local function onPick(rank: (Site) -> number): Pick
		return function(h: Site): Tint?
			local lv = on(rank(h))
			return if lv > 0 then tint(H, lv) else nil
		end
	end
	if rig.kind == KIND.Room then
		heads(
			st,
			rig,
			lCols,
			onPick(function(h: Site): number
				return h.row
			end)
		)
		for _, p in RUNWAY_PAIRS do
			if on(p.bar) > 0 then
				eFan(st, rig, p.fan, H, on(p.bar))
			end
		end
		for i, p in rig.pars do
			local lv = parLevel(if p.front then 0 else 4)
			if lv > 0 then
				st.P[i] = tint(H, lv)
			end
		end
		ledFrom(st, RUNWAY_LED_ROOM, on)
	else
		heads(
			st,
			rig,
			lookRings(rig, 0),
			onPick(function(h: Site): number
				return HK[h.group] - HK[GROUP.H89]
			end)
		)
		for _, i in by(rig, DECK) do
			local b0 = 4 + DECK_BAR[math.floor(rig.lasers[i].bearing + 0.5)]
			if on(b0) > 0 then
				put(st, i, H, on(b0), 3)
			end
		end
		st.P = fams(rig.pars, function(x: Site): Tint?
			local lv = parLevel(if isFront(x) then 0 else 4)
			return if lv > 0 then tint(H, lv) else nil
		end)
		ledFrom(st, RUNWAY_LED_BOWL, on)
	end
	return st
end

local function outro(rig: VenueRig, t: number, red: boolean): St
	-- RUNWAY played backwards, bar for bar (REDUCE MOTION: tick for tick), both from RUNWAY's lit form
	if red then
		return runway(rig, math.max(0, CYCLE[PATTERN.Runway].room - 1 - t), false)
	end
	return runway(rig, (7 - t // TICKS_PER_BAR) * TICKS_PER_BAR, false)
end

-- ---------- 2 CAROUSEL ----------
local function pointer(k: number, mode: number, rev: boolean): ({ [number]: boolean }, { [number]: boolean })
	local function at(j0: number): { [number]: boolean }
		local j = j0 % 8
		if mode == 1 then
			local p = if j <= 4 then j else 8 - j
			return { [p] = true, [(8 - p) % 8] = true }
		end
		if rev then
			j = (8 - j) % 8
		end
		if mode == 2 then
			return { [j] = true, [(j + 4) % 8] = true }
		end
		return { [j] = true }
	end
	return at(k), at(k - 1)
end

local function stationLevel(hot: { [number]: boolean }, tail: { [number]: boolean }): (number) -> Tint
	return function(station: number): Tint
		if hot[station] then
			return tint(A, 1.0)
		elseif tail[station] then
			return tint(A, 0.6)
		end
		return tint(H, 0.3)
	end
end

local function carouselRoom(st: St, rig: VenueRig, t: number, red: boolean, mode: number, rev: boolean)
	local s = t // 2
	if red then
		for _, f in FENCE do
			eFence(st, rig, f.names, H, 0.5)
		end
		heads(st, rig, lCols, fixed(tint(H, 0.5)))
		allPars(st, rig, tint(H, 0.4))
		led(st, rig, tint(H, 0.4))
		return
	end
	local lv = stationLevel(pointer((s // 2) % 8, mode, rev))
	heads(st, rig, sweep(lCols, scaled(rig, CROWN), t, TICKS_PER_BAR), function(h: Site): Tint?
		return lv(QUARTER_STATION[h.quarter])
	end)
	for k = 2, #FENCE + 1 do
		local f = FENCE[(k - 1) % #FENCE + 1]
		local c = lv(f.station)
		eFence(st, rig, f.names, c.role, if c.role == A then c.level else 0.35)
	end
	for i, p in rig.pars do
		st.P[i] = lv(if p.bearing < 180 then 2 else 6)
	end
	st.E[LED.HaloE], st.E[LED.HaloN], st.E[LED.HaloW], st.E[LED.HaloS] = lv(0), lv(2), lv(4), lv(6)
	st.E[LED.Inner], st.E[LED.Corona], st.E[LED.Wall], st.E[LED.Dj] =
		tint(H, 0.3), tint(H, 0.3), tint(H, 0.4), tint(H, 0.5)
end

local function carouselBowl(st: St, rig: VenueRig, t: number, red: boolean, mode: number, rev: boolean)
	local s = t // 2
	local base = { RIM, PYL66, DOWN }
	if red then
		for _, g in base do
			hoop(st, rig, g, nil, H, 0.5)
		end
		heads(st, rig, lookOne(rig, ONE_R), fixed(tint(H, 0.5)))
		allPars(st, rig, tint(H, 0.4))
		led(st, rig, tint(H, 0.4))
		return
	end
	local hot, tail = pointer((s // 4) % 8, mode, rev)
	local lhot: { [number]: boolean }, ltail: { [number]: boolean } = {}, {}
	if s >= 2 then
		lhot, ltail = pointer(((s - 2) // 4) % 8, mode, rev)
	end
	local hv = stationLevel(hot, tail)
	heads(st, rig, sweep(lookOne(rig, ONE_R), lookOne(rig, TIGHT_R), t, 2 * TICKS_PER_BAR), function(h: Site): Tint?
		return hv(h.block)
	end)
	for _, g in base do
		hoop(st, rig, g, function(l: Site): boolean
			return lhot[l.block] == true
		end, A, 1.0)
		hoop(st, rig, g, function(l: Site): boolean
			return ltail[l.block] == true and not lhot[l.block]
		end, A, 0.6)
		hoop(st, rig, g, function(l: Site): boolean
			return not lhot[l.block] and not ltail[l.block]
		end, H, 0.35)
	end
	st.P = fams(rig.pars, function(x: Site): Tint?
		return hv(x.block)
	end)
	led(st, rig, tint(H, 0.3))
end

local function carousel(rig: VenueRig, t: number, red: boolean, mode: number, rev: boolean): St
	local st = new()
	if rig.kind == KIND.Room then
		carouselRoom(st, rig, t, red, mode, rev)
	else
		carouselBowl(st, rig, t, red, mode, rev)
	end
	return st
end

-- ---------- 3 KICK WAVE ----------
type Kick = { s: number, w: number, half: number, role: string, rest: boolean, back: boolean, side: number? }

local function kick(t: number, mode: number): Kick
	local s = t // 2
	local half = s // 8
	local rest = if mode == 2 then (half % 8 == 3 or half % 8 == 6) else half % 4 == 3
	return {
		s = s,
		w = s % 8,
		half = half,
		role = if half % 2 == 0 then H else A,
		rest = rest,
		back = mode == 1 and half % 2 == 1,
		side = if mode == 2 then half % 2 else nil,
	}
end

local function kickRoom(st: St, rig: VenueRig, t: number, red: boolean, k: Kick)
	if red then
		eFan(st, rig, FAN16_RED, H, 0.5)
		for r = 1, 3 do
			eGate(st, rig, r, H, 0.5, 2)
		end
		heads(st, rig, lCols, fixed(tint(H, 0.5)))
		allPars(st, rig, tint(H, 0.4))
		led(st, rig, tint(H, 0.4))
		return
	end
	local r = if k.back then 3 - k.w // 2 else k.w // 2
	local function mine(y: number): boolean
		return k.side == nil or (y > rig.centre.y) == (k.side == 0)
	end
	if not k.rest then
		if r == 0 then
			eFan(st, rig, FAN16, k.role, 1.0)
		else
			eGate(st, rig, r, k.role, 1.0, 3)
		end
		for i in st.L do
			if not mine(rig.lasers[i].y) then
				st.L[i] = nil
			end
		end
	end
	heads(st, rig, sweep(lCols, scaled(rig, SPREAD), t, 2 * TICKS_PER_BAR), fixed(tint(H, 0.5)))
	for i, p in rig.pars do
		local hot = (not k.rest) and mine(p.y) and ((p.front and r == 1) or (not p.front and r == 2))
		st.P[i] = if hot then tint(k.role, 1.0) else tint(H, 0.25)
	end
	local hotE: { [number]: { [string]: boolean } } = {
		[0] = { [LED.Dj] = true, [LED.Wall] = true, [LED.HaloE] = true },
		[1] = { [LED.HaloN] = true, [LED.HaloS] = true },
		[2] = { [LED.HaloN] = true, [LED.HaloS] = true },
		[3] = { [LED.HaloW] = true },
	}
	local sideE: { [string]: number } = { [LED.HaloN] = 0, [LED.HaloS] = 1 }
	for _, key in rig.led do
		local side = sideE[key]
		local onSide = k.side == nil or (if side ~= nil then side else k.side) == k.side
		st.E[key] = if hotE[r][key] and not k.rest and onSide then tint(k.role, 1.0) else tint(H, 0.25)
	end
end

local function kickBowl(st: St, rig: VenueRig, t: number, red: boolean, k: Kick)
	if red then
		for _, g in { RIM, PYL66, ROUT } do
			hoop(st, rig, g, nil, H, 0.5)
		end
		heads(st, rig, lookRings(rig, 0), fixed(tint(H, 0.5)))
		allPars(st, rig, tint(H, 0.4))
		led(st, rig, tint(H, 0.4))
		return
	end
	local r = if k.back then 3 - k.w // 2 else k.w // 2
	local function hot(q: number): boolean
		return (not k.rest) and r == q
	end
	local function mine(x: Site): boolean
		return k.side == nil or isFront(x) == (k.side == 0)
	end
	if hot(0) then
		deckfan(st, rig, mine, k.role, 1.0, 2)
	end
	for _, g in { ROUT, DOWN, PYL66, PYL72, RIM } do
		if hot(KICK_LR[g]) then
			hoop(st, rig, g, mine, k.role, 1.0)
		end
	end
	heads(st, rig, sweep(lookRings(rig, 0), lookSpiral(rig), t, 2 * TICKS_PER_BAR), fixed(tint(H, 0.5)))
	st.P = fams(rig.pars, function(x: Site): Tint?
		return if hot(3) and mine(x) then tint(k.role, 1.0) else tint(H, 0.25)
	end)
	for _, key in rig.led do
		st.E[key] = if hot(KICK_ER[key]) then tint(k.role, 1.0) else tint(H, 0.25)
	end
end

local function kickwave(rig: VenueRig, t: number, red: boolean, mode: number): St
	local st = new()
	local k = kick(t, mode)
	if rig.kind == KIND.Room then
		kickRoom(st, rig, t, red, k)
	else
		kickBowl(st, rig, t, red, k)
	end
	return st
end

-- ---------- 4 RISER ----------
local function riserStrobe(bar: number, s: number, h0: boolean, lvl: number, order: number, n: number): number
	if bar == 0 then
		return if s % 4 == 0 and h0 then lvl else 0
	elseif bar == 1 then
		return if s % 2 == 0 and h0 and (s // 2) % 2 == order % 2 then lvl else 0
	elseif bar == 2 then
		return if h0 and s % n == order then lvl else 0
	end
	return if h0 then lvl else 0
end

local function riserRoom(st: St, rig: VenueRig, t: number, bar: number, role: string, lvl: number)
	local s, h0 = t // 2, t % 2 == 0
	local f = math.min(1.0, t / 96)
	eAllLasers(st, rig, role, lvl)
	for i, h in rig.heads do
		st.H[i] = { x = h.x + (MEET.x - h.x) * f, y = h.y + (MEET.y - h.y) * f, role = role, level = lvl }
	end
	local outer = {}
	for i, x in rig.strobes do
		if x.outer then
			table.insert(outer, i)
		end
	end
	for i, x in rig.strobes do
		local lv
		if bar == 0 or bar == 3 then
			lv = riserStrobe(bar, s, h0, lvl, 0, 1)
		elseif bar == 1 then
			lv = riserStrobe(bar, s, h0, lvl, if x.outer then 0 else 1, 2)
		elseif x.outer then
			lv = riserStrobe(bar, s, h0, lvl, (table.find(outer, i) :: number) - 1, 4)
		else
			lv = if h0 and s % 2 == 0 and (s // 2) % 2 == (if x.bearing == 90 then 0 else 1) then lvl else 0
		end
		if lv > 0 then
			st.S[i] = lv
		end
	end
	local c = tint(A, RISER_COLOUR[bar + 1])
	allPars(st, rig, c)
	led(st, rig, c, { LED.HaloE, LED.HaloN, LED.HaloW, LED.HaloS, LED.Inner, LED.Wall })
	st.E[LED.Dj] = tint(A, 1.0)
	if bar == 3 then
		st.E[LED.Corona] = tint(A, 1.0)
	end
end

local function riserBowl(st: St, rig: VenueRig, t: number, bar: number, role: string, lvl: number)
	local s, h0 = t // 2, t % 2 == 0
	local f = math.min(1.0, t / 96)
	sIris(st, rig, role, lvl)
	local ring, still = lookRings(rig, f), lookRings(rig, 0)
	heads(st, rig, function(h: Site): Point
		return if h.group == PYLON then still(h) else ring(h)
	end, fixed(tint(role, lvl)))
	for i, x in rig.strobes do
		local lv
		if bar == 0 or bar == 3 then
			lv = riserStrobe(bar, s, h0, lvl, 0, 1)
		elseif bar == 1 then
			lv = riserStrobe(bar, s, h0, lvl, x.block % 2, 2)
		else
			lv = riserStrobe(bar, s, h0, lvl, x.block, 8)
		end
		if lv > 0 then
			st.S[i] = lv
		end
	end
	allPars(st, rig, tint(A, RISER_COLOUR[bar + 1]))
	for _, e in RISER_LED_BOWL do
		if bar >= e.bar then
			st.E[e.key] = tint(A, RISER_COLOUR[bar + 1])
		end
	end
end

local function riser(rig: VenueRig, t: number, red: boolean): St
	local st = new()
	local s = t // 2
	local bar = s // 16
	if red then
		local g = 0.4 + 0.4 * t / 128
		if rig.kind == KIND.Room then
			eAllLasers(st, rig, H, g)
			heads(st, rig, lCols, fixed(tint(H, g)))
		else
			sIris(st, rig, H, g)
			heads(st, rig, lookRings(rig, 0), fixed(tint(H, g)))
		end
		allPars(st, rig, tint(H, g))
		led(st, rig, tint(H, g))
		return st
	end
	if s >= 60 then
		return st -- the black last beat
	end
	local role = if bar < 2 then H else A
	if rig.kind == KIND.Room then
		riserRoom(st, rig, t, bar, role, RISER_LEVEL[bar + 1])
	else
		riserBowl(st, rig, t, bar, role, RISER_LEVEL[bar + 1])
	end
	return st
end

-- ---------- 5 BURST ----------
type Burst =
	{ s: number, h0: boolean, bar: number, sb: number, odd: boolean, fly: number, wave: boolean, body: boolean }

local function even(j: number): boolean
	return j % 2 == 0
end
local function oddJ(j: number): boolean
	return j % 2 == 1
end

local function parColour(b: Burst, front: boolean): Tint
	if b.bar < 2 then
		return tint(A, 0.8)
	end
	return if front or (b.s - 32) >= 8 then tint(H, 0.8) else tint(A, 0.8)
end

local function burstRed(st: St, rig: VenueRig, t: number)
	local g = 0.7 * fade(t, 0)
	if rig.kind == KIND.Room then
		eFan(st, rig, FAN24, H, g, even)
		for r = 1, 3 do
			eRung(st, rig, r, A, g)
		end
		heads(st, rig, lCols, fixed(tint(H, g)))
	else
		deckfan(st, rig, nil, H, g, 2)
		hoop(st, rig, RIM, nil, H, g)
		hoop(st, rig, ROUT, nil, A, g)
		heads(st, rig, lookRings(rig, 0), fixed(tint(H, g)))
	end
	allPars(st, rig, tint(A, g))
	led(st, rig, tint(A, g))
end

local function burstRoom(st: St, rig: VenueRig, t: number, b: Burst)
	if b.s < 2 then -- the hit
		eFan(st, rig, FAN24, W, 1.0)
		heads(st, rig, function(_h: Site): Point
			return MEET
		end, fixed(tint(W, 1.0)))
		allStrobes(st, rig, 1.0)
		allPars(st, rig, tint(W, 1.0))
		led(st, rig, tint(W, 1.0))
		return
	end
	local r = b.s - 2
	if not b.body then
		heads(st, rig, function(h: Site): Point
			return mix2(MEET, lCols(h), b.fly)
		end, fixed(tint(A, 0.8)))
		eFan(st, rig, FAN24, H, 1.0, even)
		for rr = 1, 3 do
			if b.wave and (r == rr or r == rr + 1) then
				eRung(st, rig, rr, A, 1.0)
			end
		end
		local rank: { [string]: number } =
			{ [LED.Inner] = 0, [LED.HaloE] = 1, [LED.HaloN] = 1, [LED.HaloS] = 1, [LED.HaloW] = 2, [LED.Corona] = 3 }
		for _, key in rig.led do
			st.E[key] = if b.wave and rank[key] == r then tint(A, 1.0) else tint(A, 0.7)
		end
	else
		if b.sb < 2 then
			if b.odd then
				eFan(st, rig, FAN24, H, 1.0)
			else
				eFan(st, rig, FAN24, H, 1.0, even)
				for rr = 1, 3 do
					eRung(st, rig, rr, A, 1.0)
				end
			end
		else
			eFan(st, rig, FAN24, H, 0.6, oddJ)
		end
		heads(st, rig, sweep(lCols, scaled(rig, SPREAD), t, 2 * TICKS_PER_BAR), function(h: Site): Tint?
			if b.sb < 2 and (h.row % 2 == 0) == b.odd then
				return tint(if b.odd then H else A, 1.0)
			end
			return tint(H, 0.4)
		end)
		led(st, rig, tint(A, 0.7))
		st.E[LED.Wall] = tint(H, 1.0)
		if b.s % 16 == 0 and b.h0 then
			allStrobes(st, rig, 1.0)
		end
	end
	for i, p in rig.pars do
		st.P[i] = parColour(b, p.front)
	end
end

local function burstBowl(st: St, rig: VenueRig, t: number, b: Burst)
	if b.s < 2 then -- the hit
		deckfan(st, rig, nil, W, 1.0, 2)
		hoop(st, rig, RIM, nil, W, 1.0)
		hoop(st, rig, ROUT, nil, W, 1.0)
		local met, still = lookRings(rig, 1.0), lookRings(rig, 0)
		heads(st, rig, function(h: Site): Point
			return if h.group == PYLON then still(h) else met(h)
		end, fixed(tint(W, 1.0)))
		allStrobes(st, rig, 1.0)
		allPars(st, rig, tint(W, 1.0))
		led(st, rig, tint(W, 1.0))
		return
	end
	local k = b.s - 2
	if not b.body then
		local fly, still = lookRings(rig, 1 - b.fly), lookRings(rig, 0)
		heads(st, rig, function(h: Site): Point
			return if h.group == PYLON then still(h) else fly(h)
		end, fixed(tint(A, 0.8)))
		deckfan(st, rig, nil, H, 1.0, 2)
		for _, g in { ROUT, DOWN, PYL66, RIM } do
			if b.wave and (k == LK[g] or k == LK[g] + 1) then
				hoop(st, rig, g, nil, A, 1.0)
			end
		end
		for _, key in rig.led do
			st.E[key] = if b.wave and k == EK[key] then tint(A, 1.0) else tint(A, 0.7)
		end
	else
		if b.sb < 2 then
			deckfan(st, rig, nil, H, 1.0, 2)
			if b.odd then
				hoop(st, rig, RIM, nil, H, 1.0)
				hoop(st, rig, ROUT, nil, H, 1.0)
			else
				hoop(st, rig, PYL66, nil, A, 1.0)
				hoop(st, rig, DOWN, nil, A, 1.0)
			end
		else
			deckfan(st, rig, nil, H, 0.6, 2)
		end
		heads(st, rig, sweep(lookRings(rig, 0), lookSpiral(rig), t, 2 * TICKS_PER_BAR), function(h: Site): Tint?
			if b.sb < 2 and (HK[h.group] % 2 == 1) == b.odd then
				return tint(if b.odd then H else A, 1.0)
			end
			return tint(H, 0.4)
		end)
		led(st, rig, tint(A, 0.7))
		if b.s % 16 == 0 and b.h0 then
			allStrobes(st, rig, 1.0)
		end
	end
	st.P = fams(rig.pars, function(x: Site): Tint?
		return parColour(b, isFront(x))
	end)
end

local function burst(rig: VenueRig, t: number, red: boolean): St
	local st = new()
	if red then
		burstRed(st, rig, t)
		return st
	end
	local s = t // 2
	local waveN = if rig.kind == KIND.Room then 4 else 8
	local b: Burst = {
		s = s,
		h0 = t % 2 == 0,
		bar = s // 16,
		sb = s % 4,
		odd = ((s // 4) % 4) % 2 == 0,
		fly = clamp((t - 4 + 1) / 20),
		wave = 2 <= s and s < 2 + waveN + 1,
		body = s >= 12,
	}
	if rig.kind == KIND.Room then
		burstRoom(st, rig, t, b)
	else
		burstBowl(st, rig, t, b)
	end
	return st
end

-- ---------- 6 CANOPY ----------
local CANOPY_W = {}
for k = 0, CANOPY_STEPS - 1 do
	CANOPY_W[k] = round(0.5 + 0.5 * math.cos(2 * math.pi * k / CANOPY_STEPS), 2)
end

local function canopyW(step: number, lag: number): number
	return CANOPY_W[(step - lag) % CANOPY_STEPS]
end

local function canopyLevel(w: number, red: boolean): number
	local range = if red then CANOPY_LEVEL_RED else CANOPY_LEVEL
	return round(range[1] + (range[2] - range[1]) * w, 3)
end

local function canopy(rig: VenueRig, t: number, red: boolean): St
	local st = new()
	local s, h0 = t // 2, t % 2 == 0
	local room = rig.kind == KIND.Room
	local step = s // (if room then 1 else 2)
	local function mixv(back: boolean): Tint
		local share = round(1 - canopyW(s // CANOPY_COLOUR_SIXTEENTHS, if back then CANOPY_COLOUR_LAG else 0), 2)
		return { role = M, share = share, level = 0.5 }
	end
	local beat = s // 4
	if room then
		for k, e in SHEET20 do
			put(st, lid(rig, e.name), H, canopyLevel(canopyW(step, CANOPY_LAG * (k - 1)), red), e.beams)
		end
		heads(st, rig, scaled(rig, CROWN), fixed(tint(H, 0.25)))
		if not red then
			local outer = {}
			for i, x in rig.strobes do
				if x.outer then
					table.insert(outer, i)
				end
			end
			if s % 4 == 2 and h0 then
				st.S[outer[beat % 4 + 1]] = CANOPY_SPARK
			end
			if s % 32 == 0 and h0 then
				for i, x in rig.strobes do
					if not x.outer then
						st.S[i] = CANOPY_SPARK
					end
				end
			end
		end
		for i, p in rig.pars do
			st.P[i] = if red then tint(H, 0.5) else mixv(not p.front)
		end
		led(st, rig, tint(H, 0.3))
		st.E[LED.Wall] = tint(H, 0.4)
	else
		for _, i in by(rig, DOWN) do
			put(st, i, H, canopyLevel(canopyW(step, CANOPY_LAG * rig.lasers[i].block), red), 2)
		end
		heads(st, rig, lookOne(rig, ONE_R), fixed(tint(H, 0.25)))
		if not red and s % 4 == 2 and h0 then
			for i, x in rig.strobes do
				if x.block == beat % 8 then
					st.S[i] = CANOPY_SPARK
				end
			end
		end
		st.P = fams(rig.pars, function(x: Site): Tint?
			return if red then tint(H, 0.5) else mixv(not isFront(x))
		end)
		led(st, rig, tint(H, 0.3))
	end
	return st
end

-- ---------- the observable ----------
local function observe(rig: VenueRig, st: St): State
	local strobeLayer = if rig.kind == KIND.Room then LAYER.Strobes else LAYER.LedBars
	local out: State =
		{ [LAYER.Lasers] = {}, [LAYER.Heads] = {}, [strobeLayer] = {}, [LAYER.Wash] = {}, [LAYER.Led] = {} }
	for i, beams in st.L do
		local best = beams[1]
		for _, b in beams do
			if b.level > best.level then
				best = b
			end
		end
		if best.level > 0 then
			out[LAYER.Lasers][rig.lasers[i].id] = { role = best.role, level = best.level, share = 0, beams = #beams }
		end
	end
	for i, h in st.H do
		if h.level > 0 then
			out[LAYER.Heads][rig.heads[i].id] =
				{ role = h.role, level = h.level, share = 0, beams = 0, target = { x = h.x, y = h.y } }
		end
	end
	for i, lv in st.S do
		if lv > 0 then
			out[strobeLayer][rig.strobes[i].id] = { role = W, level = lv, share = 0, beams = 0 }
		end
	end
	for i, p in st.P do
		if p.level > 0 then
			out[LAYER.Wash][rig.pars[i].id] = { role = p.role, level = p.level, share = p.share, beams = 0 }
		end
	end
	for key, e in st.E do
		if e.level > 0 then
			out[LAYER.Led][key] = { role = e.role, level = e.level, share = e.share, beams = 0 }
		end
	end
	return out
end

local CoordOracle = {}
CoordOracle.Pattern = PATTERN
CoordOracle.PATTERNS = table.freeze({
	PATTERN.Runway,
	PATTERN.Outro,
	PATTERN.Carousel,
	PATTERN.KickWave,
	PATTERN.Riser,
	PATTERN.Burst,
	PATTERN.Canopy,
}) :: { string }
CoordOracle.Role = ROLE
CoordOracle.Kind = KIND
CoordOracle.TICKS_PER_BEAT = TICKS_PER_BEAT

function CoordOracle.state(rig: VenueRig, pattern: string, tick: number, reduced: boolean, variant: Variant?): State
	local mode = if variant ~= nil then variant.mode else 0
	local rev = variant ~= nil and variant.reverse
	local st
	if pattern == PATTERN.Runway then
		st = runway(rig, tick, reduced)
	elseif pattern == PATTERN.Outro then
		st = outro(rig, tick, reduced)
	elseif pattern == PATTERN.Carousel then
		st = carousel(rig, tick, reduced, mode, rev)
	elseif pattern == PATTERN.KickWave then
		st = kickwave(rig, tick, reduced, mode)
	elseif pattern == PATTERN.Riser then
		st = riser(rig, tick, reduced)
	elseif pattern == PATTERN.Burst then
		st = burst(rig, tick, reduced)
	elseif pattern == PATTERN.Canopy then
		st = canopy(rig, tick, reduced)
	else
		error("CoordOracle: no pattern " .. pattern)
	end
	return observe(rig, st)
end

function CoordOracle.cycle(pattern: string, rig: VenueRig): (number, boolean)
	local c = CYCLE[pattern]
	assert(c ~= nil, "CoordOracle: no pattern " .. pattern)
	return if rig.kind == KIND.Room then c.room else c.bowl, c.loops
end

return table.freeze(CoordOracle)
