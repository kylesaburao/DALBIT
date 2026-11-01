-- Offline tests for the living photocards' pure parts (docs/DIRECTOR-HANDOFF.md "Next session's scope", answers 2, 5,
-- 9, 12-15) with the real Kit.Celeb.Living: the head-and-shoulders crop fits its box in the screen's view, the tilt and
-- the shimmer stay within their range and follow the viewer and the cursor, the blink's gaps stay in their range, the
-- held cards that move are the nearest within the radius up to the cap, every star has a pose, and a painted side
-- paints or rescales only for a real width that differs from the one it was painted at. Kit comes in as
-- source text with the stubs' host (studio/npc/tests/kitload.luau loads it), Plan straight from studio/build. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau \
--       kit studio/npc/tests/kit.luau
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local LivingFrame = require("../LivingFrame")
local LivingSchedule = require("../LivingSchedule")

local L = Kit.Celeb.Living
local EPS = 1e-9

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond, what: string)
	if not cond then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	check(math.abs(a - b) < 1e-6, string.format("%s: %.6f, not %.6f", what, a, b))
end

test("the answers' values: a 25-degree tilt, 40 studs, 4 cards at once", function()
	check(L.tilt == 25, "the tilt")
	check(L.radius == 40, "the radius")
	check(L.cap == 4, "the cap")
end)

test("every star has a pose with an id entry (0 until uploaded), each UNBROKEN member a different one", function()
	local seen = {}
	for id in Kit.Celeb.Stars do
		local pose = L.Portraits[id]
		check(type(pose) == "string", id .. ": no pose")
		check(type(L.Anim[pose]) == "number", id .. ": no id entry for " .. pose)
		check(seen[pose] == nil, id .. ": shares " .. pose)
		seen[pose] = true
	end
end)

test("the crop: its middle between the head's top and the chest, the whole box inside the view", function()
	-- an R15 rig's upper body in its own frame: the UpperTorso 2 wide, 1.6 tall, 1 deep with its top at 1.6; the head
	-- 1.2 tall on it
	local headTop, torsoTop, torsoH, torsoW, torsoD = 2.8, 1.6, 1.6, 2, 1
	for _, aspect in { 0.6, 0.86, 1, 1.4 } do
		local cy, distance = LivingFrame.crop(headTop, torsoTop, torsoH, torsoW, torsoD, aspect, L)
		local foot = torsoTop - L.foot * torsoH
		near(cy, (headTop + foot) / 2, "the middle")
		check(foot > torsoTop - torsoH and foot < torsoTop, "the foot on the torso: shoulders, not the waist")
		-- the box's half-height and half-width, seen from distance through the lens, fit inside the view
		local half = math.rad(L.FieldOfView) / 2
		local across = math.atan(math.tan(half) * aspect)
		check(math.atan((headTop - foot) / 2 / (distance - torsoD / 2)) <= half + EPS, "the head and chest in, tall")
		check(math.atan(torsoW / 2 / (distance - torsoD / 2)) <= across + EPS, "the shoulders in, across")
	end
end)

test("the yaw: the star's still view plus the tilt held within its range; reduce motion keeps the still view", function()
	near(LivingFrame.yaw("hexa", 0, false, L), 0, "a star with no turn, level")
	near(LivingFrame.yaw("hexa", 10, false, L), 10, "within range")
	near(LivingFrame.yaw("hexa", 90, false, L), L.tilt, "held at the range")
	near(LivingFrame.yaw("hexa", -90, false, L), -L.tilt, "held at the range the other way")
	near(LivingFrame.yaw("hexa", 20, true, L), 0, "still: no tilt")
	near(LivingFrame.yaw("han_seoah", 0, true, L), L.yaw.han_seoah, "SEOAH's turned still view")
	near(LivingFrame.yaw("han_seoah", 90, false, L), L.yaw.han_seoah + L.tilt, "her tilt on top")
end)

test("the shimmer follows the tilt across its travel, centred when level", function()
	near(LivingFrame.shimmer(0, L), 0, "level")
	near(LivingFrame.shimmer(L.tilt, L), L.shimmer.travel / 2, "one end")
	near(LivingFrame.shimmer(-L.tilt * 3, L), -L.shimmer.travel / 2, "the other, held")
end)

test("a held card's tilt: level straight ahead, the viewer's side at an angle, held within the range", function()
	near(LivingFrame.viewTilt(0, -10, L), 0, "straight ahead of the face")
	local d = math.rad(15)
	near(LivingFrame.viewTilt(10 * math.sin(d), -10 * math.cos(d), L), 15, "15 degrees to +X")
	near(LivingFrame.viewTilt(-10 * math.sin(d), -10 * math.cos(d), L), -15, "15 degrees to -X")
	near(LivingFrame.viewTilt(10, -1, L), L.tilt, "far to the side: held")
	near(LivingFrame.viewTilt(-1, 10, L), -L.tilt, "behind it: held")
end)

test("an album card's tilt: level at the middle, the range at either edge, the view to the cursor's side", function()
	near(LivingFrame.pointerTilt(0.5, L), 0, "the middle")
	near(LivingFrame.pointerTilt(0, L), L.tilt, "the left edge: the camera to the person's +X, the screen's left")
	near(LivingFrame.pointerTilt(1, L), -L.tilt, "the right edge")
	near(LivingFrame.pointerTilt(1.5, L), -L.tilt, "past the edge: held")
end)

test("the blink's gaps stay in their range, its closing short", function()
	local every = L.blink.every
	near(LivingFrame.blinkGap(0, L), every[1], "the shortest gap")
	near(LivingFrame.blinkGap(1, L), every[2], "the longest")
	near(LivingFrame.blinkGap(2, L), every[2], "a draw past 1: held")
	check(L.blink.shut > 0 and L.blink.shut < every[1], "the eyes shut briefly, well under a gap")
end)

test("the moving held cards: within the radius, the nearest first, at most the cap", function()
	local entries = {}
	for i, d in { 50, 5, 39, 40, 41, 12, 30, 1 } do
		table.insert(entries, { key = "c" .. i, distance = d })
	end
	local live = LivingSchedule.pick(entries, L.radius, L.cap)
	local n = 0
	for _ in live do
		n += 1
	end
	check(n == L.cap, "the cap: " .. n)
	for _, key in { "c8", "c2", "c6", "c7" } do -- 1, 5, 12, 30 studs
		check(live[key] == true, key .. " should move")
	end
	check(live.c3 == nil and live.c4 == nil, "farther ones hold while the cap is full")
	local few = LivingSchedule.pick({ { key = "a", distance = 40 }, { key = "b", distance = 40.5 } }, L.radius, L.cap)
	check(few.a == true and few.b == nil, "the radius is inclusive, nothing past it")
	check(next(LivingSchedule.pick({}, L.radius, L.cap)) == nil, "no cards, none move")
end)

test("the painted side follows its holder's width: only a real width that differs", function()
	check(not LivingFrame.resized(0, 0), "not laid out yet: nothing painted")
	check(LivingFrame.resized(0, 200), "the first real width paints")
	check(not LivingFrame.resized(200, 200), "the same width: nothing")
	check(LivingFrame.resized(200, 340), "a new width rescales")
	check(not LivingFrame.resized(200, 0), "a holder at 0 (unparented) keeps its paint")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
