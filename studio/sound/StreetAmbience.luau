--!strict
-- The street soundscape's emitters (brief 34 item 3; docs/detail-notes/b3-features-design.md section 2 item 3; README
-- sections 14 and 23), placed on the server at start from DistrictPlan's points (StreetSoundRules.points), with
-- StreetSoundConfig's values, beside the district's own traffic and walla beds (DistrictSound, built at Edit time):
--   Market  chatter across the sunken market's floor;  Stalls  the pans' sizzle at each stall;
--   Pool    water over the moon pool;  Street  soft electric hums and wind along every street;
--   Siren   a far siren, one-shot: every StreetSoundConfig `every` seconds at random, one siren cell's player plays.
-- Each zone's points are grouped by Kit.Sound.Outdoor.cell into Atomic models in Workspace.<Inst.Folder> (named
-- Prefix.Cell, the zone and the cell's key), as DistrictSound groups its own, each holding the cell's hidden carriers
-- (Kit.Audio.carrier, rolling off as the district's beds do) and one player per sound wired to them, so a client holds
-- the nearby cells only. A looping player plays on its own (AutoPlay); a siren plays when the server starts it. Every
-- asset is an AudioPlayer's rbxassetid, none of them in Kit.Settings.Groups but the stalls' sizzle, so the Mixer puts
-- them under AMBIENCE (the sizzle under EFFECTS). A zone sound whose key is neither StreetSoundConfig's nor Kit's is
-- skipped with a warning; a build that errors warns and leaves the street without these sounds.
--   StreetAmbience.start()  -- builds the emitters and runs the sirens, in a thread of its own; the Script beside it
--                           -- (Sound) calls it once
-- ModuleScript at ServerScriptService.DalbitSound.StreetAmbience. Mirror of studio/sound/StreetAmbience.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local Names = require(ReplicatedStorage.DalbitSound.StreetSoundNames)
local Config = require(ReplicatedStorage.DalbitSound.StreetSoundConfig)
local Rules = require(ReplicatedStorage.DalbitSound.StreetSoundRules)

type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type DistrictPlan = typeof(require(ServerStorage.DalbitContext.DistrictPlan))
-- a zone sound with its asset id resolved
type Resolved = { sound: Config.Sound, id: number }

local StreetAmbience = {}

local function warnOf(message: string)
	warn("DalbitSound.StreetAmbience: " .. message)
end

-- the asset id of a zone sound's key: this system's own asset, or Kit's
local function assetId(kit: Kit, key: string): number?
	local own = Config.Assets[key]
	if own ~= nil then
		return own.id
	end
	local a = kit.Sound.Assets[key]
	if a ~= nil then
		return a.id
	end
	return nil
end

-- a zone's sounds with their ids, each unknown key warned and left out
local function resolve(kit: Kit, name: string, zone: Config.Zone): { Resolved }
	local out: { Resolved } = {}
	for _, sound in zone.sounds do
		local id = assetId(kit, sound.key)
		if id ~= nil then
			table.insert(out, { sound = sound, id = id })
		else
			warnOf("zone " .. name .. "'s sound " .. sound.key .. " is no known asset; it is skipped")
		end
	end
	return out
end

-- a sound's player in m and its chain's last instance (a lowpass filter after the player when it has one)
local function chain(kit: Kit, m: Model, r: Resolved, oneShot: boolean): (AudioPlayer, Instance)
	local player = Instance.new("AudioPlayer")
	player.Name = r.sound.key
	player.Asset = Names.AssetUri .. r.id
	player.Volume = r.sound.volume
	player.Looping = not oneShot
	player.AutoPlay = not oneShot
	player.Parent = m
	local cut = r.sound.lowpass
	if cut == nil then
		return player, player
	end
	local filter = Instance.new("AudioFilter")
	filter.Name = r.sound.key .. Names.Separator .. Names.Inst.Filter
	filter.FilterType = kit.Sound.lowpassFilter
	filter.Frequency = cut
	filter.Parent = m
	kit.Audio.wire(m, player, filter)
	return player, filter
end

-- one zone's cells into folder; a one-shot zone's players are added to oneShots
local function buildZone(kit: Kit, folder: Folder, name: string, points: { Rules.Point }, oneShots: { AudioPlayer })
	local zone = Config.Zones[name]
	local sounds = resolve(kit, name, zone)
	local isOneShot = zone.oneShot == true
	local roll = { mode = kit.Sound.Outdoor.Walla.mode, near = zone.near, far = zone.far }
	for _, cell in Rules.cells(points, kit.Sound.Outdoor.cell) do
		local m, flush = kit.chunk(Names.Prefix.Cell .. name .. Names.Separator .. cell.key)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local emitters: { AudioEmitter } = {}
		for i, p in cell.points do
			local _, e = kit.Audio.carrier(m, name .. Names.Separator .. i, p, p[3], roll)
			table.insert(emitters, e)
		end
		for _, r in sounds do
			local player, out = chain(kit, m, r, isOneShot)
			for _, e in emitters do
				kit.Audio.wire(m, out, e)
			end
			if isOneShot then
				table.insert(oneShots, player)
			end
		end
		flush(folder)
	end
end

-- the part of DistrictPlan the rules read, in their Plan shape
local function view(plan: DistrictPlan): Rules.Plan
	local streets: { { rect: Rules.Rect } } = {}
	for _, st in plan.STREETS do
		table.insert(streets, { rect = st.rect })
	end
	return {
		GROUND_Z = plan.GROUND_Z,
		LEVELS = { street = plan.LEVELS.street },
		STREETS = streets,
		SIDEWALKS = plan.SIDEWALKS,
		PLAZAS = { pool = plan.PLAZAS.pool },
		SUNKEN = { rect = plan.SUNKEN.rect, z = plan.SUNKEN.z, stalls = plan.SUNKEN.stalls },
		GROUND = { road_z = plan.GROUND.road_z },
	}
end

-- every zone's cells in a new Workspace folder; returns the sirens' players
local function build(kit: Kit, plan: DistrictPlan): { AudioPlayer }
	local spacing: { [string]: number } = {}
	for name, zone in Config.Zones do
		spacing[name] = zone.far
	end
	local points = Rules.points(view(plan), kit.Audio.spread, spacing, kit.Detail.SOUND_Z)
	local folder = Instance.new("Folder")
	folder.Name = Names.Inst.Folder
	folder.Parent = Workspace
	local sirens: { AudioPlayer } = {}
	for _, name in Config.Order do
		buildZone(kit, folder, name, points[name], sirens)
	end
	return sirens
end

-- a siren now and then: one of the players at random, every `every` seconds at random, restarted from its start
local function runSirens(players: { AudioPlayer }, every: { number })
	if #players == 0 then
		warnOf("no siren players were built; the street has no far sirens")
		return
	end
	local rng = Random.new()
	local function draw(lo: number, hi: number): number
		return rng:NextNumber(lo, hi)
	end
	-- a random wait between plays: a timer, with no event to follow (as Ambience's one-shots)
	while true do
		task.wait(Rules.sirenDelay(every, draw))
		local player = players[Rules.sirenPick(#players, draw)]
		player:Stop()
		player.TimePosition = 0
		player:Play()
	end
end

function StreetAmbience.start()
	task.spawn(function()
		local kit = require(ServerStorage:WaitForChild(PlaceNames.Build):WaitForChild(PlaceNames.Kit)) :: Kit
		local plan =
			require(ServerStorage:WaitForChild(PlaceNames.Context):WaitForChild(PlaceNames.DistrictPlan)) :: DistrictPlan
		local ok, result = pcall(build, kit, plan)
		if not ok then
			warnOf("the street's sound failed to build, so the street has none of it: " .. tostring(result))
			return
		end
		local every = Config.Zones[Names.Zone.Siren].every
		if every == nil then
			warnOf("the siren zone has no `every`; the street has no far sirens")
			return
		end
		runSirens(result, every)
	end)
end

return table.freeze(StreetAmbience)
