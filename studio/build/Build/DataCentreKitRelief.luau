--!strict
-- Sand-table artwork. Source rectangles are GUST U,V metres, blocks are
-- metres above the glass. Exaggerate height so the rows read at arm's length.
local L = require("./DataCentreLayout")
local Deck = require("./DataCentreDeckLayout")
local Network = require("./DataCentreNetworkLayout")

local View = table.freeze({ Command = "Command", West = "West", East = "East" })
local K = { View = View }
export type Block = { x: number, y: number, z: number, w: number, d: number, h: number, yaw: number }
export type Panel = { rows: { Block }, landmarks: { Block }, traces: { Block }, border: { Block }, pin: Block? }
type Rect = Deck.Rect
type Projection = { bounds: Rect, x: number, scale: number, turn: boolean }

-- Main runs sit above the row caps. The locator stands above every layer.
local ROW, PLANT, CORE = 0.024, 0.044, 0.068
local LINE, BRANCH, FRAME = 0.007, 0.005, 0.004
local PIN, HEAD = 0.082, 0.026
local GUTTER = 0.026
local site = Deck.bounds(L.perimeter)

local function project(p: Projection, u: number, v: number): (number, number)
	local r = p.bounds
	local x = (u - (r[1] + r[3]) / 2) * p.scale
	local y = (v - (r[2] + r[4]) / 2) * p.scale
	if p.turn then
		return -y, x
	end
	return p.x + x, y
end

local function stock(x: number, y: number, w: number, d: number, base: number, h: number, yaw: number): Block
	return { x = x, y = y, z = base + h / 2, w = w, d = d, h = h, yaw = yaw }
end

local function footprint(out: { Block }, p: Projection, r: Rect, base: number, h: number)
	local b = p.bounds
	local u, v = math.max(b[1], r[1]), math.max(b[2], r[2])
	local a, c = math.min(b[3], r[3]), math.min(b[4], r[4])
	local w, d = (a - u) * p.scale, (c - v) * p.scale
	-- Discard edge slivers smaller than one etched line.
	if math.min(w, d) >= FRAME then
		local x, y = project(p, (u + a) / 2, (v + c) / 2)
		table.insert(out, stock(x, y, w, d, base, h, if p.turn then 90 else 0))
	end
end

local function services(out: { Block }, p: Projection, graph: Network.Graph, service: string)
	for _, span in graph.spans do
		local a, b = span.a, span.b
		if span.id == service and a.h == b.h then
			local half = (if span.main then LINE else BRANCH) / (2 * p.scale)
			footprint(out, p, {
				math.min(a.u, b.u) - half,
				math.min(a.v, b.v) - half,
				math.max(a.u, b.u) + half,
				math.max(a.v, b.v) + half,
			}, ROW, LINE)
		end
	end
end

local function walks(out: { Block }, p: Projection, apron: Rect)
	-- Short links are real joints, not crop slivers. Lap the ends into the
	-- adjoining deck or lounge when a link is thinner than one etched line.
	local function walk(r: Rect)
		local x, y = project(p, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2)
		local w, d = (r[3] - r[1]) * p.scale, (r[4] - r[2]) * p.scale
		table.insert(out, stock(x, y, math.max(w, FRAME), math.max(d, FRAME), ROW, LINE, 0))
	end
	for _, r in L.walkwayDecks do
		walk(r)
	end
	walk(apron)
	walk(L.stairs) -- includes the central landing
	walk(L.bridges[2])

	-- The taller, rotated core masks the lobby plate at the exact diagonal
	-- sill. Split the gallery edge around its suspension fork.
	local n = L.northLanding
	local r = L.bridges[1]
	walk({ r[1], n[3][2], r[3], r[4] })
	walk({ r[1], r[2], n[2][1], n[3][2] })
	walk({ n[5][1], r[2], r[3], n[4][2] })
end

