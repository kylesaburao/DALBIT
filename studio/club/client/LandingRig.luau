--!strict
-- LandingRig: the Roblox half of the real landing light (brief 85 item 6; the pure half is Show/Coord/LandingLights).
-- A host (StadiumRig; ClubRig through ClubRigHeads and ClubRigPars) feeds it each frame the lit landing spots of its
-- fixtures (ECLIPSE's heads and par cans, the stadium's heads) and commits once; it keeps one pooled, anchored, see-through carrier Part holding a SpotLight per real light, in its venue's own client Folder under
-- workspace (LandingLights.folderName of the host rig's venue; no collision, query, touch or shadow of its own; nothing
-- replicates). A SpotLight stands on its beam's line r / tan(Angle / 2) back from the hit, or nearer with its cone opened
-- wider to cover the pool when that would put it within Landing.LensClear of its fixture (LandingLights.stand: Angle,
-- Shadows and Brightness Kit.ShowCoord.Landing's), Range to the pool's rim plus Landing.RangeMargin (LandingLights.range),
-- its colour the head's and its Brightness the default (Landing.Brightness, or a pattern's: setBase) times the head's level (at most a full one);
-- the carrier is moved every commit, so the light follows the head. The lit spots nearest the local player's character
-- (the camera with no character) up to Landing.Budget take a light (LandingLights.pick); the host asks owns(key) of
-- each fed spot, to drop its drawn pool under a real light, and tone() for the strength of the pool of a spot with none.
-- A spot with no room in front of its fixture, or needing a Range past the SpotLight's limit, is left out
-- (LandingLights.stand), so its fixture keeps its own light or pool.
-- Off with Kit.ShowCoord.Landing.Enabled false: new answers nil and nothing is created.
-- API:
--   LandingRig.Names -> LandingLights.Names: the Folder names' stem, the carrier parts' name and the separator
--   LandingRig.folderName(venue) -> string: LandingLights.folderName, the Folder name of a venue's lights
--   LandingRig.new(rig) -> Rig?
--     nil while Kit.ShowCoord.Landing.Enabled is false; else a rig that has made nothing yet (its Folder and lights are
--     made when first needed, and kept). rig is the host's show rig model: its venue is its VenueNames.Attr.Venue
--     attribute, VenueNames.Default with none (the rule the show rigs follow), and names the Folder. Any Folder of that
--     name already in workspace is destroyed: it is a leftover of an earlier host of the venue (a rig that streamed out
--     takes its scripts with it, never destroying the Folder), so the venue only ever has its live rig's Folder
--   LandingRig.begin(rig)
--     a frame's feed starts: no spots yet
--   LandingRig.add(rig, key, hit, from, radius, level, r, g, b)
--     a lit spot of the host's head key (any number, one a frame): the beam's hit and its start at the head, the pool's
--     radius (studs), the head's level and colour (0 to 1 each). A spot with no radius or level, or one that doesn't fit
--     (above), is left out
--   LandingRig.commit(rig)
--     the pick made and each real light placed, lit and coloured, every other light off; owns answers for this feed
--   LandingRig.owns(rig, key) -> boolean
--     whether the spot fed under key holds a real light as of the last commit
--   LandingRig.tone(rig) -> number
--     Landing.DrawnPoolTone: the share of its strength a pool with no real light keeps
--   LandingRig.setBase(rig, brightness)
--     the default Brightness the lights take from the next commit: a playing pattern's (brief 85 item 7: its landing
--     level, CoordResolve's frame), capped at Landing.BrightnessMax; nil gives back Landing.Brightness
--   LandingRig.destroy(rig)
--     the lights and their Folder destroyed; the rig begins again if fed
-- Allocation per frame: none once the feed's spots and the lights have been made (they grow to the most spots a frame
-- fed, at most the budget of lights). State: each Rig's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.LandingRig. Mirror of studio/club/client/LandingRig.luau in the project folder. No offline
-- test (Roblox instances); LandingLights' own test is studio/club/tests/show/coord_landing.luau.
local CoordTypes = require("./Show/Coord/CoordTypes")
local Kit = require("../DalbitShared/Kit")
local LandingLights = require("./Show/Coord/LandingLights")
local VenueNames = require("./VenueNames")

