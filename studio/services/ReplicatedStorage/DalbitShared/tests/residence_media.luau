--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_media.luau kit studio/services/ReplicatedStorage/DalbitShared/ResidencePrivacyAudio.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaAcoustics.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaAudio.luau studio/build/Build/Residence93.luau studio/services/ServerScriptService/Residence93Circuits.luau
-- Exercises the projection, actual room mixer and current library keys
-- offline. Mock audio nodes hold graph properties only. No audio is loaded.
local kitSrc, privacySrc, doorsSrc, audioSrc, bindingSrc, circuitsSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSrc)
local Rules = require("../ResidenceMediaRules")
local N = require("../Residence93Names")
local Controls = require("../Residence93Rules")
local Door = require("../ResidenceDoor")
local Scope = require("../Scope")
local A, T, D, R = N.Attr, N.Tag, N.Device, N.Room

-- Projected optical centre and extents when the viewer steps right and up.
local fov, x, y, w, h = Rules.projection(4, 6, 1, 1.5, 4.5)
assert(fov ~= nil and math.round(fov) == 90 and x == 0.25 and y == 0.25, "off-axis lens")
assert(w == 1.5 and h == 1.5 and x + w / 2 == 1 and y + h / 2 == 1, "aperture crop")
assert(Rules.projection(4, 6, 0, 0, -3) == nil, "behind the glass")
assert(Rules.projection(4, 6, 0, 0, 0) == nil, "eye on the glass")
local close, _, _, _, _, eye = Rules.projection(4, 6, 0, 0, 1)
assert(close ~= nil and eye > 1 and math.round(eye * math.tan(math.rad(close / 2))) == 3, "near aperture")
local side, centre, _, width, _, range = Rules.projection(4, 6, 5, 0, 8)
assert(side ~= nil and range == 8 and centre + width / 2 == 1, "oblique eye still covers the glass")
for i = -1, 1 do
	local px, py, pz = Rules.reflect(i, 2, -3)
	assert(px == i and py == 2 and pz == 3, "moving hand behind the glass")
end
local stationary = Rules.crossing(0, 10, 0.25, true)
assert(stationary == Rules.crossing(6, 10, 0.25, true) and stationary == 0.375, "reduced motion")
assert(Rules.crossing(0, 10, 0.25, false) < 0 and Rules.crossing(5, 10, 0.25, false) == stationary, "moving picture")
assert(Rules.progress(3, 6) == 0.5 and Rules.progress(3, 0) == 0, "progress needs a loaded recording")
print("PASS residence reflected movement, off-axis aperture, privacy side and reduced motion")

local lib = Kit.Sound.Playlists
local function approved(kind: string, track: number?): string
	local key = assert(Rules.record(lib, kind, track), kind)
	assert(Kit.Sound.Assets[key] ~= nil, key)
	return key
end
assert(approved(D.Deck, 1) ~= approved(D.Deck, 2), "independent decks")
assert(Rules.record(lib, D.Deck, nil) == nil and Rules.record(lib, "Mic", nil) == nil, "no guessed recording")
assert(string.find(Kit.Sound.Assets[approved(D.Piano, nil)].name, "Piano") ~= nil, "piano programme")
for _, kind in { D.Cinema, D.Vinyl, D.Karaoke } :: { string } do
	approved(kind, nil)
end
local cue = Rules.CueSeconds
assert(Rules.seek(9, 10, 4, false) == 0 and Rules.seek(12, 10, 0, true) == 0, "count-in and unloaded")
assert(Rules.seek(14, 10, 3, true) == 1 and Rules.seek(15, 10, 3, false) == 2, "short recording wrap")
assert(Rules.opening(2, 0, -4) == 0.5 and Rules.opening(-1, 8, 4) == 1, "signed pocket travel")
assert(Rules.spill(1, 1, 20, 10, 0.5) == 0, "no spill beyond the threshold")

