--!strict
-- GUST overhead equipment, upper U,V metres. Each route owns its stock
-- between shared fitting centres. Terminals owns the equipment connections.
local N = require("./DataCentreNative")
local R = require("./DataCentreKitRacks")
local Routes = require("./DataCentreNetworkLayout")
local Terminals = require("./DataCentreNetworkTerminals")
local Supports = require("./DataCentreNetworkSupports")
local Union = require("./DataCentreUnion")
local P, K, SCALE = N.P, N.Kit, N.MetresPerStud
local S = Routes.Service
local DETAIL = table.freeze({ decor = true, CastShadow = false })
local MAIN: Terminals.Profile =
	table.freeze({ bus = 0.13, depth = 0.074, ladder = 0.136, pipe = 0.04, vertical = 0.10, socket = 0.152 })
local BRANCH: Terminals.Profile =
	table.freeze({ bus = 0.072, depth = 0.058, ladder = 0.078, pipe = 0.018, vertical = 0.072, socket = 0.088 })
local JACKET = 0.044
local RAIL = 0.011
local RUNG_PITCH = 0.26
local LUG = 0.009
type Cache = { [string]: BasePart }
type Span = Routes.Span
type ParentMap = { [string]: Instance }

local function water(id: string): boolean
	return id == S.Supply or id == S.Return
end

-- Repeated open cassettes. Stamp the folded cheeks and rungs as one
-- finish, then lay the exposed ivory bundle against the rung tops.
local function ladder(parent: Instance, cache: Cache, span: Span, length: number, yaw: number)
	local section = if span.main then MAIN else BRANCH
	local width, depth = section.ladder, section.depth
	local key = string.format("%.3f/%.3f", length, width)
	local die = cache[key]
	if not die then
		local parts: { BasePart } = {}
		local function metal(x: number, y: number, z: number, dx: number, dy: number, dz: number)
			local p = K.boxAt(
				nil,
				"Ladder",
				x / SCALE,
				y / SCALE,
				z / SCALE,
				dx / SCALE,
				dy / SCALE,
				dz / SCALE,
				0,
				P.Stainless,
				DETAIL
			)
			p.CanQuery = false
			table.insert(parts, p)
		end
		for _, side in { -1, 1 } do
			metal(0, side * (width - RAIL) / 2, 0, length, RAIL, depth)
		end
		local count = math.ceil(length / RUNG_PITCH)
		for i = 1, count do
			metal(
				((i - 0.5) / count - 0.5) * length,
				0,
				(RAIL - depth) / 2,
				math.min(length, 2 * RAIL),
				width - 2 * RAIL,
				RAIL
			)
		end
		die = Union.join(parts)
		cache[key] = die
	end
	local a, b = span.a, span.b
	local u, v = (a.u + b.u) / 2, (a.v + b.v) / 2
	local tray = die:Clone()
	tray.CFrame = N.cf(u, v, a.h, yaw) * die.CFrame
	tray.Parent = parent
	N.boxAt(parent, "Bundle", u, v, a.h - depth / 2 + 2 * RAIL, length, JACKET, 2 * RAIL, yaw, P.Ceramic, DETAIL)
end

-- Straight rectangular sections finish inside the socket at each turn.
-- The vertical shoes line up with the terminals' keyed taps.
local function bus(parent: Instance, span: Span)
	local a, b = span.a, span.b
	local section = if span.main then MAIN else BRANCH
	local metal = if span.id == S.A then P.Grate else P.Fin
	if a.h ~= b.h then
		local fibre = span.id == S.Fibre
		local width = if fibre then JACKET else section.vertical
		-- At the two roof buses the keyed tap occupies the entire foot.
		local bottom, top = math.min(a.h, b.h), math.max(a.h, b.h)
		if bottom == N.Plan.heights.rows[2] then
			bottom += R.End.Tongue
		end
		N.boxAt(
			parent,
			if fibre then "Jacket" else "Drop",
			a.u,
			a.v,
			(bottom + top) / 2,
			width,
			width,
			top - bottom,
			0,
			if fibre then P.Ceramic else metal,
			DETAIL
		)
		return
	end
	local x, y, z = N.xyz(a.u, a.v, a.h)
	local u, v = N.xyz(b.u, b.v, b.h)
	local half = section.depth / (2 * SCALE)
	K.run(
		parent,
		if span.main then "Busway" else "Branch",
		{ { x, y }, { u, v } },
		{ across = section.bus / SCALE, z0 = z - half, z1 = z + half },
		metal,
		DETAIL
	)
