--!strict
-- The busker's guitar, on a client (brief 34 item 5; b5 note items 14 and 15): every part tagged with b5's busker tag
-- (StreetSharedNames.Tag.Busker, ReplicatedStorage.DalbitSky's, on the busker's root part) gets an emitter rolling off
-- over Config.Busker.roll, fed by its own looping AudioPlayer in `folder`, which plays while the part's boolean Playing
-- attribute (StreetSharedNames.Attr.Playing) is true and stops otherwise. Followed as the tag comes and goes (a busker
-- streaming in or out, or spawned and removed); with no busker it makes nothing. A tagged instance that isn't a part,
-- and a Playing that is set but isn't a boolean, warn (once per kind).
--   BuskerSound.start(deps) -> stop
-- ModuleScript at ReplicatedStorage.DalbitSound.BuskerSound. Mirror of studio/sound/client/BuskerSound.luau in the
-- project folder.
local CollectionService = game:GetService("CollectionService")

local Config = require("./WeatherSoundConfig")
local N = require("./WeatherSoundNames")
local WeatherAudio = require("./WeatherAudio")
local StreetSharedNames = require("../DalbitSky/StreetSharedNames")

local B = Config.Busker
local TAG, PLAYING = StreetSharedNames.Tag.Busker, StreetSharedNames.Attr.Playing

export type Deps = {
	folder: Instance, -- the client's local weather folder, under SoundService
}

-- one busker's sound: its player, its emitter in the busker's part, and its Playing signal
type Busker = {
	player: AudioPlayer,
	emitter: AudioEmitter,
	connection: RBXScriptConnection,
}

local BuskerSound = {}

function BuskerSound.start(deps: Deps): () -> ()
	local buskers: { [BasePart]: Busker } = {}
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] == nil then
			warned[key] = true
			warn("DalbitSound.BuskerSound: " .. message)
		end
	end

	local function apply(part: BasePart, b: Busker)
		local playing = part:GetAttribute(PLAYING)
		if playing ~= nil and type(playing) ~= "boolean" then
			warnOnce("playing", part:GetFullName() .. "'s Playing isn't a boolean; the guitar stays silent")
		end
		if playing == true then
			if not b.player.IsPlaying then
				b.player:Play()
			end
		elseif b.player.IsPlaying then
			b.player:Stop()
		end
	end

	local function add(inst: Instance)
		if not inst:IsA("BasePart") then
			warnOnce("part", inst:GetFullName() .. " has the busker tag but isn't a part; no guitar there")
			return
		end
		local part = inst :: BasePart
		if buskers[part] ~= nil then
			return
		end
		local player = WeatherAudio.player(deps.folder, N.Inst.BuskerGuitar, B.asset, B.volume, true)
		local emitter = WeatherAudio.emitter(part, B.roll)
		WeatherAudio.wire(player, player, emitter)
		local b: Busker = {
			player = player,
			emitter = emitter,
			connection = part:GetAttributeChangedSignal(PLAYING):Connect(function()
				local current = buskers[part]
				if current ~= nil then
					apply(part, current)
				end
			end),
		}
		buskers[part] = b
		apply(part, b)
	end

	local function remove(inst: Instance)
		local part = if inst:IsA("BasePart") then inst :: BasePart else nil
		local b = if part ~= nil then buskers[part] else nil
		if part == nil or b == nil then
			return -- never had a guitar (not a part)
		end
		buskers[part] = nil
		b.connection:Disconnect()
		b.player:Destroy() -- its Wire with it
		b.emitter:Destroy()
	end

	local connections = {
		CollectionService:GetInstanceAddedSignal(TAG):Connect(add),
		CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove),
	}
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	return function()
		for _, c in connections do
			c:Disconnect()
		end
		for part in buskers do
			remove(part)
		end
	end
end

return table.freeze(BuskerSound)