local function overview(panel: Panel, p: Projection, apron: Rect)
	local a, b, c = L.corePolygon[1], L.corePolygon[2], L.corePolygon[3]
	local x, y = project(p, (a[1] + c[1]) / 2, (a[2] + c[2]) / 2)
	local du, dv = b[1] - a[1], b[2] - a[2]
	local side = math.sqrt(du * du + dv * dv) * p.scale
	table.insert(panel.landmarks, stock(x, y, side, side, 0, CORE, math.deg(math.atan2(dv, du))))
	footprint(panel.landmarks, p, L.room, 0, PLANT)
	for _, cafe in L.cafes do
		footprint(panel.landmarks, p, Deck.bounds(cafe.footprint), ROW, PLANT - ROW)
	end
	walks(panel.traces, p, apron)
end

local function draw(p: Projection, graph: Network.Graph, apron: Rect, service: string?, u: number?, v: number?): Panel
	local panel: Panel = { rows = {}, landmarks = {}, traces = {}, border = {} }
	for _, r in L.rows do
		footprint(panel.rows, p, r, 0, ROW)
	end
	for _, polygon in { L.plant.A, L.plant.B, L.plant.Cooling } do
		footprint(panel.landmarks, p, Deck.bounds(polygon), 0, PLANT)
	end
	if service ~= nil then
		services(panel.traces, p, graph, service)
	else
		overview(panel, p, apron)
	end
	if u ~= nil and v ~= nil then
		local x, y = project(p, u, v)
		panel.pin = stock(x, y, HEAD, HEAD, 0, PIN, 45)
	end
	local r = p.bounds
	local x, y = project(p, r[3], r[4])
	local w, d = math.abs(x - p.x), math.abs(y)
	for _, sign in { -1, 1 } do
		table.insert(panel.border, stock(p.x, sign * (d + FRAME / 2), w * 2, FRAME, 0, FRAME, 0))
		table.insert(panel.border, stock(p.x + sign * (w + FRAME / 2), 0, FRAME, d * 2 + FRAME * 2, 0, FRAME, 0))
	end
	return panel
end

local function half(view: string): (Rect, string)
	if view == View.West then
		return { site[1], site[2], 0, site[4] }, Network.Service.Supply
	end
	assert(view == View.East, "DataCentreKitRelief: unknown sector " .. view)
	return { 0, site[2], site[3], site[4] }, Network.Service.B
end

function K.panels(view: string, width: number, depth: number, u: number, v: number, apron: Rect): { Panel }
	local graph = Network.build()
	local w, d = width - 2 * FRAME, depth - 2 * FRAME
	if view ~= View.Command then
		local r, service = half(view)
		local scale = math.min(w / (r[4] - r[2]), d / (r[3] - r[1]))
		return { draw({ bounds = r, x = 0, scale = scale, turn = true }, graph, apron, service, u, v) }
	end
	-- The centre keeps the whole site in proportion. The side windows zoom
	-- to the source plant and its adjacent branches at the same orientation.
	local scale = d / (site[4] - site[2])
	local middle = scale * (site[3] - site[1])
	local inset = (w - middle) / 2 - GUTTER
	local panels = { draw({ bounds = site, x = 0, scale = scale, turn = false }, graph, apron, nil, u, v) }
	for _, sector in { View.West, View.East } do
		local r, service = half(sector)
		local zoom = inset / (r[3] - r[1])
		local plant = Deck.bounds(if sector == View.West then L.plant.Cooling else L.plant.B)
		local bottom = math.clamp((plant[2] + plant[4] - d / zoom) / 2, r[2], r[4] - d / zoom)
		r[2], r[4] = bottom, bottom + d / zoom
		local x = math.sign(r[1] + r[3]) * (w - inset) / 2
		table.insert(panels, draw({ bounds = r, x = x, scale = zoom, turn = false }, graph, apron, service))
	end
	return panels
end

return table.freeze(K)
