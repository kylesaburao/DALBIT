-- The ground district's sound (phase 5o; docs/detail-notes/5o-atmos/design.md): Kit.Sound.Outdoor's street zones
-- and the crossings' walk signal placed from DistrictPlan, and the street's client sound. District.build calls
-- DistrictSound.build(folder) last, after Traffic.build, when this module is present.
--   Traffic   along every street's centre line (DP.STREETS), at ear height over the road: a street run on past the
--             district (its core and extension) over its core, then each extension's points after every street's
--   Walla     along every sidewalk (DP.SIDEWALKS; one in DP.SIDEWALK_SPREADS over that extent, keeping the points on
--             the sidewalk), across the plaza's pieces (DP.PLAZAS) and the sunken market
--             (DP.SUNKEN, at its floor), and at the transit stop (DP.TRANSIT.shelter)
-- Points sit `far` apart (Kit.Audio.spread), SOUND_Z above their floor. They are grouped by Outdoor.cell: each cell
-- of a zone is a Model Sound_<zone>_<i>_<j> (Atomic, so a player streams in with the emitters it feeds) holding the
-- cell's hidden carriers and one player per sound wired to them (Kit.Audio), so a client holds the nearby cells only.
-- Crossings (Kit.Sound.Crossing): per signalled node a Model Crossing_<node> (Atomic) holding a carrier at each end
-- of each of its crosswalks (the curbs), tagged Crossing.tag with the attributes Node (its id) and Phase (the phase its
-- walk heads follow, from DP.GROUND.nodes), and one player of Crossing.sound, neither looping nor playing on its own,
-- wired to them; the street's client script plays it.
-- Last, a clone of the StreetSound template (RunContext Client) into folder.Traffic beside CarMotion, so it arrives
-- with the cars and the CarModel and DistrictPlan copies it requires, with Kit's values as attributes: per car hum i
-- HumAsset<i> and HumVolume<i>, HumMode by name, HumNear, HumFar (Kit.Sound.CarHum); CrossingTag and CrossingSteady
-- (Kit.Sound.Crossing). Every world height is DP.GROUND_Z + z, as Shophouse's.
-- Mirror of studio/context/DistrictSound.luau in the project folder (ServerStorage.DalbitContext.DistrictSound).
local CollectionService = game:GetService("CollectionService")
local DalbitBuild = require(script.Parent.BuildRoot)
local Kit = require(DalbitBuild.Kit)
local DP = require(script.Parent.DistrictPlan)
local N = require(game:GetService("ReplicatedStorage").DalbitSound.StreetSoundNames) -- the street sound names, one owner

local O = Kit.Sound.Outdoor
local CR = Kit.Sound.Crossing
local HUM = Kit.Sound.CarHum
local TR = DP.TRAFFIC
local GZ = DP.GROUND_Z
local EAR = Kit.Detail.SOUND_Z

local DistrictSound = {}
DistrictSound.ZONES = { "Traffic", "Walla" } -- built in this order

-- the plan z of a height z above the street
local function above(z)
	return GZ + z
end

