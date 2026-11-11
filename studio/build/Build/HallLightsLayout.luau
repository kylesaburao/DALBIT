--!strict
-- The entrance hall's mix-driven light fixtures as plain data (brief 61 items 130 and 131;
-- docs/detail-notes/61/hall-lights.md): the pieces Build/HallLights makes into parts. Pure: no Roblox API; every size
-- comes in (Gear, from Kit.HallLights) and every place in plan studs (x east, y north, z up).
-- Three elements, each a Model of its own (Gear.Names.Model): Wash, a lit strip against the booth console's north kick
-- with two hidden carriers each tilted down and holding one light; Kerb, a lit strip in segments along the water-facing
-- face of each hall-side kerb; Cans, a grid of cans in the soffit each holding one light. reserve(site, gear) lists the
-- keep-out volumes (the stone cubes standing in the channels, each a column from the water to the cube's top); place
-- puts the pieces and asserts that none enters a volume and that every can is at least Gear.CanServiceClear from every
-- ceiling service point, so the clearances hold by construction and the assertions never fire.
-- A piece is a Box or a Disc (a vertical cylinder: sa and sb its diameter, sz its height) centred on x, y, z; `pitch`
-- turns it about its x axis (degrees, its north end rises); `light` names the Kit.Light entry it carries; `segment` is a
-- kerb strip's number, 1 nearest the booth.
--   HallLightsLayout.Shape, .Role                        -- piece shapes and finish roles
--   HallLightsLayout.servicePoints(origin, pitch, extent) -> {Point}   -- the ceiling service grid inside a square plate
--   HallLightsLayout.siteOf(plan, detail) -> Site        -- from Plan and Kit.Detail
--   HallLightsLayout.reserve(site) -> {Volume}
--   HallLightsLayout.place(site, gear, keepOuts) -> {Element}
--   HallLightsLayout.boundsOf(piece) -> Volume
--   HallLightsLayout.fingerprint(element) -> number      -- the checksum of the element's sorted piece lines
-- Allocation: each call builds its tables. State: none. ModuleScript at ServerStorage.DalbitBuild.Build.HallLightsLayout.
-- Mirror of studio/build/Build/HallLightsLayout.luau. Test: studio/build/tests/hall_gear.luau.
local Snapshot = require("../Snapshot")

export type Rect = { number }
export type Point = { number }
export type Site = {
	-- Plan.DJ_CONSOLE, the plinth's top (Plan.Z_MAIN + Plan.DJ_PLINTH), and Kit.Detail's KICK_H and KICK_D
	console: Rect,
	zPlinth: number,
	kickH: number,
	kickD: number,
	-- Plan.CHANNELS, Plan.Z_MAIN, Plan.CHANNEL_DROP, Kit.Detail.KERB, Plan.CHANNEL_CUBES and the tallest cube's rise
	channels: { Rect },
	zFloor: number,
	drop: number,
	kerb: number,
	cubes: { Rect },
	cubeRise: number,
	-- the first and last of Plan.CHANNEL_CUBE_Y: the kerb strips run between them
	runY0: number,
	runY1: number,
	-- Plan.Z_SOFFIT and the ceiling service points
	zSoffit: number,
	services: { Point },
}
-- The Plan and Kit.Detail values the site is made from
export type PlanLike = {
	DJ_CONSOLE: Rect,
	Z_MAIN: number,
	DJ_PLINTH: number,
	CHANNELS: { Rect },
	CHANNEL_DROP: number,
	CHANNEL_CUBES: { Rect },
	CHANNEL_CUBE_Y: { number },
	Z_SOFFIT: number,
	PLATE: number,
}
export type DetailLike = {
	KICK_H: number,
	KICK_D: number,
	KERB: number,
	CUBE_LOW: number,
	CUBE_HIGH: number,
	SERVICE_ORIGIN: number,
	SERVICE_PITCH: number,
}
export type Volume = { id: string, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number }
export type Piece = {
	id: string,
	element: string,
	name: string,
	shape: string,
	role: string,
	x: number,
	y: number,
	z: number,
	sa: number,
	sb: number,
	sz: number,
	pitch: number,
	light: string?,
	segment: number?,
}
export type Element = { name: string, pieces: { Piece } }
export type Names = {
	Model: { Wash: string, Kerb: string, Cans: string },
	Part: { Strip: string, Carrier: string, Kerb: string, Can: string },
}
-- Kit.HallLights' fields this reads
export type Gear = {
	WashInset: number,
	WashLip: number,
	WashT: number,
	WashCarriers: number,
	WashTilt: number,
	KerbSegments: number,
	KerbGap: number,
	KerbT: number,
	CanCols: number,
	CanRows: number,
	CanPitch: number,
	CanY0: number,
	CanR: number,
	CanDepth: number,
	CanServiceClear: number,
	CarrierT: number,
	Names: Names,
}

local HallLightsLayout = {}

HallLightsLayout.Shape = table.freeze({ Box = "Box", Disc = "Disc" })
HallLightsLayout.Role = table.freeze({ Glow = "Glow", Housing = "Housing", Carrier = "Carrier" })
local SHAPE, ROLE = HallLightsLayout.Shape, HallLightsLayout.Role
-- the Kit.Light entries the fixtures carry
HallLightsLayout.Light = table.freeze({ Can = "HallCan", Wash = "HallBoothWash" })
-- float tolerance in studs
local EPS = 1e-6
local HALF = 0.5

function HallLightsLayout.servicePoints(origin: number, pitch: number, extent: number): { Point }
	local out: { Point } = {}
	local n = math.floor((extent - origin) / pitch)
	for j = 0, n do
		for i = 0, n do
			table.insert(out, { origin + i * pitch, origin + j * pitch })
		end
	end
	return out
end

function HallLightsLayout.siteOf(plan: PlanLike, detail: DetailLike): Site
	local cubeY = plan.CHANNEL_CUBE_Y
	return {
		console = plan.DJ_CONSOLE,
		zPlinth = plan.Z_MAIN + plan.DJ_PLINTH,
		kickH = detail.KICK_H,
		kickD = detail.KICK_D,
		channels = plan.CHANNELS,
		zFloor = plan.Z_MAIN,
		drop = plan.CHANNEL_DROP,
		kerb = detail.KERB,
		cubes = plan.CHANNEL_CUBES,
		cubeRise = math.max(detail.CUBE_LOW, detail.CUBE_HIGH),
		runY0 = cubeY[1],
		runY1 = cubeY[#cubeY],
		zSoffit = plan.Z_SOFFIT,
		services = HallLightsLayout.servicePoints(detail.SERVICE_ORIGIN, detail.SERVICE_PITCH, plan.PLATE),
	}
end

function HallLightsLayout.reserve(site: Site): { Volume }
	local out: { Volume } = {}
	for i, c in site.cubes do
		table.insert(out, {
			id = "Cube" .. i,
			x0 = c[1],
			y0 = c[2],
			z0 = site.zFloor - site.drop,
			x1 = c[3],
			y1 = c[4],
			z1 = site.zFloor + site.cubeRise,
		})
	end
	return out
end

function HallLightsLayout.boundsOf(p: Piece): Volume
	local ex, ey, ez = p.sa / 2, p.sb / 2, p.sz / 2
	if p.pitch ~= 0 then
		local t = math.rad(p.pitch)
		local c, s = math.abs(math.cos(t)), math.abs(math.sin(t))
		ey, ez = (p.sb * c + p.sz * s) / 2, (p.sb * s + p.sz * c) / 2
	end
	return { id = p.id, x0 = p.x - ex, y0 = p.y - ey, z0 = p.z - ez, x1 = p.x + ex, y1 = p.y + ey, z1 = p.z + ez }
end

local function overlaps(a: Volume, b: Volume): boolean
	return a.x0 < b.x1 - EPS
		and b.x0 < a.x1 - EPS
		and a.y0 < b.y1 - EPS
		and b.y0 < a.y1 - EPS
		and a.z0 < b.z1 - EPS
		and b.z0 < a.z1 - EPS
end
HallLightsLayout.overlaps = overlaps

local function piece(
	element: string,
	index: number,
	name: string,
	shape: string,
	role: string,
	at: { number },
	size: { number },
	extra: { pitch: number?, light: string?, segment: number? }
): Piece
	return {
		id = element .. "." .. name .. index,
		element = element,
		name = name,
		shape = shape,
		role = role,
		x = at[1],
		y = at[2],
		z = at[3],
		sa = size[1],
		sb = size[2],
		sz = size[3],
		pitch = if extra.pitch ~= nil then extra.pitch else 0,
		light = extra.light,
		segment = extra.segment,
	}
end

-- The wash: a strip against the north kick's face in its recess, and the carriers just north of it.
local function wash(site: Site, g: Gear): { Piece }
	local c = site.console
	local M, P = g.Names.Model.Wash, g.Names.Part
	local x0, x1 = c[1] + g.WashInset, c[3] - g.WashInset
	local yKick = c[4] - site.kickD
	local h = site.kickH - g.WashLip
	local zMid = site.zPlinth + h / 2
	local out = {
		piece(
			M,
			1,
			P.Strip,
			SHAPE.Box,
			ROLE.Glow,
			{ (x0 + x1) / 2, yKick + g.WashT / 2, zMid },
			{ x1 - x0, g.WashT, h },
			{}
		),
	}
	local cell = (x1 - x0) / g.WashCarriers
	for i = 1, g.WashCarriers do
		table.insert(
			out,
			piece(
				M,
				i,
				P.Carrier,
				SHAPE.Box,
				ROLE.Carrier,
				{ x0 + (i - HALF) * cell, yKick + g.WashT + g.CarrierT / 2, zMid },
				{ g.CarrierT, g.CarrierT, g.CarrierT },
				{ pitch = -g.WashTilt, light = HallLightsLayout.Light.Wash }
			)
		)
	end
	return out
end

-- The kerb strips: on each channel's hall-side kerb's water-facing face from the water up to the floor, in segments
-- from the booth's end.
local function kerbs(site: Site, g: Gear): { Piece }
	local M, P = g.Names.Model.Kerb, g.Names.Part
	local out: { Piece } = {}
	local len = (site.runY1 - site.runY0) / g.KerbSegments
	local zMid = site.zFloor - site.drop / 2
	local n = 0
	for i, ch in site.channels do
		-- the first channel's east kerb and the last's west kerb face the hall across the water
		local east = i == 1
		local face = if east then ch[3] - site.kerb else ch[1] + site.kerb
		local x = if east then face - g.KerbT / 2 else face + g.KerbT / 2
		for k = 1, g.KerbSegments do
			n += 1
			local y0 = site.runY0 + (k - 1) * len + g.KerbGap / 2
			table.insert(
				out,
				piece(
					M,
					n,
					P.Kerb,
					SHAPE.Box,
					ROLE.Glow,
					{ x, y0 + (len - g.KerbGap) / 2, zMid },
					{ g.KerbT, len - g.KerbGap, site.drop },
					{ segment = k }
				)
			)
		end
	end
	return out
end

local function cans(site: Site, g: Gear): { Piece }
	local c = site.console
	local M, P = g.Names.Model.Cans, g.Names.Part
	local cx = (c[1] + c[3]) / 2
	local out: { Piece } = {}
	local n = 0
	for row = 1, g.CanRows do
		for col = 1, g.CanCols do
			n += 1
			table.insert(
				out,
				piece(M, n, P.Can, SHAPE.Disc, ROLE.Housing, {
					cx + (col - (g.CanCols + 1) / 2) * g.CanPitch,
					g.CanY0 + (row - 1) * g.CanPitch,
					site.zSoffit - g.CanDepth / 2,
				}, { 2 * g.CanR, 2 * g.CanR, g.CanDepth }, { light = HallLightsLayout.Light.Can })
			)
		end
	end
	return out
end

function HallLightsLayout.place(site: Site, g: Gear, keepOuts: { Volume }): { Element }
	local M = g.Names.Model
	local elements: { Element } = {
		{ name = M.Wash, pieces = wash(site, g) },
		{ name = M.Kerb, pieces = kerbs(site, g) },
		{ name = M.Cans, pieces = cans(site, g) },
	}
	for _, e in elements do
		for _, p in e.pieces do
			local box = HallLightsLayout.boundsOf(p)
			for _, k in keepOuts do
				assert(not overlaps(box, k), "HallLightsLayout: " .. p.id .. " is inside the keep-out " .. k.id)
			end
			if p.light == HallLightsLayout.Light.Can then
				for _, s in site.services do
					local d = math.sqrt((p.x - s[1]) ^ 2 + (p.y - s[2]) ^ 2)
					assert(
						d >= g.CanServiceClear,
						"HallLightsLayout: " .. p.id .. " is too near a ceiling service point"
					)
				end
			end
		end
	end
	return elements
end

local function num(v: number): string
	local s = string.format("%.3f", v)
	if s == "-0.000" then
		return "0.000"
	end
	return s
end

local function lineOf(p: Piece): string
	return table.concat({
		p.name,
		p.shape,
		p.role,
		num(p.x),
		num(p.y),
		num(p.z),
		num(p.sa),
		num(p.sb),
		num(p.sz),
		num(p.pitch),
		if p.light ~= nil then p.light else "-",
		if p.segment ~= nil then tostring(p.segment) else "-",
	}, " ")
end

function HallLightsLayout.fingerprint(e: Element): number
	local lines: { string } = {}
	for _, p in e.pieces do
		table.insert(lines, lineOf(p))
	end
	table.sort(lines)
	return Snapshot.sum(table.concat(lines, "\n") .. "\n")
end

return table.freeze(HallLightsLayout)