type Vec3 = CoordTypes.Vec3
type LandingSpot = CoordTypes.LandingSpot
type LandingPick = CoordTypes.LandingPick

local NAMES = LandingLights.Names
local CARRIER_SIZE = Vector3.new(0.2, 0.2, 0.2) -- a point of a part: it is never seen, hit or shadowed
local HIDDEN = 1 -- a part's Transparency when fully see-through (Roblox's top)
local NEVER = -1 -- a written value no light ever has, so the first write always lands

type Light = {
	part: Part,
	light: SpotLight,
	on: boolean,
	brightness: number,
	range: number,
	angle: number,
	r: number,
	g: number,
	b: number,
}

export type Rig = {
	tuning: typeof(Kit.ShowCoord.Landing),
	-- the name of its venue's Folder, and the Folder once made
	folderName: string,
	folder: Folder?,
	lights: { Light },
	-- the lights on after the last commit
	active: number,
	-- this frame's fed spots (the first count of them), each with the host's key
	spots: { LandingSpot },
	keys: { number },
	-- each fed spot's light: its distance back from the hit and its Angle (LandingLights.stand)
	distances: { number },
	angles: { number },
	count: number,
	pick: LandingPick,
	owned: { [number]: boolean },
	-- the player's place, read every commit
	player: Vec3,
	-- the default Brightness a full level takes (setBase; Landing.Brightness by default)
	base: number,
}

local LandingRig = {}
-- the names of the client Folders and carrier parts it makes (read by the brief 85 Play recipe)
LandingRig.Names = NAMES
LandingRig.folderName = LandingLights.folderName

function LandingRig.new(rig: Instance): Rig?
	local tuning = Kit.ShowCoord.Landing
	if not tuning.Enabled then
		return nil
	end
	local named = rig:GetAttribute(VenueNames.Attr.Venue)
	local venue = if type(named) == "string" then named else VenueNames.Default
	local folderName = LandingLights.folderName(venue)
	local leftover = workspace:FindFirstChild(folderName)
	while leftover ~= nil do
		leftover:Destroy()
		leftover = workspace:FindFirstChild(folderName)
	end
	return {
		tuning = tuning,
		folderName = folderName,
		folder = nil,
		lights = {},
		active = 0,
		spots = {},
		keys = {},
		distances = {},
		angles = {},
		count = 0,
		pick = LandingLights.newPick(tuning.Budget),
		owned = {},
		player = { x = 0, y = 0, z = 0 },
		base = tuning.Brightness,
	}
end

function LandingRig.setBase(rig: Rig, brightness: number?)
	local tuning = rig.tuning
	rig.base = if brightness ~= nil then math.min(brightness, tuning.BrightnessMax) else tuning.Brightness
end

function LandingRig.begin(rig: Rig)
	rig.count = 0
end

function LandingRig.add(
	rig: Rig,
	key: number,
	hit: Vector3,
	from: Vector3,
	radius: number,
	level: number,
	r: number,
	g: number,
	b: number
)
	if radius <= 0 or level <= 0 then
		return
	end
	local tuning = rig.tuning
	local beam = hit - from
	local throw = beam.Magnitude
	local distance, angle = LandingLights.stand(radius, throw, tuning.Angle, tuning.LensClear, tuning.RangeMargin)
	if distance == nil then
		return
	end
	local direction = beam / throw
	local n = rig.count + 1
	rig.count = n
	local spot = rig.spots[n]
	if spot == nil then
		spot = {
			hit = { x = 0, y = 0, z = 0 },
			direction = { x = 0, y = 0, z = 0 },
			radius = 0,
			level = 0,
			colour = { x = 0, y = 0, z = 0 },
		}
		rig.spots[n] = spot
	end
	local h, d, c = spot.hit, spot.direction, spot.colour
	h.x, h.y, h.z = hit.X, hit.Y, hit.Z
	d.x, d.y, d.z = direction.X, direction.Y, direction.Z
	c.x, c.y, c.z = r, g, b
	spot.radius, spot.level = radius, level
	rig.keys[n], rig.distances[n], rig.angles[n] = key, distance, angle
