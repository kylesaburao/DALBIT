--!strict
-- CoordOracleParts: CoordOracle's shared pieces (the port of docs/detail-notes/85-coordinated-firing/spec/patterns.py):
-- the spec rig's types and names, the constants more than one pattern reads, and the figure and look helpers that
-- build a pattern's working state. Every constant is patterns.py's or rig.py's; CoordOracle's test proves the port.
-- Pure: no Roblox API, no Kit. Not a suite: CoordOracle requires it.
--   types: Point, Site, VenueRig, Rig, Light, State (CoordOracle's public records, re-exported there), Fan, Tint, St,
--          Look, Pick (the working state: St.L laser index -> beams, H head index -> pool, S strobe index -> level,
--          P par index -> tint, E led key -> tint)
--   names: Role, Kind, Laser, Led, Group; numbers: TICKS_PER_BEAT, TICKS_PER_BAR
--   figures: eFan, eGate, eRung, eFence, eAllLasers (ECLIPSE); by, hoop, deckfan, sIris (the stadium)
--   looks: lCols, scaled, mix2, sweep, pol, lookRings, lookOne, lookSpiral; heads, fixed
--   fills: allPars, allStrobes, led, fams; values: new, clamp, fade, round, tint, put, lid, isFront
export type Point = { x: number, y: number }
export type Site = {
	id: string,
	x: number,
	y: number,
	z: number,
	group: string,
	block: number,
	row: number,
	quarter: string,
	bearing: number,
	tier: number,
	outer: boolean,
	front: boolean,
}
export type VenueRig = {
	kind: string,
	centre: Point,
	lasers: { Site },
	heads: { Site },
	strobes: { Site },
	pars: { Site },
	led: { string },
}
export type Rig = { [string]: VenueRig }
export type Light = { role: string, level: number, share: number, beams: number, target: Point? }
export type State = { [string]: { [string]: Light } }

local ROLE = table.freeze({ Hero = "h", Accent = "a", White = "w", Mix = "m" })
local KIND = table.freeze({ Room = "room", Bowl = "bowl" })
local TICKS_PER_BEAT = 8
local TICKS_PER_BAR = 4 * TICKS_PER_BEAT
-- the spec rig's names (CoordOracleRig's ids and led keys, patterns.py's group names)
local LASER = table.freeze({
	Booth1 = "Booth1",
	Booth2 = "Booth2",
	Booth3 = "Booth3",
	Booth4 = "Booth4",
	Stacks1 = "Stacks1",
	Stacks2 = "Stacks2",
	Walls1 = "Walls1",
	Walls2 = "Walls2",
	Walls3 = "Walls3",
	Walls4 = "Walls4",
	Walls5 = "Walls5",
	Walls6 = "Walls6",
})
local LED = table.freeze({
	Dj = "dj",
	Wall = "wall",
	HaloE = "haloE",
	HaloN = "haloN",
	HaloW = "haloW",
	HaloS = "haloS",
	Inner = "inner",
	Corona = "corona",
	S53 = "s53",
	S68 = "s68",
	S98 = "s98",
	S122 = "s122",
	S146 = "s146",
})
local GROUP = table.freeze({
	H89 = "h89",
	H115 = "h115",
	H139 = "h139",
	Pylon = "hpyl",
	Deck = "deck",
	Rout = "rout",
	Down = "down",
	Pyl66 = "pyl66",
	Pyl72 = "pyl72",
	Rim = "rim",
})

-- ECLIPSE's laser figures as beams per laser, in patterns.py's order (FAN24, FAN16, SHEET20, the runway pairs)
export type Fan = { { name: string, beams: number } }
local function fan(names: { string }, counts: { number }): Fan
	local out = {}
	for i, n in names do
		table.insert(out, { name = n, beams = counts[i] })
	end
	return out
end
local FAN_NAMES = { LASER.Booth1, LASER.Booth2, LASER.Booth3, LASER.Booth4, LASER.Stacks2, LASER.Stacks1 }
local BOOTHS = { LASER.Booth1, LASER.Booth2, LASER.Booth3, LASER.Booth4 }
local FAN24 = fan(FAN_NAMES, { 4, 4, 4, 4, 4, 4 })
local FAN16 = fan(FAN_NAMES, { 3, 3, 3, 3, 2, 2 })
local FAN16_RED = fan(FAN_NAMES, { 2, 2, 2, 2, 1, 1 })
local SHEET20 = fan(BOOTHS, { 5, 5, 5, 5 })
local GATE = { { LASER.Walls4, LASER.Walls6 }, { LASER.Walls3, LASER.Walls5 }, { LASER.Walls1, LASER.Walls2 } }
local MEET: Point = { x = 212, y = 170 }
local CROWN, SPREAD = 0.7, 1.3

-- the stadium
local FRONT_BLOCKS: { [number]: boolean } = { [0] = true, [1] = true, [6] = true, [7] = true }
local RINGS: { [string]: number } = { h89 = 70, h115 = 105, h139 = 140, hpyl = 190 }
local PYLON = GROUP.Pylon
local PYLON_R, ONE_R, TIGHT_R, MEET_R = 190, 120, 100, 30
local PYLON_TURN = 6
local ONE_TURN: { [string]: number } = { h89 = -7.5, h115 = 0, h139 = 7.5 }
local SPIRAL_TURN: { [string]: number } = { h89 = 0, h115 = 4, h139 = 8 }
local HK: { [string]: number } = { h89 = 3, h115 = 4, h139 = 5, hpyl = 6 }
local DECK, DOWN, PYL66, PYL72 = GROUP.Deck, GROUP.Down, GROUP.Pyl66, GROUP.Pyl72
local RED_FADE_TICKS = 32

export type Beam = { role: string, level: number }
export type Tint = { role: string, share: number, level: number }
export type HeadOut = { x: number, y: number, role: string, level: number }
export type St = {
	L: { [number]: { Beam } },
	H: { [number]: HeadOut },
	S: { [number]: number },
	P: { [number]: Tint },
	E: { [string]: Tint },
}
export type Look = (Site) -> Point
export type Pick = (Site) -> Tint?

local function new(): St
	return { L = {}, H = {}, S = {}, P = {}, E = {} }
end

local function clamp(x: number, a: number?, b: number?): number
	return math.max(a or 0, math.min(b or 1, x))
end

local function fade(t: number, t0: number): number
	return clamp((t - t0) / RED_FADE_TICKS)
end

-- Python's round(x, n) for the spec's step tables (no value of theirs sits on a tie)
local function round(x: number, n: number): number
	local k = 10 ^ n
	return math.floor(x * k + 0.5) / k
end

local function tint(role: string, level: number): Tint
	return { role = role, share = 0, level = level }
end

local function put(st: St, i: number, role: string, level: number, n: number)
	local list = st.L[i]
	if list == nil then
		list = {}
		st.L[i] = list
	end
	for _ = 1, n do
		table.insert(list, { role = role, level = level })
	end
end

local function lid(rig: VenueRig, name: string): number
	for i, l in rig.lasers do
		if l.id == name then
			return i
		end
	end
	error("CoordOracle: no laser " .. name)
end

-- ---------- ECLIPSE figures ----------
local function eFan(st: St, rig: VenueRig, f: Fan, role: string, level: number, pick: ((number) -> boolean)?)
	local j = 0
	for _, e in f do
		local i = lid(rig, e.name)
		for _ = 1, e.beams do
			if pick == nil or pick(j) then
				put(st, i, role, level, 1)
			end
			j += 1
		end
	end
end

local function eGate(st: St, rig: VenueRig, r: number, role: string, level: number, n: number)
	for _, name in GATE[r] do
		put(st, lid(rig, name), role, level, n)
	end
end

local function eRung(st: St, rig: VenueRig, r: number, role: string, level: number)
	-- rows 1 and 2 fire two beams across the room; row 3 is a two-beam gate
	eGate(st, rig, r, role, level, 2)
end

local function eFence(st: St, rig: VenueRig, names: { string }, role: string, level: number)
	for _, name in names do
		put(st, lid(rig, name), role, level, 1)
	end
end

local function eAllLasers(st: St, rig: VenueRig, role: string, level: number)
	for i in rig.lasers do
		put(st, i, role, level, 1)
	end
end

local function lCols(h: Site): Point
	return { x = h.x, y = h.y }
end

local function scaled(rig: VenueRig, k: number): Look
	local c = rig.centre
	return function(h: Site): Point
		return { x = c.x + k * (h.x - c.x), y = c.y + k * (h.y - c.y) }
	end
end

local function mix2(a: Point, b: Point, g: number): Point
	return { x = a.x + (b.x - a.x) * g, y = a.y + (b.y - a.y) * g }
end

-- looks alternate A, B every period ticks; over the last beat of each period every head sweeps to the next
local function sweep(lookA: Look, lookB: Look, t: number, period: number): Look
	local win = TICKS_PER_BEAT
	local ph = t % (2 * period)
	local q = ph % period
	local a, b = lookA, lookB
	if ph >= period then
		a, b = lookB, lookA
	end
	local g = if q >= period - win then (q - (period - win) + 1) / win else 0
	return function(h: Site): Point
		return mix2(a(h), b(h), g)
	end
end

local function heads(st: St, rig: VenueRig, look: Look, pick: Pick)
	for i, h in rig.heads do
		local r = pick(h)
		if r ~= nil then
			local p = look(h)
			st.H[i] = { x = p.x, y = p.y, role = r.role, level = r.level }
		end
	end
end

local function allPars(st: St, rig: VenueRig, v: Tint)
	for i in rig.pars do
		st.P[i] = v
	end
end

local function allStrobes(st: St, rig: VenueRig, level: number)
	for i in rig.strobes do
		st.S[i] = level
	end
end

local function led(st: St, rig: VenueRig, v: Tint, keys: { string }?)
	for _, k in keys or rig.led do
		st.E[k] = v
	end
end

local function fixed(v: Tint): Pick
	return function(_h: Site): Tint?
		return v
	end
end

-- ---------- stadium figures ----------
local function by(rig: VenueRig, group: string): { number }
	local out = {}
	for i, l in rig.lasers do
		if l.group == group then
			table.insert(out, i)
		end
	end
	return out
end

local function hoop(st: St, rig: VenueRig, group: string, sel: ((Site) -> boolean)?, role: string, level: number)
	for _, i in by(rig, group) do
		if sel == nil or sel(rig.lasers[i]) then
			put(st, i, role, level, 1)
		end
	end
end

local function deckfan(st: St, rig: VenueRig, sel: ((Site) -> boolean)?, role: string, level: number, n: number)
	for _, i in by(rig, DECK) do
		if sel == nil or sel(rig.lasers[i]) then
			put(st, i, role, level, n)
		end
	end
end

local function sIris(st: St, rig: VenueRig, role: string, level: number)
	for _, g in { PYL66, PYL72, DOWN } do
		hoop(st, rig, g, nil, role, level)
	end
end

local function pol(rig: VenueRig, r: number, b: number): Point
	local a = math.rad(b)
	return { x = rig.centre.x + r * math.cos(a), y = rig.centre.y + r * math.sin(a) }
end

local function pylonTurn(h: Site): number
	return if h.group == PYLON then PYLON_TURN * h.tier else 0
end

local function lookRings(rig: VenueRig, f: number): Look
	return function(h: Site): Point
		local r = RINGS[h.group] * (1 - f) + MEET_R * f
		return pol(rig, r, h.bearing + pylonTurn(h))
	end
end

local function lookOne(rig: VenueRig, radius: number): Look
	return function(h: Site): Point
		if h.group == PYLON then
			return pol(rig, PYLON_R, h.bearing + pylonTurn(h))
		end
		return pol(rig, radius, h.bearing + ONE_TURN[h.group])
	end
end

local function lookSpiral(rig: VenueRig): Look
	return function(h: Site): Point
		if h.group == PYLON then
			return pol(rig, PYLON_R, h.bearing + pylonTurn(h))
		end
		return pol(rig, RINGS[h.group], h.bearing + SPIRAL_TURN[h.group])
	end
end

local function fams(list: { Site }, f: (Site) -> Tint?): { [number]: Tint }
	local out = {}
	for i, x in list do
		local r = f(x)
		if r ~= nil then
			out[i] = r
		end
	end
	return out
end

local function isFront(x: Site): boolean
	return FRONT_BLOCKS[x.block] == true
end

return table.freeze({
	Role = ROLE,
	Kind = KIND,
	Laser = LASER,
	Led = LED,
	Group = GROUP,
	TICKS_PER_BEAT = TICKS_PER_BEAT,
	TICKS_PER_BAR = TICKS_PER_BAR,
	FAN_NAMES = FAN_NAMES,
	FAN24 = FAN24,
	FAN16 = FAN16,
	FAN16_RED = FAN16_RED,
	SHEET20 = SHEET20,
	GATE = GATE,
	MEET = MEET,
	CROWN = CROWN,
	SPREAD = SPREAD,
	HK = HK,
	PYLON = PYLON,
	ONE_R = ONE_R,
	TIGHT_R = TIGHT_R,
	fan = fan,
	new = new,
	clamp = clamp,
	fade = fade,
	round = round,
	tint = tint,
	put = put,
	lid = lid,
	eFan = eFan,
	eGate = eGate,
	eRung = eRung,
	eFence = eFence,
	eAllLasers = eAllLasers,
	lCols = lCols,
	scaled = scaled,
	mix2 = mix2,
	sweep = sweep,
	heads = heads,
	fixed = fixed,
	allPars = allPars,
	allStrobes = allStrobes,
	led = led,
	fams = fams,
	isFront = isFront,
	by = by,
	hoop = hoop,
	deckfan = deckfan,
	sIris = sIris,
	pol = pol,
	lookRings = lookRings,
	lookOne = lookOne,
	lookSpiral = lookSpiral,
})
