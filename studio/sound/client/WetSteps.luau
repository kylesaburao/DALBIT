--!strict
-- Wet footsteps in rain, for the Footsteps client (brief 34 item 6; b5 note item 11, "Rain at the street too"): while
-- it rains (the sky's RainLevel above 0, read once per round by begin), a character's steps on an outdoor floor use
-- the wet group (WeatherSoundNames.Wet: Config.Wet's volume and speed in place of the floor material's group) over a
-- quiet splash bed that plays while its footstep plays. Outdoor: the character's root in an outdoor area (WeatherPlace,
-- Config.Wet.places, or outside every area) with no roof within Config.Wet.roof studs above it (a ray that respects
-- CanCollide, so the camera's rain carriers and other no-collide parts aren't roofs) and not under cover (the sky
-- mask: WeatherPlace.roofedAt), checked every Config.Wet.roofEvery seconds per character outdoors. An indoor check in rain
-- clears the deadline so reentry probes immediately. The splash bed (an AudioPlayer and an emitter in the root, made the
-- first time it plays) plays only within Config.Wet.reach of the camera. Until the server has published the places
-- no floor is wet, warned once while it rains; without ReplicatedStorage.SkySync (SkyNames) none is, warned once.
--   WetSteps.new(soundSync) -> Wet
--   WetSteps.state() -> State        a character's wet record, kept in its footstep record
--   wet.begin()                      reads the rain level and the camera's place once per round
--   wet.isWet(state, model, root)    whether the character's floor is wet now
--   wet.layer(state, root, on)       plays the splash bed while `on` (wet and stepping) within reach, stops it otherwise
--   WetSteps.GROUP, WetSteps.VOLUME, WetSteps.SPEED   the wet group's key and values
-- ModuleScript at ReplicatedStorage.DalbitSound.WetSteps. Mirror of studio/sound/client/WetSteps.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyNames = require("../DalbitSky/SkyNames")
local Config = require("./WeatherSoundConfig")
local N = require("./WeatherSoundNames")
local Rules = require("./WeatherSoundRules")
local WeatherAudio = require("./WeatherAudio")
local WeatherPlace = require("./WeatherPlace")

-- the sky's rain level's type from its static path; the runtime require below waits for it by name
type RainLevelT = typeof(require(ReplicatedStorage.DalbitSky.RainLevel))
local rainLevel =
	require(ReplicatedStorage:WaitForChild(SkyNames.Folder):WaitForChild(SkyNames.Module.RainLevel)) :: RainLevelT

local W = Config.Wet
local UNCHECKED = -math.huge
local UP = Vector3.new(0, W.roof, 0)

export type State = {
	roofed: boolean,
	roofAt: number, -- os.clock() of the last roof check
	layer: AudioPlayer?,
}

export type Wet = {
	begin: () -> (),
	isWet: (state: State, model: Model, root: BasePart) -> boolean,
	layer: (state: State, root: BasePart, on: boolean) -> (),
}

local WetSteps = {}

WetSteps.GROUP = N.Wet
WetSteps.VOLUME = W.volume
WetSteps.SPEED = W.speed

function WetSteps.state(): State
	return { roofed = false, roofAt = UNCHECKED, layer = nil }
end

function WetSteps.new(soundSync: Instance): Wet
	local place = WeatherPlace.new(soundSync)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local level = 0
	local eye: Vector3? = nil
	local warned = false
	local skyMissing = false

	local function begin()
		local sky = ReplicatedStorage:FindFirstChild(SkyNames.Inst.SkySync)
		if sky == nil and not skyMissing then
			skyMissing = true
			warn("DalbitSound.WetSteps: no ReplicatedStorage.SkySync; no floor is wet until it is there")
		end
		level = if sky ~= nil then rainLevel(sky, workspace:GetServerTimeNow()) else 0
		local camera = workspace.CurrentCamera
		eye = if camera ~= nil then camera.CFrame.Position else nil
	end

	local function isWet(state: State, model: Model, root: BasePart): boolean
		if level <= 0 then
			return false
		end
		local area, ready = place.areaAt(root.Position)
		if not ready then
			if not warned then
				warned = true
				warn("DalbitSound.WetSteps: the places aren't published yet; no wet footsteps until they are")
			end
			return false
		end
		if not Rules.isWet(W, level, area, false) then
			state.roofAt = UNCHECKED
			return false
		end
		local now = os.clock()
		if now - state.roofAt >= W.roofEvery then
			state.roofAt = now
			params.FilterDescendantsInstances = { model }
			state.roofed = workspace:Raycast(root.Position, UP, params) ~= nil or place.roofedAt(root.Position)
		end
		return not state.roofed
	end

	local function layer(state: State, root: BasePart, on: boolean)
		local play = on and eye ~= nil and (root.Position - eye).Magnitude <= W.reach
		local bed = state.layer
		if play and (bed == nil or bed.Parent ~= root) then
			local made = WeatherAudio.player(root, N.Inst.WetStep, W.layer.asset, W.layer.volume, true)
			WeatherAudio.wire(made, made, WeatherAudio.emitter(root, W.layer.roll))
			state.layer = made
			bed = made
		end
		if bed == nil then
			return
		end
		if play and not bed.IsPlaying then
			bed:Play()
		elseif not play and bed.IsPlaying then
			bed:Stop()
		end
	end

	return { begin = begin, isWet = isWet, layer = layer }
end

return table.freeze(WetSteps)
