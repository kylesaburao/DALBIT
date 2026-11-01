--!strict
-- The weather sounds' audio pieces on a client (brief 34 items 4 to 6): an AudioPlayer of a library asset
-- (WeatherSoundConfig's ids), and Kit.Audio's emitter and wire. An emitter rolls off as the zones' outdoor emitters
-- do (Kit.Sound's tapered mode) between its Roll's near and far. Nothing made here replicates; the Mixer
-- (ReplicatedStorage.DalbitPlayer.Mixer) puts each chain through its player's volume group as it does every other.
-- ModuleScript at ReplicatedStorage.DalbitSound.WeatherAudio. Mirror of studio/sound/client/WeatherAudio.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require("./WeatherSoundConfig")
local N = require("./WeatherSoundNames")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local shared = ReplicatedStorage:WaitForChild(N.Shared.Folder)
local PlaceNames = require(shared:WaitForChild(N.Shared.PlaceNames)) :: PlaceNamesT
local Kit = require(shared:WaitForChild(PlaceNames.Kit)) :: KitT

-- the roll-off of every weather emitter: the outdoor zones' (Kit.Sound.Zones' tapered mode)
local ROLL_MODE = Enum.DistanceAttenuationMode.InverseTapered

local WeatherAudio = {}

-- an AudioPlayer named `name` in `parent` playing library asset `asset` at `volume`, stopped
function WeatherAudio.player(
	parent: Instance,
	name: string,
	asset: number,
	volume: number,
	looping: boolean
): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Name = name
	p.Asset = Config.AssetPrefix .. asset
	p.Volume = volume
	p.Looping = looping
	p.Parent = parent
	return p
end

-- an AudioEmitter in `parent` (a part or an attachment) rolling off over `roll`
function WeatherAudio.emitter(parent: Instance, roll: Config.Roll): AudioEmitter
	return Kit.Audio.emitter(parent, { mode = ROLL_MODE, near = roll.near, far = roll.far })
end

-- a Wire in `parent` from `from` to `to`
function WeatherAudio.wire(parent: Instance, from: Instance, to: Instance): Wire
	return Kit.Audio.wire(parent, from, to)
end

return table.freeze(WeatherAudio)