local deps = {
	ResidencePrivacyAudio = Mock.load(privacySrc, "ResidencePrivacyAudio", {
		Kit = Kit,
		TowerSound = {
			residence = function()
				return nil, nil
			end,
		},
		Residence93StructurePlan = require("../Residence93StructurePlan"),
	}),
	Kit = Kit,
	Scope = Scope,
	SayOnce = require("../SayOnce"),
	ProximityGate = require("../ProximityGate"),
	Residence93Names = N,
	ResidenceDoor = Door,
	ResidenceMediaRules = Rules,
}
deps.ResidenceMediaAcoustics = Mock.load(doorsSrc, "ResidenceMediaAcoustics", deps)
local Audio = Mock.load(audioSrc, "ResidenceMediaAudio", deps)
local Bind = Mock.load(bindingSrc, "Residence93", deps)
local cf = Mock.load("return CFrame.new", "Fixture", {})
local owner = Scope.new()
local sound = Audio.new(owner)
local function part(room: string, z: number): any
	local p = Mock.new("Part")
	p.CFrame = cf(0, 0, z)
	p:SetAttribute(A.Room, room)
	p:SetAttribute(A.Volume, 1)
	return p
end
local function portal(room: string, z: number, depth: number): (any, (number) -> ())
	local box, leaf = Mock.new("Model"), Mock.new("Model")
	local sensor = part(room, z)
	sensor.Parent = box
	sensor:SetAttribute(A.Corner0, cf(-4, -4, -depth).Position)
	sensor:SetAttribute(A.Corner1, cf(4, 4, 0).Position)
	leaf.PrimaryPart = part(room, z)
	leaf.PrimaryPart.Parent = leaf
	leaf:SetAttribute(Door.Closed, cf(0, 0, 0))
	leaf:SetAttribute(Door.Travel, -2)
	leaf.Parent = box
	sound.add(T.Door, sensor)
	return sensor, function(fraction: number)
		leaf.PrimaryPart.CFrame = cf(-2 * fraction, 0, z)
	end
end
local function node(p: any, class: string): any
	for _, child in p:GetChildren() do
		if child.ClassName == class then
			return child
		end
	end
	return nil
end
local function position(z: number): any
	return cf(0, 0, z).Position
end
local _, inner = portal(R.Listening, 0, 10)
local outerDoor, outer = portal(R.Listening, 5, 5)
local left, right = part(R.Listening, -7), part(R.Listening, -7)
sound.add(T.Speaker, left)
sound.add(T.Speaker, right)
local deck = part(R.Listening, -8)
local state = Controls.device()
local function publish()
	deck:SetAttribute(A.Active, state.active)
	deck:SetAttribute(A.Start, state.start)
	deck:SetAttribute(A.Gain, state.gain)
	deck:SetAttribute(A.Loop, state.loop)
end
publish()
deck:SetAttribute(A.Kind, D.Deck)
deck:SetAttribute(A.Track, 1)
sound.add(T.Device, deck)
local PLAYER, EMITTER, FADER = "AudioPlayer", "AudioEmitter", "AudioFader"
sound.update(position(-3), 90)
assert(node(deck, PLAYER) == nil, "DJ decks idle on arrival")
Controls.press(state, D.Deck, 100, nil)
publish()
sound.update(position(-3), 100)
local player = assert(node(deck, PLAYER), "manual start")
assert(node(left, EMITTER) ~= nil and node(right, EMITTER) ~= nil and node(deck, EMITTER) == nil, "speaker outputs")
local function channelLevel(p: any): number
	local emitter = assert(node(p, EMITTER))
	assert(emitter.AcousticSimulationEnabled == false, "cabinet occludes the sound path")
	return node(emitter, FADER).Volume
end
assert(channelLevel(left) + channelLevel(right) == 1, "unmarked pair must receive the full mix")
local function ready(p: any)
	p.IsReady, p.TimeLength, p.TimePosition = true, 10 * cue, 0
	p.Play = function()
		p.IsPlaying = true
	end
