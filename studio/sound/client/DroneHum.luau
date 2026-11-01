--!strict
-- The drone show's swarm hum, on a client (brief 34 item 5; b5 note item 4): a soft hum at the portal's two open ends
-- and on the Sky Garden's south and north guard lines while a show runs, from b5's SkySync DronesStart and DronesEnd
-- (SkyNames.Attr; server times; WeatherSoundRules.dronesLive: start <= now < end). One looping AudioPlayer in `folder`
-- feeds a fader and, through it, an emitter at each published hum point (SoundSync.Weather.Hum, each an Attachment this
-- client makes in Workspace.Terrain), rolling off over Config.Drones.roll. The fader swells in over Config.Drones.fade
-- at the show's start and dies away over it at the end, and the player stops once it is silent. It re-reads the window
-- when either attribute changes and at the window's next edge (one task.delay, replaced on every change). A hum point
-- without its At, and a DronesStart or DronesEnd that is set but isn't a number, warn (once per kind).
--   DroneHum.start(deps) -> stop
-- ModuleScript at ReplicatedStorage.DalbitSound.DroneHum. Mirror of studio/sound/client/DroneHum.luau in the project
-- folder.
local TweenService = game:GetService("TweenService")

local SkyNames = require("../DalbitSky/SkyNames")
local Config = require("./WeatherSoundConfig")
local N = require("./WeatherSoundNames")
local Rules = require("./WeatherSoundRules")
local WeatherAudio = require("./WeatherAudio")

local D = Config.Drones
local SKY = SkyNames.Attr

export type Deps = {
	sync: Instance, -- ReplicatedStorage.SkySync
	hum: Instance, -- SoundSync.Weather.Hum
	folder: Instance, -- the client's local weather folder, under SoundService
}

local DroneHum = {}

-- an attachment with an emitter at each published hum point, wired from `source`
local function placeEmitters(deps: Deps, source: Instance): { Instance }
	local made: { Instance } = {}
	for _, point in deps.hum:GetChildren() do
		local at = point:GetAttribute(N.Attr.At)
		if typeof(at) ~= "Vector3" then
			warn("DalbitSound.DroneHum: hum point " .. point.Name .. " has no At; no hum there")
			continue
		end
		local a = Instance.new("Attachment")
		a.Name = point.Name
		a.Position = at -- Terrain sits at the origin: its attachments' positions are world positions
		a.Parent = workspace.Terrain
		local e = WeatherAudio.emitter(a, D.roll)
		WeatherAudio.wire(deps.folder, source, e)
		table.insert(made, a)
	end
	return made
end

function DroneHum.start(deps: Deps): () -> ()
	local player = WeatherAudio.player(deps.folder, N.Inst.DroneHum, D.asset, D.volume, true)
	local fader = Instance.new("AudioFader")
	fader.Name = N.Inst.DroneFader
	fader.Volume = 0
	fader.Parent = deps.folder
	WeatherAudio.wire(deps.folder, player, fader)
	local anchors = placeEmitters(deps, fader)
	local ease = TweenInfo.new(D.fade, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

	local warned = false
	local live = false
	local edge: thread? = nil -- the wake-up at the window's next edge
	local quiet: thread? = nil -- the stop once the fade-out is done

	local function update()
		local start, finish = deps.sync:GetAttribute(SKY.DronesStart), deps.sync:GetAttribute(SKY.DronesEnd)
		local wrong = (start ~= nil and type(start) ~= "number") or (finish ~= nil and type(finish) ~= "number")
		if wrong and not warned then
			warned = true
			warn("DalbitSound.DroneHum: SkySync's DronesStart or DronesEnd isn't a number; no hum")
		end
		local now = workspace:GetServerTimeNow()
		if edge ~= nil then
			task.cancel(edge)
			edge = nil
		end
		local wait = Rules.dronesNext(start, finish, now)
		if wait ~= nil then
			edge = task.delay(wait, function()
				edge = nil
				update()
			end)
		end
		local on = Rules.dronesLive(start, finish, now)
		if on == live then
			return
		end
		live = on
		if quiet ~= nil then
			task.cancel(quiet)
			quiet = nil
		end
		if on and not player.IsPlaying then
			player:Play()
		end
		TweenService:Create(fader, ease, { Volume = if on then 1 else 0 }):Play()
		if not on then
			quiet = task.delay(D.fade, function()
				quiet = nil
				player:Stop()
			end)
		end
	end

	local connections = {
		deps.sync:GetAttributeChangedSignal(SKY.DronesStart):Connect(update),
		deps.sync:GetAttributeChangedSignal(SKY.DronesEnd):Connect(update),
	}
	update()
	return function()
		for _, c in connections do
			c:Disconnect()
		end
		if edge ~= nil then
			task.cancel(edge)
			edge = nil
		end
		if quiet ~= nil then
			task.cancel(quiet)
			quiet = nil
		end
		for _, a in anchors do
			a:Destroy()
		end
		player:Destroy()
		fader:Destroy()
	end
end

return table.freeze(DroneHum)