end

local function spanStock(parent: Instance, cache: Cache, span: Span)
	local a, b = span.a, span.b
	local section = if span.main then MAIN else BRANCH
	if water(span.id) then
		N.tube(
			parent,
			if span.main then "Main" else "Pipe",
			a.u,
			a.v,
			a.h,
			b.u,
			b.v,
			b.h,
			section.pipe,
			P.Stainless,
			DETAIL
		)
	elseif span.id == S.Fibre and a.h == b.h then
		ladder(parent, cache, span, math.abs(a.u - b.u) + math.abs(a.v - b.v), if a.u == b.u then 90 else 0)
	else
		bus(parent, span)
	end
end

-- A tee takes the larger incoming section. Rounded water elbows and
-- insulated junction boxes enclose the intersecting square-cut ends.
local function fitting(parent: Instance, node: Routes.Node, main: boolean, above: boolean)
	local p, id = node.at, node.id
	local name = if node.kind == Routes.Kind.Bend
		then "Elbow"
		elseif node.kind == Routes.Kind.Tee then "Tee"
		else "Cross"
	if water(id) then
		local size = if main then 0.098 else 0.05
		local pipe = N.boxAt(parent, name, p.u, p.v, p.h, size, size, size, 0, P.Fin, DETAIL) :: Part
		pipe.Shape = Enum.PartType.Ball
	else
		local section = if main then MAIN else BRANCH
		local w = section.socket
		local depth = section.depth + 2 * LUG
		N.boxAt(parent, name, p.u, p.v, p.h, w, w, depth, 0, P.Hood, DETAIL)
		-- Removable access lid opposite the drop, keyed like the bus tracer.
		local finish = if id == S.Fibre then P.Fin elseif id == S.A then P.Stainless else P.Brass
		local z = p.h + (if above then -1 else 1) * (depth / 2 + LUG / 4)
		N.boxAt(parent, "Lid", p.u, p.v, z, w - LUG * 2, w - LUG * 2, LUG / 2, 0, finish, DETAIL)
	end
end

-- Restrained identification bands at service intervals. The power feeds
-- follow the two tracer finishes used on the cabinet roofs.
local function bands(parent: Instance, span: Span)
	local a, b = span.a, span.b
	if a.h ~= b.h or span.id == S.Fibre then
		return
	end
	local length = math.abs(a.u - b.u) + math.abs(a.v - b.v)
	if length < 0.45 then
		return
	end
	local count = math.ceil(length / 3.6)
	local section = if span.main then MAIN else BRANCH
	local coolant = water(span.id)
	local finish = if span.id == S.A then P.Stainless elseif span.id == S.Supply then P.Ceramic else P.Brass
	local along = a.v == b.v
	local half = if span.main then 0.026 else 0.014
	for i = 1, count do
		local t = (i - 0.5) / count
		local u, v = a.u + t * (b.u - a.u), a.v + t * (b.v - a.v)
		if coolant then
			local du, dv = if along then half else 0, if along then 0 else half
			N.tube(parent, "Band", u - du, v - dv, a.h, u + du, v + dv, a.h, section.pipe + 0.004, finish, DETAIL)
		else
			N.boxAt(
				parent,
				"Band",
				u,
				v,
				a.h,
				2 * half,
				section.bus + LUG,
				section.depth + LUG,
				if along then 0 else 90,
				finish,
				DETAIL
			)
		end
	end
end

local function build(parent: Instance)
	local graph = Routes.build()
	local lines: ParentMap = {}
	local mains: { [Routes.Point]: boolean } = {}
	local above: { [Routes.Point]: boolean } = {}
	local cache: Cache = {}
	for _, span in graph.spans do
		local group = lines[span.id]
		if not group then
			group = N.model(parent, span.id)
			lines[span.id] = group
		end
		if span.main then
			mains[span.a] = true
			mains[span.b] = true
		end
		if span.a.h ~= span.b.h then
			above[if span.a.h < span.b.h then span.a else span.b] = true
		end
		spanStock(group, cache, span)
		bands(group, span)
	end
	for _, die in cache do
		die:Destroy()
	end
	for _, node in graph.nodes do
		fitting(lines[node.id], node, mains[node.at] == true, above[node.at] == true)
	end
	Supports.build(N.model(parent, "Supports"), graph, MAIN.depth, MAIN.pipe)
	Terminals.build(parent, graph, MAIN, BRANCH, JACKET)
	for _, p in parent:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
end

return table.freeze({ build = build })