end
ready(player)
sound.update(position(-3), 107)
assert(player.TimePosition == 7 and player.IsPlaying, "late load at elapsed time")
Controls.press(state, N.Deck.Cue, 107, nil)
Controls.press(state, N.Deck.Loop, 107, nil)
publish()
sound.update(position(-3), 107)
assert(player.TimePosition == 0 and player.LoopRegion.Max == cue, "cue or loop detached")
Controls.press(state, N.Deck.Sync, 108, 104)
publish()
sound.update(position(-3), 108)
assert(player.TimePosition == 4, "partner clock not applied")
local mix = assert(node(player, FADER))
local loud = mix.Volume
deck:SetAttribute(A.Volume, 0.5)
sound.update(position(-3), 108)
assert(mix.Volume == loud / 2, "volume")
inner(1)
sound.update(position(2), 108)
local spill = mix.Volume
assert(spill > 0 and spill < loud / 2, "vestibule behind the inner leaf")
sound.update(position(6), 108)
assert(node(deck, PLAYER) == nil, "outer door closed")
outer(1)
sound.update(position(6), 108)
local outside = assert(node(deck, PLAYER))
assert(node(outside, FADER).Volume > 0 and node(outside, FADER).Volume < spill, "two open doors")
inner(0)
sound.update(position(6), 108)
assert(node(deck, PLAYER) == nil, "inner leaf closed")
inner(1)
sound.remove(T.Door, outerDoor)
sound.update(position(6), 108)
assert(node(deck, PLAYER) == nil, "missing outer boundary")
sound.update(position(-3), 109)
sound.remove(T.Speaker, right)
assert(node(right, EMITTER) == nil, "emitter retained on departed speaker")
sound.update(position(-3), 109)
assert(node(left, EMITTER) ~= nil, "remaining speaker")
assert(channelLevel(left) == 1, "one unmarked speaker")
Controls.press(state, N.Deck.Fader, 110, nil)
publish()
sound.update(position(-3), 110)
assert(node(left, EMITTER) == nil, "fader mute")
print("PASS residence manual deck transport, tower outputs, volume and door isolation")

-- The two main speakers and a row of fills share one vinyl clock. Walk
-- the room through the plane of every fill, then jump at the far end.
sound.add(T.Door, outerDoor)
inner(0)
outer(0)
sound.remove(T.Speaker, left)
local record, piano = Mock.new("Part"), Mock.new("Part")
record.CFrame, piano.CFrame = cf(0, 0, -4), cf(0, 0, 7)
Bind.device(Mock.new("Part"), record, D.Vinyl, R.Listening)
Bind.device(Mock.new("Part"), piano, D.Piano, R.Piano)
local Circuits = Mock.load(circuitsSrc, "Residence93Circuits", { Residence93Shared = { Names = N, Rules = Controls } })
local session = Scope.new()
local installed = 110
local now = installed
Mock.workspace.GetServerTimeNow = function()
	return now
end
Mock.workspace.Raycast = function()
	return nil
end
local function bind()
	local circuits = Circuits.new(session)
	local function control(target: BasePart)
		local room, kind = target:GetAttribute(A.Room), target:GetAttribute(A.Kind)
		Circuits.register(circuits, target, room)
		local prompt = Mock.new("ProximityPrompt")
		local press = circuits.output(circuits.room(room), target, kind, prompt)
		return { prompt = prompt, press = press }
	end
	local keys, phono = control(piano), control(record)
	local fade = circuits.output(circuits.room(R.Listening), record, N.Deck.Fader, Mock.new("ProximityPrompt"))
	circuits.start()
	return keys, phono, fade
end
local keys, phono, fade = bind()
assert(tostring(keys.prompt.ActionText) == "PIANO OFF" and tostring(phono.prompt.ActionText) == "VINYL OFF", "power")
for _, target in { record, piano } do
	assert(target:GetAttribute(A.Active) and target:GetAttribute(A.Start) == now, "server start time")
	assert(target:GetAttribute(A.Volume) > 0 and target:GetAttribute(A.Level) > 0, "silent default")
end
sound.add(T.Device, record)
sound.update(position(-1), 110)
assert(node(record, PLAYER) == nil, "no player before speakers stream in")
local function install(speaker: any, main: boolean?)
	Bind.speaker(speaker, R.Listening, main)
	assert(speaker:HasTag(T.Speaker) and speaker:GetAttribute(A.MainSpeaker) == (main == true), "speaker wiring")
	sound.add(T.Speaker, speaker)
end
install(left, true)
sound.update(position(-1), 110)
local vinyl = assert(node(record, PLAYER))
ready(vinyl)
local fills = {}
for i = 1, 12 do
	local fill = part(R.Listening, -(i - 1) * 10 / 11)
	install(fill, nil)
	table.insert(fills, fill)
