--!strict
-- luau studio/services/ReplicatedStorage/DalbitShared/tests/residence93_runtime.luau
-- Player actions and independent state on one server. No engine animation,
-- aperture or sound playback is simulated by this suite.
local N = require("../Residence93Names")
local R = require("../Residence93Rules")
local Pose = require("../Residence93Pose")
local D, C, B, P = N.Device, N.Control, N.Deck, N.Pose

local function level(room: R.Room, sun: number): number
	return R.level(room.scene, room.manual, R.daylight(sun))
end
local singing, suite = R.room(N.Room.Karaoke), R.room(N.Room.Suite02)
local baseline = level(singing, 1)
assert(baseline < level(suite, 1) and baseline == level(singing, -1), "dim fixed karaoke opening")
assert(level(suite, 1) < level(suite, -1), "auto light must respond to exterior")
R.control(suite, C.Brightness)
local manual = suite.manual
assert(manual ~= nil and level(suite, 1) == level(suite, -1), "manual override lost")
R.control(suite, C.Brightness)
assert(suite.manual ~= manual and level(singing, 1) == baseline, "room brightness isolation")
local volume = singing.volume
R.control(suite, C.Volume)
local changed = suite.volume
assert(changed ~= volume and singing.volume == volume, "audio must not leak")
local first = suite.scene
local seen: { [string]: boolean } = {}
for _ = 1, 4 do
	R.control(suite, C.Scene)
	assert(suite.manual == nil and not seen[suite.scene], "scene cycle")
	assert(R.label(suite, C.Scene) == suite.scene, "show local preset only")
	assert(R.label(suite, C.Central) == "ALL " .. suite.scene, "preserve whole-home label")
	assert(R.label(suite, C.Brightness) == "BRIGHTNESS", "brightness remains independent")
	seen[suite.scene] = true
end
assert(first == suite.scene and level(suite, 1) < level(suite, -1), "return to automatic light")
R.control(singing, C.Central)
R.select(suite, singing.scene)
assert(suite.scene == singing.scene and suite.volume == changed, "central command must not mix rooms")
for _, action: N.Control in R.Kinds.control do
	local label = R.label(suite, action)
	assert(label == string.upper(label), label)
end

local bar = R.room(N.Room.Bar)
local bottles, counter = R.room(N.Room.BottleWash), R.room(N.Room.ApronLight)
assert(level(bottles, 1) == level(bar, 1) and level(counter, 1) == level(bar, 1), "coherent opening bar scene")
R.control(bottles, C.Brightness)
assert(bottles.manual ~= nil and counter.manual == nil and bar.manual == nil, "display and counter dim separately")
local left, right = R.device(), R.device()
assert(not left.active and not right.active, "no playback on arrival")
R.press(left, D.Deck, 10, nil)
R.press(right, D.Deck, 20, nil)
R.press(left, B.Loop, 21, right.start)
assert(left.loop and not right.loop and right.start == 20, "one deck loop")
local gain = left.gain
R.press(left, B.Fader, 22, nil)
assert(left.gain ~= gain and right.gain == gain, "independent faders")
R.press(left, B.Sync, 23, right.start)
assert(left.synced and left.start == right.start, "align an existing deck")
R.press(left, B.Cue, 24, nil)
assert(not left.synced and left.start == 24 and right.start == 20, "recue breaks sync")
R.press(left, D.Deck, 25, nil)
R.press(left, B.Sync, 26, nil)
assert(not left.active and not left.synced, "no partner cannot autostart deck")
for _, action: N.Device in
	{ D.TV, D.Cinema, D.Karaoke, D.Vinyl, D.Shower, D.Jet, D.Wok, D.Laundry, D.Mic, D.Piano } :: { N.Device }
do
	local mine, theirs = R.device(), R.device()
	R.press(mine, action, 5, nil)
	assert(mine.active and not theirs.active and mine.start == 5, action .. " must start individually")
	R.press(mine, action, 6, nil)
	assert(not mine.active and mine.level == 0, action .. " must stop")
