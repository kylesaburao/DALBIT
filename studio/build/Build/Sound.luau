--!strict
-- The Building's sound system (split from Build/init): its part of Build.SYSTEMS (Sound: the zone carriers, players
-- and the MusicRooms script, README section 14) and the club door reference UMBRA's zone adds. Owned by the Build's
-- owner (studio/build).
--   Sound.systems: { [system]: Common.Builder }                 { Sound = ... }; Build/init merges it
--   Sound.clubDoor(music, name, leaf, room, p)                   a door into ECLIPSE on the MusicRooms script music:
--                                                                its leaf, the room it opens onto and its plan point
-- ModuleScript at ServerStorage.DalbitBuild.Build.Sound. Mirror of studio/build/Build/Sound.luau in the project
-- folder.
local Kit = require("../Kit")
local BuildNames = require("../BuildNames")
local PlaceNames = require("../PlaceNames")
local OnFrame = require("./OnFrame")
local Common = require("./Common")

local Plan, D = Kit.Plan, Kit.Detail
local child, PLATE, rect, FLUSH_LEAF, Tables = Common.child, Common.PLATE, Common.rect, Common.FLUSH_LEAF, Common.Tables

type Builder = Common.Builder
type Rect = Common.Rect
type Point = Common.Point

local Systems: { [string]: Builder } = {}

