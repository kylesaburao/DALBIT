--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_media.luau kit studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaAcoustics.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaAudio.luau
-- Exercises the projection, actual room mixer and current library keys
-- offline. Mock audio nodes hold graph properties only. No audio is loaded.
local kitSrc, doorsSrc, audioSrc = ...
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
assert(Rules.projection(4, 6, 0, 0, 1) == nil, "unrepresentable FOV")
assert(Rules.projection(4, 6, 5, 0, 8) == nil, "extreme oblique overscan")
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
assert(Rules.record(lib, D.Deck, nil) == nil and Rules.record(lib, D.Mic, nil) == nil, "no guessed recording")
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
assert(node(deck, PLAYER) == nil, "no music on arrival")
Controls.press(state, D.Deck, 100, nil)
publish()
sound.update(position(-3), 100)
local player = assert(node(deck, PLAYER), "manual start")
assert(node(left, EMITTER) ~= nil and node(right, EMITTER) ~= nil and node(deck, EMITTER) == nil, "speaker outputs")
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
Controls.press(state, N.Deck.Fader, 110, nil)
publish()
sound.update(position(-3), 110)
assert(node(left, EMITTER) == nil, "fader mute")
print("PASS residence manual deck transport, tower outputs, volume and door isolation")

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
