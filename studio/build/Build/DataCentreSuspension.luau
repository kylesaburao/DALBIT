--!strict
-- GUST gallery shell, from the cradle shoes to the two roof pickups.
-- Decks carries the floor. Frame carries the high crossheads and girders.
local N = require("./DataCentreNative")
local K = require("./DataCentreKitRooms")
local S = require("./DataCentreKitSuspension")
local Rounded = require("./DataCentreRounded")
local P, Kit, A, SCALE = N.P, N.Kit, N.Plan, N.MetresPerStud
local FLOOR = A.walkwayLevels.top
local MID = A.gallery_origin[2]
local TOP = A.heights.room[2]
local HEAD = TOP - K.Roof
local CEILING = HEAD - S.LiningDrop
local BOTH = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local TRIM = table.freeze({ decor = true, CastShadow = false })

local function forks(m: Model, x: number, y: number)
	for _, side in BOTH do
		local reach = if side > 0 then S.ForkOutward else S.ForkInward
		local depth = if side > 0 then S.OutwardDepth else S.InwardDepth
		local u = x + math.sign(x) * side * reach
		-- Kit.segment's local X is transverse to the plane of the fork.
		local brace = N.segment(m, "Fork", x, y, S.ForkBase, u, y, S.ForkTop, S.ForkSection, P.Fin, DECOR)
		brace.Size = Vector3.new(depth / SCALE, brace.Size.Y, brace.Size.Z)
	end
end

local function hanger(m: Model, r: { number })
	local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local base = A.heights.room[1]
	N.box(m, "Shoe", r[1], r[2], A.heights.hangers[1], r[3], r[4], base, P.Grate)
	N.boxAt(m, "Hanger", x, y, (base + S.ShaftTop) / 2, S.ShaftWidth, S.ShaftDepth, S.ShaftTop - base, 0, P.Grate)
	for _, z in S.Plates do
		N.boxAt(m, "Sleeve", x, y, z, S.PlateWidth, S.PlateDepth, S.PlateHeight, 0, P.Stainless)
		for _, s in BOTH do
			N.boxAt(m, "LockBand", x, y, z + s * S.BandOffset, S.BandWidth, S.BandDepth, S.BandHeight, 0, P.Grate, TRIM)
		end
	end
	N.boxAt(m, "Shoulder", x, y, S.ShoulderLift, S.ShoulderWidth, S.ShoulderDepth, S.ShoulderHeight, 0, P.Grate, DECOR)
	for _, a in BOTH do
		for _, b in BOTH do
			local v, h = y + a * S.BoltOffset, S.Plates[3] + b * S.BoltOffset
			N.tube(m, "Bolt", x - S.BoltLength / 2, v, h, x + S.BoltLength / 2, v, h, S.BoltRadius, P.Fin, TRIM)
		end
	end
	forks(m, x, y)
end

local function roof(m: Model)
	local room = A.room
	local w, l = (room[3] - room[1]) / S.Stretch, room[4] - room[2]
	Rounded.slab(m, "Roof", HEAD, TOP, l, w, S.RoofRadius, P.Grate)
	Rounded.slab(m, "CoveLine", HEAD - S.OakTop, HEAD, S.LightLength, S.LightWidth, S.LightRadius, P.Glow, TRIM)
	Rounded.slab(m, "Fascia", HEAD - S.LiningTop, HEAD - S.OakTop, S.OakLength, S.OakWidth, S.RoofRadius, P.Oak, DECOR)
	Rounded.slab(
		m,
		"Soffit",
		CEILING,
		HEAD - S.LiningTop,
		S.LiningLength,
		S.LiningWidth,
		S.LiningRadius,
		P.Stone,
		DECOR
	)
end

local function glazing(m: Model)
	local _, _, low = N.xyz(0, 0, FLOOR)
	local _, _, high = N.xyz(0, 0, CEILING)
	for _, flank in BOTH do
		local points = {}
		for _, p in S.curtain(flank, A.gallery.portal, A.gallery.north_portal) do
			local u, v = N.xyz(p[1], MID + p[2], 0)
			table.insert(points, { u, v })
		end
		Kit.run(m, "Glass", points, { across = S.GlassDepth / SCALE, z0 = low, z1 = high }, P.Glass)
		-- Sink the post feet and heads into the pan and lining clear of the glass end faces.
		local socket = Kit.Detail.COPLANAR_SET * SCALE
		local x = flank * S.GlassSide
		for i = -K.DeskCount, K.DeskCount do
			local y = MID + i * S.GlassStraight / K.DeskCount
			N.boxAt(
				m,
				"Mullion",
				x,
				y,
				(FLOOR + CEILING) / 2,
				S.MullionWidth,
				S.MullionDepth,
				CEILING - FLOOR + 2 * socket,
				0,
				P.Grate
			)
		end
	end
end

local function build(m: Model)
	for _, r in A.hangers do
		hanger(m, r)
	end
	roof(m)
	glazing(m)
end

return table.freeze({ build = build, Ceiling = CEILING })