-- HWA's sound points (Kit.Sound.Zones.Hwa, DECISIONS 5d-34), a regular spread over its open floor: the floor inside
-- the perimeter wall (LOWER_WALL), west of the club's wall and south of the north rooms, cut into cells about `pitch`
-- square. The holes are the core, the stair (its void), the centre column's arms, the columns and the west rooms. A
-- cell at least HWA_COVER open gets a point at the centre of its open part, sampled a stud apart (the plan's unit),
-- or at the open spot nearest that centre when it falls in a hole, so the points hug the holes rather than leave the
-- floor beside them bare. The private rooms' points are their tables (Systems.Sound).
local HWA_COVER = 0.15 -- a cell less open than this is a sliver beside a hole, which its neighbours cover
local function hwaPoints(pitch)
	local wi = Plan.LOWER_WALL[2]
	local box = { wi, wi, Plan.INT_X, Plan.NORTH_ROOM_Y }
	local c, arm, span = Plan.CROSS, Plan.CROSS_ARM / 2, Plan.CROSS_SPAN / 2
	local holes = {
		rect(Plan.CORE),
		rect(Plan.VOID),
		{ c[1] - span, c[2] - arm, c[1] + span, c[2] + arm },
		{ c[1] - arm, c[2] - span, c[1] + arm, c[2] + span },
	}
	for _, r in Plan.WEST_ROOMS do
		table.insert(holes, { 0, r[1], Plan.WEST_ROOM_X, r[2] })
	end
	for _, col in Plan.COLS do
		local r = Plan.COL_R
		table.insert(holes, { col[1] - r, col[2] - r, col[1] + r, col[2] + r })
	end
	local function open(x, y)
		for _, h in holes do
			if x > h[1] and x < h[3] and y > h[2] and y < h[4] then
				return false
			end
		end
		return true
	end
	local nx = math.max(1, math.round((box[3] - box[1]) / pitch))
	local ny = math.max(1, math.round((box[4] - box[2]) / pitch))
	local cw, ch = (box[3] - box[1]) / nx, (box[4] - box[2]) / ny
	local out = {}
	for i = 0, nx - 1 do
		for j = 0, ny - 1 do
			local x0, y0 = box[1] + i * cw, box[2] + j * ch
			local spots, sx, sy, total = {}, 0, 0, 0
			for u = 0.5, cw, 1 do
				for v = 0.5, ch, 1 do
					total += 1
					if open(x0 + u, y0 + v) then
						table.insert(spots, { x0 + u, y0 + v })
						sx += x0 + u
						sy += y0 + v
					end
				end
			end
			if #spots >= HWA_COVER * total then
				local p = { sx / #spots, sy / #spots }
				if not open(p[1], p[2]) then
					local best = math.huge
					for _, s in spots do
						local d = (s[1] - p[1]) ^ 2 + (s[2] - p[2]) ^ 2
						if d < best then
							best, p = d, s
						end
					end
				end
				table.insert(out, p)
			end
		end
	end
	return out
end

-- A door into ECLIPSE for MusicRooms (`music`): an ObjectValue Door_<name> holding the door's leaf (DoorSwing
-- publishes its Open attribute), with the music zone of the room it opens onto (Room) and its opening's centre at
-- plan (p[1], p[2]) at ear height above the lower floor (At), from which the set's spill fades (Kit.Sound.Muffle). Run
-- again, it replaces the reference.
local function clubDoor(music: Instance, name: string, leaf: Instance?, room: string, p: Point)
	local N = BuildNames.MusicRooms
	local found = music:FindFirstChild(N.DoorPrefix .. name)
	local ref = if found ~= nil and found:IsA("ObjectValue") then found else Instance.new("ObjectValue")
	ref.Name = N.DoorPrefix .. name
	ref.Value = leaf
	ref:SetAttribute(N.DoorRoom, room)
	ref:SetAttribute(N.At, Kit.world(p[1], p[2], Plan.Z_LOWER + D.SOUND_Z))
	ref.Parent = music
end

-- Sound (README section 14, Kit.Sound): per zone a hidden carrier SOUND_Z (the zone's `z` where it has one: the
-- hall DJ's, at the speakers' top) above its floor at each of its plan points, with an AudioEmitter rolling off by the zone's mode between its near and far, and
-- one AudioPlayer per sound wired to every emitter of its zone, so they play in step: looping, or a
-- one-shot the server plays (ServerScriptService.DalbitSound). After a player, an AudioFilter where
-- its asset has a lowpass, and an AudioFader for a faded sound, which the server or MusicRooms sets. A
-- muffled zone's sounds run player -> AudioFader -> AudioFilter -> emitters. Then MusicRooms, the client
-- script that sets every music zone's fader (and the muffled zone's filter) by where the listener is
-- (Kit.Sound.Rooms): a Zone_<zone> ObjectValue per music zone holding its fader, with its floor, whether it is
-- the floor's first (Rest) and its rooms (Room<i>, world Rects), and a Door_<name> per door into ECLIPSE (the flush
-- door here; UMBRA's zone adds its bookcase). The grills' sizzle is Build.sizzle's, after the zones. Built with
-- Kit.Audio.
function Systems.Sound(f)
	local S, zM, zL = Kit.Sound, Plan.Z_MAIN, Plan.Z_LOWER
	local function centre(r: Rect, z: number)
		return { (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, z }
	end
	local function on(list, z)
		local out = {}
		for _, p in list do
			table.insert(out, { p[1], p[2], z })
		end
		return out
	end
	local function join(...)
		local out = {}
		for _, list in { ... } do
			table.move(list, 1, #list, #out + 1, out)
		end
		return out
	end
	local half = PLATE / 2
	local portalX = (Plan.INT_X + Plan.PORTAL_X1) / 2
	-- the portal's two halves: the Portal zone's points, and Dining's too, so the dining music reaches the portal
	local portalHalves = {
		centre({ Plan.INT_X, 0, Plan.PORTAL_X1, half }, zM),
		centre({ Plan.INT_X, half, Plan.PORTAL_X1, PLATE }, zM),
	}
	local roomTables = join(Tables.northRooms(), Tables.westRooms())
	local points = {
		Lobby = { centre(Plan.LOBBY, zM), centre(Plan.LOBBY, zL) },
		Water = { centre(Plan.CHANNELS[1], zM), centre(Plan.CHANNELS[2], zM) },
		Dj = on({ Plan.DJ_SPOT }, zM),
		Dining = {
			centre(Plan.NORTH_RAFTS[1], zM),
			centre(Plan.NORTH_RAFTS[2], zM),
			centre(Plan.SOUTH_RAFT, zM),
			centre(Plan.WING_RAFT, zM),
		},
		Portal = portalHalves,
		-- the portal's two open ends
		City = { { portalX, 0, zM }, { portalX, PLATE, zM } },
		-- the open floor's spread and every private room's tables
		Hwa = on(join(hwaPoints(S.Zones.Hwa.pitch), roomTables), zL),
		-- the DJ, the dance floor's corners, the VIP ledge, the service bar and the SW corner's two wall speakers
		Eclipse = {
			centre(Plan.DJ_PLATFORM, zL),
			{ Plan.DANCE[1], Plan.DANCE[2], zL },
			{ Plan.DANCE[3], Plan.DANCE[2], zL },
			{ Plan.DANCE[1], Plan.DANCE[4], zL },
			{ Plan.DANCE[3], Plan.DANCE[4], zL },
			centre(Plan.VIP_LEDGE, zL),
			centre(Plan.SERVICE_BAR, zL),
			{ Plan.CLUB_SW_SOUND[1], Plan.CLUB_SW_SOUND[2], zL },
			{ Plan.CLUB_SW_CORNER_SOUND[1], Plan.CLUB_SW_CORNER_SOUND[2], zL },
		},
		Umbra = on(Plan.UMBRA_CHANDELIERS, zL),
		Fire = { centre(Plan.UMBRA_FIREPLACE, zL) },
		Record = { centre(Plan.UMBRA_GRAMOPHONE, zL) },
		Kitchen = { centre(Plan.KITCHEN, zM) },
	}
	points.Lift = points.Lobby
	-- rain where the glass is: the main floor's dining rafts (along its north and south glass, and the wing's) and
	-- the portal; on the lower floor, the private rooms' tables along its north and west glass
	points.Rain = join(points.Dining, portalHalves)
	table.move(portalHalves, 1, #portalHalves, #points.Dining + 1, points.Dining)
	points.RainLower = on(roomTables, zL)
	local M = S.Muffle
	for name, zone in S.Zones do
		local m, flush = Kit.chunk(PlaceNames.SoundPrefix .. name)
		local emitters = {}
		for i, p in points[name] do
			local _, e = Kit.Audio.carrier(m, "Emitter_" .. i, p, p[3] + (zone.z or D.SOUND_Z), zone)
			table.insert(emitters, e)
		end
		for _, key in zone.sounds do
			local player, out = Kit.Audio.chain(m, key, zone)
			if zone.muffle then
				local fader = Instance.new("AudioFader")
				fader.Name = key .. BuildNames.Sound.FaderSuffix
				fader.Parent = m
				local filter = Instance.new("AudioFilter")
				filter.Name = key .. BuildNames.Sound.FilterSuffix
				filter.FilterType = M.filter
				filter.Frequency = M.Inside.frequency
				filter.Parent = m
				Kit.Audio.wire(m, player, fader)
				Kit.Audio.wire(m, fader, filter)
				out = filter
			end
			for _, e in emitters do
				Kit.Audio.wire(m, out, e)
			end
		end
		flush(f)
	end
	-- MusicRooms. The hall DJ's rooms are the main floor's hall side, south of north dining's rafts' south edge and
	-- west of the portal: west of the hall's east water channel, and east of it south of the way to the portal door
	-- (the hall, the lift lobby, the kitchen and core-side dining). Dining is the main floor's rest: the dining
	-- rooms, the wind portal and anywhere else outside the hall side. ECLIPSE's room is the club box's
	-- footprint; UMBRA's is the UMBRA box's footprint (Kit.umbraBox: east of the club's wall up to the club box, the
	-- partition's doorway included); HWA is the lower floor's rest.
	-- Each room is its footprint on plate z = 0 in construction space, corners lo and hi, stamped as a box
	-- (OnFrame.box) whose height is not tested.
	local R = S.Rooms
	local function footprint(lo, hi)
		return { Vector3.new(lo.X, Kit.Y0, lo.Z), Vector3.new(hi.X, Kit.Y0, hi.Z) }
	end
	local function planRoom(x0, y0, x1, y1)
		local a, b = Kit.world(x0, y0, 0), Kit.world(x1, y1, 0)
		return footprint(a:Min(b), a:Max(b))
	end
	local northEdge = math.min(Plan.NORTH_RAFTS[1][2], Plan.NORTH_RAFTS[2][2])
	local rooms = {
		Dj = {
			planRoom(0, 0, Plan.CHANNELS[2][3], northEdge),
			planRoom(Plan.CHANNELS[2][3], Plan.PORTAL_DOOR[1], Plan.INT_X, northEdge),
		},
		Eclipse = { footprint(Kit.clubBox()) },
		Umbra = { footprint(Kit.umbraBox()) },
	}
	local N, names = BuildNames.MusicRooms, BuildNames.Sound
	local music = script.Parent[BuildNames.Templates.MusicRooms]:Clone()
	music:SetAttribute(N.Interval, R.interval)
	music:SetAttribute(N.Fade, R.fade)
	-- the floor's weight runs from the lower ceiling up to the main floor's level
	music:SetAttribute(N.FloorLow, Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y)
	music:SetAttribute(N.FloorHigh, Kit.world(0, 0, zM).Y)
	music:SetAttribute(N.InsideFrequency, M.Inside.frequency)
	music:SetAttribute(N.InsideVolume, M.Inside.volume)
	music:SetAttribute(N.OpenFrequency, M.Open.frequency)
	music:SetAttribute(N.OpenVolume, M.Open.volume)
	music:SetAttribute(N.OpenReach, M.Open.reach)
	-- R's keys are the floors' names
	for _, floor in { N.Floors.Main, N.Floors.Lower } do
		for i, name in R[floor] do
			local key, zone = S.Playlists[name][1], child(f, PlaceNames.SoundPrefix .. name)
			local ref = Instance.new("ObjectValue")
			ref.Name = N.ZonePrefix .. name
			ref.Value = child(zone, key .. names.FaderSuffix)
			ref:SetAttribute(N.Floor, floor)
			ref:SetAttribute(N.Rest, i == 1)
			for k, r in rooms[name] or {} do
				local cf, size = OnFrame.box(r[1], r[2])
				ref:SetAttribute(N.RoomPrefix .. k, cf)
				ref:SetAttribute(N.RoomSizePrefix .. k, size)
			end
			if S.Zones[name].muffle then
				local filter = Instance.new("ObjectValue")
				filter.Name = N.Filter
				filter.Value = child(zone, key .. names.FilterSuffix)
				filter.Parent = ref
			end
			ref.Parent = music
		end
	end
	-- the flush door opens onto HWA, the lower floor's rest
	local cd = Plan.CLUB_DOOR
	clubDoor(
		music,
		FLUSH_LEAF,
		child(f.Parent, BuildNames.Systems.Lower):FindFirstChild(FLUSH_LEAF, true),
		R.Lower[1],
		{ Plan.INT_X + Plan.INT_WALL / 2, (cd[1] + cd[2]) / 2 }
	)
	music.Enabled = true
	music.Parent = f
end

return {
	systems = Systems,
	clubDoor = clubDoor,
}