-- Each zone's plan points {x, y, z}.
function DistrictSound.points()
	local traffic, walla = {}, {}
	local function add(list, pts)
		table.move(pts, 1, #pts, #list + 1, list)
	end
	local road = above(DP.GROUND.road_z + EAR)
	for _, st in DP.STREETS do
		add(traffic, Kit.Audio.spread(if st.core ~= nil then st.core else st.rect, O.Traffic.far, road))
	end
	-- the extensions last, so the district's own points and their order in each cell stay as they are
	for _, st in DP.STREETS do
		if st.extension ~= nil then
			add(traffic, Kit.Audio.spread(st.extension, O.Traffic.far, road))
		end
	end
	local street = above(DP.LEVELS.street + EAR)
	local spreads = {}
	for _, row in DP.SIDEWALK_SPREADS do
		spreads[row[1]] = { row[2], row[3], row[4], row[5] }
	end
	for i, r in DP.SIDEWALKS do
		local whole = spreads[i]
		if whole == nil then
			add(walla, Kit.Audio.spread(r, O.Walla.far, street))
			continue
		end
		for _, p in Kit.Audio.spread(whole, O.Walla.far, street) do
			if p[1] >= r[1] and p[1] <= r[3] and p[2] >= r[2] and p[2] <= r[4] then
				table.insert(walla, p)
			end
		end
	end
	for _, name in { "stone", "forecourt", "south", "east", "pocket_park" } do
		add(walla, Kit.Audio.spread(DP.PLAZAS[name], O.Walla.far, street))
	end
	add(walla, Kit.Audio.spread(DP.SUNKEN.rect, O.Walla.far, above(DP.SUNKEN.z + EAR)))
	local s = DP.TRANSIT.shelter
	table.insert(walla, { (s[1] + s[3]) / 2, (s[2] + s[4]) / 2, street })
	return { Traffic = traffic, Walla = walla }
end

-- Each signalled node's crossing carriers: {id, phase, points = {x, y, z}}, a point at the middle of each short side
-- of each crosswalk (its ends at the curbs); the phase its walk heads follow.
function DistrictSound.crossings()
	local out = {}
	local z = above(DP.LEVELS.street + EAR)
	for _, nd in DP.NODES do
		if nd.signal then
			local phase = nil
			for _, pole in DP.GROUND.nodes[nd.id].poles do
				for _, h in pole.heads do
					if h[1] == "ped" then
						assert(phase == nil or phase == h[10], "DistrictSound: node " .. nd.id .. "'s walk heads differ")
						phase = h[10]
					end
				end
			end
			assert(phase, "DistrictSound: signalled node " .. nd.id .. " has no walk head")
			local pts = {}
			for _, cw in nd.crosswalks do
				local r = cw.rect
				local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
				if r[3] - r[1] >= r[4] - r[2] then
					table.insert(pts, { r[1], cy, z })
					table.insert(pts, { r[3], cy, z })
				else
					table.insert(pts, { cx, r[2], z })
					table.insert(pts, { cx, r[4], z })
				end
			end
			table.insert(out, { id = nd.id, phase = phase, points = pts })
		end
	end
	return out
end

-- The sound into folder (the district's); returns the models built.
function DistrictSound.build(folder)
	-- every car heard is one CarMotion moves; a beep at each walk lamp change is faster than the steady tick
	assert(HUM.far < TR.car_range, "Kit.Sound.CarHum: far reaches past TRAFFIC.car_range")
	assert(CR.steady > 1 / (2 * TR.flash_hz), "Kit.Sound.Crossing: steady is not slower than the flash's beat")
	local built = {}
	local points = DistrictSound.points()
	for _, name in DistrictSound.ZONES do
		local zone = O[name]
		local cells, keys = {}, {}
		for _, p in points[name] do
			local key = math.floor(p[1] / O.cell) .. "_" .. math.floor(p[2] / O.cell)
			if not cells[key] then
				cells[key] = {}
				table.insert(keys, key)
			end
			table.insert(cells[key], p)
		end
		table.sort(keys)
		for _, key in keys do
			local m, flush = Kit.chunk("Sound_" .. name .. "_" .. key)
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			local emitters = {}
			for i, p in cells[key] do
				local _, e = Kit.Audio.carrier(m, name .. "_" .. i, p, p[3], zone)
				table.insert(emitters, e)
			end
			for _, sound in zone.sounds do
				local _, out = Kit.Audio.chain(m, sound, zone)
				for _, e in emitters do
					Kit.Audio.wire(m, out, e)
				end
			end
			table.insert(built, flush(folder))
		end
	end
	for _, c in DistrictSound.crossings() do
		local m, flush = Kit.chunk("Crossing_" .. c.id)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		-- played by the street script, once a beep
		local player = Kit.Audio.player(m, CR.sound, false, false)
		for i, p in c.points do
			local carrier, e = Kit.Audio.carrier(m, "Crossing_" .. i, p, p[3], CR)
			carrier:SetAttribute(N.Attr.Node, c.id)
			carrier:SetAttribute(N.Attr.Phase, c.phase)
			CollectionService:AddTag(carrier, CR.tag)
			Kit.Audio.wire(m, player, e)
		end
		table.insert(built, flush(folder))
	end
	-- the street's client sound, in the Traffic model
	local traffic = folder:FindFirstChild("Traffic")
	if traffic then
		local s = script.Parent.StreetSound:Clone()
		for i, key in HUM.sounds do
			local a = Kit.Sound.Assets[key]
			s:SetAttribute(N.Prefix.HumAsset .. i, N.AssetUri .. a.id)
			s:SetAttribute(N.Prefix.HumVolume .. i, a.volume)
		end
		s:SetAttribute(N.Attr.HumMode, HUM.mode.Name)
		s:SetAttribute(N.Attr.HumNear, HUM.near)
		s:SetAttribute(N.Attr.HumFar, HUM.far)
		s:SetAttribute(N.Attr.CrossingTag, CR.tag)
		s:SetAttribute(N.Attr.CrossingSteady, CR.steady)
		s.Enabled = true
		s.Parent = traffic
	else
		warn("DistrictSound: no Traffic model in " .. folder:GetFullName() .. ", so no car hum or crossing beeps")
	end
	return built
end

return DistrictSound
