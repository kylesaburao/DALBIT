--!strict
-- python3 studio/gates/luau_bundle.py studio/player/tests/residence_mix.luau kit studio/player/client/ResidenceMix.luau
-- Exercise the actual local fader adapter at a zone transition, including a
-- change of group while muted and a replacement player streamed into range.
local kit, source = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit = Mock.kit(kit)
local Graph = require("../client/MixerGraph")
local Weather = require("../../sound/client/WeatherSoundNames")
local Sky = require("../../services/ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local Updraft = require("../client/UpdraftNames")
local Mix = Mock.load(source, "ResidenceMix", {
	["../DalbitShared/Kit"] = Kit,
	["../DalbitShared/TowerSound"] = {
		at = function(p)
			return p
		end,
	},
	["../DalbitSound/WeatherSoundNames"] = Weather,
	["../DalbitSkyCar/SkyCarNames"] = Sky,
	UpdraftNames = Updraft,
})
local function instance(name: string, parent: any)
	local node = Mock.new(name)
	node.Parent = parent
	local event: any = {}
	event.Connect = function(_, fn)
		event.fire = fn
		return {
			Disconnect = function()
				event.fire = nil
			end,
		}
	end
	node.AncestryChanged = event
	return node
end
local service = instance("SoundService", Mock.game)
local ordinary = instance("SoundGroup", service)
local world = instance("Folder", Mock.workspace)
world.Name = Kit.WorldRoots.Dalbit
local home = instance("Model", world)
home.Name = Kit.Residence.Root
local character = instance("Model", Mock.workspace)
local mix = Mix.new(ordinary, function(node: any)
	return node:IsDescendantOf(character)
end)
local K = Graph.KIND
local config = Kit.Settings.Client
local g = Graph.new({
	kind = function(node)
		return node.kind or K.Other
	end,
	source = function(w)
		return w.source
	end,
	target = function(w)
		return w.target
	end,
	setSource = function(w, from)
		w.source = from
	end,
	classify = function(node)
		return node.group
	end,
	volume = mix.volume,
	fader = function(sourceNode)
		return instance("AudioFader", sourceNode), {}
	end,
	rename = function() end,
	onGone = function(node, fn)
		node.release = fn
	end,
}, config.MusicGroup)
local function route(parent: any, group: string, name: string?)
	local node = instance("AudioPlayer", parent)
	node.kind, node.group, node.Name = K.Player, group, name or node.Name
	node.Volume = 0.43
	local wire: any = { source = node, target = { kind = K.Output } }
	g:consider(wire)
	return wire.source, node
end
local AMBIENCE, MUSIC, FX = config.DefaultGroup, config.MusicGroup, config.CharacterGroup
g:setVolume(AMBIENCE, 0.63)
g:setVolume(MUSIC, 0.73)
g:setVolume(FX, 0.81)
local city, player = route(world, AMBIENCE)
local room = route(home, AMBIENCE)
local track = route(home, MUSIC)
local steps = route(character, FX)
local legacy = instance("Sound", world)
mix.legacy(legacy)
local inside = { residence = true }
local away = { residence = false }
assert(legacy.SoundGroup == ordinary and city.Volume == 0.63, "outside levels")
assert(mix.move(inside) and not mix.move(nil), "hold across unavailable root")
assert(city.Volume == 0 and player.Volume == 0.43 and legacy.SoundGroup.Volume == 0, "local silence only")
assert(steps.Volume == 0.81 and room.Volume == 0.63 and track.Volume == 0.73, "in-room sources")
for _, name in { Weather.Inst.WetStep, Sky.Sound.Wind, Updraft.Instance.UpdraftGust } do
	assert(route(character, FX, name).Volume == 0, "weather on body")
end
local thunder = route(service, AMBIENCE)
local kitchen = route(world, FX)
assert(thunder.Volume == 0 and kitchen.Volume == 0, "new routes start silent")
local voice = { source = {}, target = { kind = K.Output } }
assert(g:consider(voice) == Graph.RESULT.Skip, "voice and listener bypass")
player.group = MUSIC
g:regroup(player)
g:setVolume(MUSIC, 0.19)
g:setVolume(AMBIENCE, 0.29)
assert(
	city.Volume == 0 and thunder.Volume == 0 and track.Volume == 0.19 and room.Volume == 0.29,
	"active slider changes reach only home"
)
legacy.Parent = character
legacy.AncestryChanged.fire()
assert(legacy.SoundGroup == ordinary, "reparent from street into character")
legacy.Parent = world
legacy.AncestryChanged.fire()
assert(legacy.SoundGroup.Volume == 0, "reparent out")
kitchen.Parent = nil
kitchen.AncestryChanged.fire()
assert(kitchen.AncestryChanged.fire == nil and kitchen.Volume == 0.81, "stream-out release")
assert(
	mix.move(away) and city.Volume == 0.19 and thunder.Volume == 0.29 and legacy.SoundGroup == ordinary,
	"restore current sliders"
)
mix.move(inside)
mix.restore()
assert(city.Volume == 0.19 and legacy.SoundGroup == ordinary and not city.AncestryChanged.fire, "teardown")
print(
	"PASS local exterior suppression, incoming routes, voice, sliders, group changes, parent changes, re-entry and teardown"
)