end
install(right, true)
local function verifyMix()
	assert(node(record, PLAYER) == vinyl and vinyl.IsPlaying, "streaming reset the transport")
	local total = channelLevel(left) + channelLevel(right)
	assert(channelLevel(left) == 0.25 and channelLevel(right) == 0.25, "tower level")
	for _, speaker in fills do
		local share = channelLevel(speaker)
		assert(share > 0, "silent fill")
		total += share
	end
	assert(math.abs(total - 1) < 1e-6, "unnormalized outputs")
end
local last = 0
for i = 1, 100 do
	sound.update(position(-i / 10), 111)
	verifyMix()
	local rear = channelLevel(fills[#fills])
	assert(rear >= last, "rear fill dropped while approaching")
	last = rear
end
assert(vinyl.TimePosition == 1, "late speaker start")
local high = cf(0, 5, -9).Position
local body = cf(0, 3, -9).Position
sound.update(high, 111, body)
verifyMix()
sound.remove(T.Speaker, left)
sound.remove(T.Speaker, right)
sound.update(high, 111, body)
assert(node(record, PLAYER) == vinyl and node(left, EMITTER) == nil, "tower departure")
local fillMix = 0
for _, speaker in fills do
	fillMix += channelLevel(speaker)
end
assert(math.abs(fillMix - 1) < 1e-6, "fill-only playback")
sound.update(cf(5, 5, -9).Position, 111, body)
assert(node(record, PLAYER) == nil, "horizontal wall crossing")
sound.update(high, 111, high)
assert(node(record, PLAYER) == nil, "listener above the room")
sound.update(position(2), 111)
assert(node(record, PLAYER) == nil, "inner door closed at vestibule")
inner(Kit.Detail.JOINT_TOL / 4)
sound.update(position(2), 111)
assert(node(record, PLAYER) == nil, "closed leaf round-trip tolerance")
for _, speaker in fills do
	assert(node(speaker, EMITTER) == nil, "stale fill")
end
sound.remove(T.Device, record)
print("PASS residence vinyl stream-in, normalized tower and fill levels, walking and jumping within sealed bounds")

-- Re-entry rebuilds only the local audio graph. The server's existing
-- epoch and the two switch positions survive streaming and re-binding.
local function hear(target: BasePart, at: number)
	sound.add(T.Device, target)
	sound.update(target.Position, at)
	local playing = assert(node(target, PLAYER), "active device silent")
	ready(playing)
	sound.update(target.Position, at)
	assert(playing.IsPlaying and node(playing, FADER).Volume > 0, "silent playback")
	local epoch = target:GetAttribute(A.Start)
	assert(type(epoch) == "number" and playing.TimePosition == at - epoch, "late start lost epoch")
end
hear(piano, 112)
now = 113
keys.press()
sound.update(piano.Position, now)
assert(node(piano, PLAYER) == nil and keys.prompt.ActionText == "PIANO ON", "piano off")
sound.remove(T.Device, piano)
hear(record, now)
fade()
assert(record:GetAttribute(A.Gain) == 0, "phono mute")
session:clean()
now += 1
keys, phono, fade = bind()
assert(not piano:GetAttribute(A.Active) and keys.prompt.ActionText == "PIANO ON", "rebound piano")
assert(record:GetAttribute(A.Start) == installed and record:GetAttribute(A.Gain) == 0, "rebound vinyl")
fade()
phono.press()
sound.update(record.Position, now)
assert(node(record, PLAYER) == nil and phono.prompt.ActionText == "VINYL ON", "vinyl off")
sound.remove(T.Device, record)
for _, target in { record, piano } do
	sound.add(T.Device, target)
	sound.update(target.Position, now)
	assert(node(target, PLAYER) == nil, "stream-in overrode off")
	sound.remove(T.Device, target)
end
now += 1
keys.press()
assert(not record:GetAttribute(A.Active), "piano restarted vinyl")
phono.press()
for _, target in { record, piano } do
	assert(target:GetAttribute(A.Start) == now, "manual restart")
	hear(target, now + 1)
	sound.remove(T.Device, target)
end
session:clean()
print("PASS independent piano and vinyl defaults, off controls, stream-in, rebind and restart")

local reach = Kit.Sound.Zones.Dining.far
local screenZ = -reach
portal(R.Cinema, screenZ, reach)
local screen = part(R.Cinema, screenZ)
screen:SetAttribute(A.Kind, D.Cinema)
screen:SetAttribute(A.Active, true)
screen:SetAttribute(A.Start, 110)
sound.add(T.Device, screen)
sound.update(position(screenZ - reach), 111)
local feature = assert(node(screen, PLAYER), "cinema rear")
assert(node(screen, EMITTER).DistanceAttenuationBounds.Max > reach, "cinema rolls off to silence")
sound.update(cf(0, 5, screenZ - reach).Position, 111, cf(0, 3, screenZ - reach).Position)
assert(node(screen, PLAYER) == feature, "jump interrupts cinema")
sound.update(position(screenZ + 1), 111)
assert(node(screen, PLAYER) == nil, "closed cinema")
sound.remove(T.Device, screen)

local _, door = portal(R.Karaoke, 25, 8)
local a, b = part(R.Karaoke, 19), part(R.Karaoke, 21)
for _, p in { a, b } do
	p:SetAttribute(A.Kind, D.Karaoke)
	p:SetAttribute(A.Active, true)
	p:SetAttribute(A.Start, 110)
	sound.add(T.Device, p)
end
local meter = sound.update(position(20), 110)
assert(meter ~= nil and (node(a, PLAYER) == nil) ~= (node(b, PLAYER) == nil), "one noraebang backing")
door(0)
sound.update(position(26), 111)
assert(node(a, PLAYER) == nil and node(b, PLAYER) == nil, "closed karaoke")
door(1)
sound.update(position(26), 112)
assert(node(a, PLAYER) ~= nil or node(b, PLAYER) ~= nil, "open karaoke")
owner:clean()
assert(node(a, PLAYER) == nil and node(b, PLAYER) == nil, "scope retains source")
print("PASS residence twin-screen routing, one-door spill and cleanup")

-- Only the ambience controller owns automatic beds. The media transport
-- takes no cues from lamps or water, even when a manual device is nearby.
local quietOwner = Scope.new()
local quiet = Audio.new(quietOwner)
for _, room in { R.Spa, R.West, R.Garden, R.Listening, R.Primary } do
	local light, pool = part(room, 0), part(room, 1)
	quiet.add(T.Glow, light)
	quiet.add(T.Water, pool)
	for _, z in { -Audio.Range, 0, 1, Audio.Range, 1 } do
		quiet.update(position(z), 120)
		assert(node(light, PLAYER) == nil and node(pool, PLAYER) == nil, "automatic room tone in " .. room)
	end
	quiet.remove(T.Glow, light)
	quiet.remove(T.Water, pool)
end
for _, kind in { D.Jet, D.Shower, D.Fire, D.Laundry, D.TV, D.Wok } :: { N.Device } do
	local target = part(R.Spa, 1)
	target:SetAttribute(A.Kind, kind)
	target:SetAttribute(A.Level, 1)
	target:SetAttribute(A.Start, 120)
	quiet.add(T.Device, target)
	quiet.update(position(0), 120)
	assert(node(target, PLAYER) == nil, "inactive " .. kind)
	target:SetAttribute(A.Active, true)
	quiet.update(position(0), 121)
	local playing = assert(node(target, PLAYER), "manual " .. kind)
	ready(playing)
	quiet.update(position(0), 121)
	assert(playing.IsPlaying and node(playing, FADER).Volume > 0, "muted " .. kind)
	local sensor = part(R.Spa, 0.5)
	sensor.Size = cf(4, 8, Door.Depth).Position
	local gain = node(playing, FADER).Volume
	deps.ResidencePrivacyAudio.portal(sensor, 0)
	quiet.update(position(0), 121)
	local affected = kind == D.Jet or kind == D.Shower or kind == D.Laundry
	assert((node(playing, FADER).Volume < gain) == affected, "door treatment " .. kind)
	deps.ResidencePrivacyAudio.portal(sensor, nil)
	target:SetAttribute(A.Active, false)
	quiet.update(position(0), 122)
	assert(node(target, PLAYER) == nil and node(target, EMITTER) == nil, "idle " .. kind)
	quiet.remove(T.Device, target)
end
quietOwner:clean()
print("PASS residence media ignores scenery and follows only active devices")