end

-- the local player's place: their character's, else the camera's, else where it last was
local function readPlayer(rig: Rig)
	local Players = game:GetService("Players")
	local character = Players.LocalPlayer.Character
	local root = if character ~= nil then character.PrimaryPart else nil
	local at: Vector3? = nil
	if root ~= nil then
		at = root.Position
	elseif workspace.CurrentCamera ~= nil then
		at = workspace.CurrentCamera.CFrame.Position
	end
	if at ~= nil then
		rig.player.x, rig.player.y, rig.player.z = at.X, at.Y, at.Z
	end
end

-- the carrier and its SpotLight, off, in the rig's Folder
local function make(rig: Rig): Light
	local folder = rig.folder
	if folder == nil then
		local made = Instance.new("Folder")
		made.Name = rig.folderName
		made.Parent = workspace
		rig.folder = made
		folder = made
	end
	local part = Instance.new("Part")
	part.Name = NAMES.Carrier
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = HIDDEN
	part.Size = CARRIER_SIZE
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = rig.tuning.Angle
	light.Shadows = rig.tuning.Shadows
	light.Enabled = false
	light.Parent = part
	part.Parent = folder
	local made: Light = {
		part = part,
		light = light,
		on = false,
		brightness = NEVER,
		range = NEVER,
		angle = rig.tuning.Angle,
		r = NEVER,
		g = NEVER,
		b = NEVER,
	}
	table.insert(rig.lights, made)
	return made
end

-- light j set on fed spot index: carried to its place on the beam's line, opened, lit and coloured (each only when it
-- changed)
local function place(rig: Rig, j: number, index: number)
	local tuning = rig.tuning
	local l = rig.lights[j]
	if l == nil then
		l = make(rig)
	end
	local spot = rig.spots[index]
	local distance, angle = rig.distances[index], rig.angles[index]
	local hit, dir = spot.hit, spot.direction
	local at = Vector3.new(hit.x, hit.y, hit.z)
	l.part.CFrame = CFrame.lookAt(at - Vector3.new(dir.x, dir.y, dir.z) * distance, at)
	local brightness = rig.base * math.min(spot.level, 1)
	if brightness ~= l.brightness then
		l.brightness = brightness
		l.light.Brightness = brightness
	end
	if angle ~= l.angle then
		l.angle = angle
		l.light.Angle = angle
	end
	-- the pool's rim is the cone's edge, further than the distance along the axis
	local range = LandingLights.range(spot.radius, distance, tuning.RangeMargin)
	if range ~= l.range then
		l.range = range
		l.light.Range = range
	end
	local c = spot.colour
	if c.x ~= l.r or c.y ~= l.g or c.z ~= l.b then
		l.r, l.g, l.b = c.x, c.y, c.z
		l.light.Color = Color3.new(c.x, c.y, c.z)
	end
	if not l.on then
		l.on = true
		l.light.Enabled = true
	end
end

function LandingRig.commit(rig: Rig)
	local n, was = rig.count, rig.active
	if n == 0 and was == 0 then
		return
	end
	table.clear(rig.owned)
	readPlayer(rig)
	local pick = rig.pick
	local real = LandingLights.pick(rig.spots, n, rig.player, rig.tuning.Budget, pick)
	for j = 1, real do
		local index = pick.real[j]
		place(rig, j, index)
		rig.owned[rig.keys[index]] = true
	end
	for j = real + 1, was do
		local l = rig.lights[j]
		l.on = false
		l.light.Enabled = false
	end
	rig.active = real
end

function LandingRig.owns(rig: Rig, key: number): boolean
	return rig.owned[key] == true
end

function LandingRig.tone(rig: Rig): number
	return rig.tuning.DrawnPoolTone
end

function LandingRig.destroy(rig: Rig)
	local folder = rig.folder
	if folder ~= nil then
		folder:Destroy()
		rig.folder = nil
	end
	table.clear(rig.lights)
	table.clear(rig.owned)
	rig.active, rig.count = 0, 0
end

return table.freeze(LandingRig)
