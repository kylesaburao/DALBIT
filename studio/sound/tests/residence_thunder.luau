--!strict
-- python3 studio/gates/luau_bundle.py studio/sound/tests/residence_thunder.luau studio/sound/client/ThunderSound.luau
-- Actual strike scheduling against a controllable listener and both takes.
local source = ...
local Mock = require("../../context/tests/seoul_mock")
local Config = require("../client/WeatherSoundConfig")
local Names = require("../client/WeatherSoundNames")
local Sky = require("../../sky/client/SkyNames")
local function signal()
	local s: any = {}
	s.Connect = function(_, fn)
		s.fire = fn
		return {
			Disconnect = function()
				s.fire = nil
			end,
		}
	end
	return s
end
local run = Mock.new("RunService")
run.PostSimulation = signal()
run.Parent = Mock.game
local now = 100
Mock.workspace.GetServerTimeNow = function()
	return now
end
local flash = signal()
local sync = Mock.new("Configuration")
sync.GetAttributeChangedSignal = function()
	return flash
end
local takes: { [string]: any } = {}
local function player(folder: any, name: string)
	local p = Mock.new("AudioPlayer")
	p.Parent = folder
	p.IsPlaying = false
	p.Play = function()
		p.IsPlaying = true
	end
	p.Stop = function()
		p.IsPlaying = false
	end
	takes[name] = p
	return p
end
local pending: any = nil
local scheduler = {
	delay = function(wait: number, callback: () -> ())
		if wait ~= Config.Thunder.loadTimeout then
			pending = callback
		end
		return callback
	end,
	cancel = function(t)
		assert(t == pending, "only pending strike may cancel")
		pending = nil
	end,
}
local Sound = Mock.load('local task=require("./Scheduler")\n' .. source, "ThunderSound", {
	Scheduler = scheduler,
	["../DalbitShared/TowerSound"] = {
		at = function(p)
			return p
		end,
	},
	["../DalbitSky/SkyNames"] = Sky,
	WeatherSoundConfig = Config,
	WeatherSoundNames = Names,
	WeatherSoundRules = require("../client/WeatherSoundRules"),
	WeatherAudio = { player = player, wire = function() end },
})
local outside = { noThunder = false }
local quiet = { noThunder = true }
local listener = outside
local stop = Sound.start({
	sync = sync,
	folder = Mock.new("Folder"),
	listener = function()
		return listener
	end,
	areaAt = function()
		return nil, true
	end,
	roofedAt = function()
		return false
	end,
})
local function strike(value: number)
	now += 1
	sync:SetAttribute(Sky.Attr.FlashAt, now)
	sync:SetAttribute(Sky.Attr.FlashStrength, value)
	flash.fire()
end
local function dispatch()
	local callback = assert(pending, "a strike is due")
	pending = nil
	callback()
end
local near, far = takes[Names.Inst.ThunderNear], takes[Names.Inst.ThunderFar]
for _, strength in { 1, Config.Thunder.nearStrength / 2 } do
	listener = outside
	strike(strength)
	dispatch()
	assert(near.IsPlaying == (strength == 1) and far.IsPlaying ~= near.IsPlaying, "outside thunder")
	strike(strength)
	listener = quiet
	run.PostSimulation.fire()
	assert(not near.IsPlaying and not far.IsPlaying and pending == nil, "active and delayed strikes cancelled")
	strike(strength)
	assert(pending == nil, "no scheduling while inside")
	listener = outside
	strike(strength)
	listener = quiet
	dispatch()
	assert(not near.IsPlaying and not far.IsPlaying, "arrival before next simulation tick")
end
listener = outside
strike(1)
dispatch()
assert(near.IsPlaying, "fresh strike after exit")
stop()
assert(flash.fire == nil and run.PostSimulation.fire == nil and not near.IsPlaying, "shutdown")
print("PASS thunder stops both tails, cancels delayed strikes, rechecks dispatch and resumes on a new outside flash")