end
local hearth = R.device()
R.press(hearth, D.Fire, 1, nil)
local low = hearth.level
R.press(hearth, D.Fire, 2, nil)
assert(low > 0 and hearth.level > low, "increase hearth brightness")
R.press(hearth, D.Fire, 3, nil)
assert(not hearth.active and hearth.level == 0, "extinguish")
assert(R.inHand(D.Sleeve) and R.loan(D.Sleeve) and R.loan(D.Mic) and not R.loan(D.Glass), "exclusive items")
assert(R.take(nil, D.Sleeve) == D.Sleeve and R.take(D.Sleeve, D.Sleeve) == nil, "borrow and return")
assert(R.inHand(D.Mic) and not R.inHand(D.Laundry), "appliance must stay in place")
assert(R.take(nil, D.Glass) == D.Glass and R.take(D.Glass, D.Mix) == nil, "handover at the mixer")
assert(R.take(nil, D.Wagashi) == D.Wagashi and R.take(D.Wagashi, D.Wagashi) == nil, "sweets")

assert(R.permitted(4, 4, true, true) and not R.permitted(5, 4, true, true), "reach")
assert(not R.permitted(1, 4, false, true) and not R.permitted(1, 4, true, false), "life and sight")
assert(not R.permitted(0 / 0, 4, true, true), "malformed distance")
assert(R.lean(-1, true, false) == 0 and R.lean(1, false, true) == 0, "requires both occupants")
assert(R.lean(-1, false, false) == 0 and R.lean(1, true, true) == -1, "paired consent")
assert(Pose.targets(P.Sit, 0, 1) == nil and Pose.targets(P.WC, 0, 1) == nil, "house sitting")
assert(not R.canRest(P.WC) and not R.canRest(P.Sit), "upright seats")
for _, kind in { P.Recline, P.Sleep, P.Lie, P.Soak } :: { N.Pose } do
	assert(R.canRest(kind), kind)
	local a = assert(Pose.targets(kind, R.lean(-1, true, true), 1))
	local b = assert(Pose.targets(kind, R.lean(1, true, true), 1))
	assert(a.offset > 0 and a.offset == -b.offset and a.turn == -b.turn and a.inside == -b.inside, kind)
	local solo = assert(Pose.targets(kind, 0, 1))
	assert(solo.inside == 0 and solo.offset == 0 and solo.pitch > 0, kind)
end
local lying = assert(Pose.targets(P.Lie, 0, 1))
assert(lying.pitch == 90 and lying.hip == 0 and lying.knee == 0 and lying.flat, "flat on pad")
assert(Pose.blend(0, 1) == 0 and Pose.blend(0.5, 1) == 0.5 and Pose.blend(1, 1) == 1, "pose ease and midpoint")
local epoch = 1739000000
local stroke = R.reverse(0, epoch)
local half, travelling = R.cloth(stroke, epoch + 0.8)
assert(travelling and math.abs(half - 0.5) < 1e-6, "late viewer shares the active curtain phase")
local back = R.reverse(stroke, epoch + 0.8)
assert(math.abs(R.cloth(back, epoch + 0.8) - half) < 1e-6, "no jump reversing cloth")
local returned, moving = R.cloth(back, epoch + 2)
assert(returned == 0 and not moving, "parked after reverse")
assert(R.cloth(R.reverse(back, epoch + 2), epoch + 8) == 1, "restart from parked")
local parked = N.CurtainStack * 8
local shift, width = R.fabric(parked / 2, parked, 1)
assert(math.abs(width - 8) < 1e-5 and math.abs(width - parked - 2 * shift) < 1e-5, "fixed curtain edge")
assert(R.fabric(parked, parked, 0) == 0, "parked drapes")
local up, height = R.roller(6, 6, 1)
assert(height > 0 and height < 6 and up + height / 2 == 3, "blind must stay below head")
print("PASS residence93 controls, isolation, scenes, poses, pairing, media, reach and fabric")
