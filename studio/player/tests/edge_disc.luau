--!strict
-- Offline tests for the right-edge disc's look rules (studio/player/client/EdgeDiscRules.luau): which ring, icon,
-- motion and hover label a disc shows for its state (Rest, Lit, Unavailable), hovered, its motion and reduce motion, a
-- motion's glow
-- period, and an outside level's glow (when it drives, at rest or lit, and the ring and glow strengths it maps to). The
-- periods passed in stand for Kit.Display's BreathePeriod and PulsePeriod, and the strengths for its ring and glow
-- transparencies: any distinct values, read by the disc from Kit. It also fails when a rail disc's hover label (every
-- Kit.Display.EdgeButtons entry, and the DJ LINE disc's) stands in a box no wider than its words, which the engine
-- reports as overflowing (the in-Studio overlap gate's MOON and DJ LINE label FAILs), or stays on screen once hidden.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/edge_disc.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local EdgeDiscRules = require("../client/EdgeDiscRules")
local EdgeSlot = require("../client/EdgeSlot")
local HudLayout = require("../client/HudLayout")
local Scale = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local SettingsView = require("../client/SettingsView")
local HudFontMetrics = require("../client/HudFontMetrics")
local HudNames = require("../client/HudNames")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)

local Motion, Ring, State = HudNames.Motion, EdgeDiscRules.Ring, HudNames.State
local BREATHE, PULSE = 2, 1 -- stand-ins: any two distinct periods
local REST, DIM, LIT, CLEAR, PEAK = 0.5, 0.25, 0, 1, 0.75 -- stand-ins: any ring and glow strengths (exact in binary)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("native, scaled and Settings discs share hit centres, outer diameter and face through resize", function()
	local D = Kit.Display
	-- Studio screenshot viewport, a narrow touch view and a tall desktop.
	for _, device in { { 1251, 619 }, { 844, 390 }, { 1920, 1080 } } do
		local w, h = device[1], device[2]
		local s = Scale.scale(h, D)
		local phone = EdgeSlot.phone(w, h, D.PhoneShortSide)
		local diameter = if phone then D.ScreenCompactDisc else D.ScreenDisc
		local screen = {
			w = w,
			h = h,
			phone = phone,
			safe = { left = 0, right = 0, top = 0, bottom = 0 },
			movement = {},
			scale = s,
		}
		local shown = EdgeSlot.shown({
			GetAttribute = function()
				return true
			end,
		}, D.EdgePresence)
		local previous: number? = nil
		for _, name in string.split(D.EdgeButtons, ",") do
			local slot = assert(EdgeSlot.place(D.EdgeButtons, name, shown, h, s, D, nil, nil), "disc is in the rail")
			local native = math.floor(s * D.ButtonSize)
			local center = w - math.floor(slot.inset) - native / 2
			local rise = math.modf(slot.rise)
			local x, y = EdgeSlot.relative(slot, w, h)
			local settings = assert(SettingsView.rail(screen, D.EdgeButtons, name, shown, D), "settings geometry")
			eq(math.round(x * w * 2), center * 2, name .. " scaled X in half pixels")
			eq(math.round(y * h * 2), h - 2 * rise, name .. " scaled Y in half pixels")
			local outer = math.min(native, diameter)
			eq(settings.h, outer, name .. " hit covers the drawing")
			if slot.column == 1 then
				eq(settings.x, math.ceil(center - outer / 2), name .. " full screen X")
				if previous ~= nil then
					eq(previous - settings.y, outer + D.ScreenGap, name .. " full screen Y step")
				end
				previous = settings.y
			end
			for _, parent in { 1, s } do
				local hit = if parent == 1 then native else EdgeSlot.inUnits(slot, s).size
				local scale = EdgeDiscRules.artScale(hit, hit * parent, D.ScreenDisc, diameter) * parent
				local face = HudLayout.discFace(D.ScreenDisc, D.RingWidth)
				eq(math.round((face + 2 * D.RingWidth) * scale), math.min(native, diameter), name .. " outer diameter")
				eq(
					math.round(face * scale),
					math.round(face * math.min(native, diameter) / D.ScreenDisc),
					name .. " face"
				)
			end
		end
	end
end)

test("the hover pill clears the innermost column at both densities", function()
	local D = Kit.Display
	for _, diameter in { D.ScreenCompactDisc, D.ScreenDisc } do
		local scale = diameter / D.ScreenDisc
		local face = HudLayout.discFace(D.ScreenDisc, D.RingWidth) * scale
		local pitch = (D.ButtonSize + D.ButtonGap) * D.MinScale
		for _, distance in { 0, pitch, 2 * pitch } do
			local anchor = EdgeDiscRules.labelAnchor(distance, face)
			local fromFace = (HudLayout.hoverLabel(D.ScreenDisc, D.RowGap) - D.RingWidth) * scale
			local right = face * (anchor - 0.5) - fromFace
			local innerLeft = -distance - diameter / 2
			eq(math.round(innerLeft - right), math.round(D.RowGap * scale), "clearance at " .. distance)
		end
	end
end)

test("the configured touch action fits inside the disc ring at action size", function()
	local D = Kit.Display
	for _, pair in { { D.ScreenCompactDisc, D.ScreenCompactAction }, { D.ScreenDisc, D.ScreenAction } } do
		local width = EdgeDiscRules.labelWidth(Kit.Player.SprintLabel, pair[2])
		assert(width <= HudLayout.discFace(pair[1], D.RingWidth), "touch label fits without a second hover pill")
	end
end)

test("idle rail icon stays bright independently of ring and eligibility", function()
	local rail = EdgeDiscRules.look(State.Rest, false, Motion.Still, false, true)
	eq(rail.icon, State.Lit, "idle rail icon")
	eq(rail.ring, Ring.Rest, "idle ring")
	eq(EdgeDiscRules.look(State.Unavailable, false, Motion.Still, false, true).icon, State.Unavailable, "unavailable")
	eq(EdgeDiscRules.look(State.Rest, false, Motion.Still, false, false).icon, State.Rest, "off-rail symbol unaffected")
end)

local MOTIONS: { HudNames.Motion } = { Motion.Still, Motion.Breathe, Motion.Pulse }

test("lit: full ring and icon, still, no hover label (it would cover the open panel), whatever else", function()
	for _, motion: HudNames.Motion in MOTIONS do
		for _, hovered in { false, true } do
			for _, reduce in { false, true } do
				local look = EdgeDiscRules.look(State.Lit, hovered, motion, reduce)
				eq(look.ring, Ring.Lit, "ring")
				eq(look.icon, State.Lit, "icon")
				eq(look.motion, Motion.Still, "motion")
				eq(look.label, false, "label")
			end
		end
	end
end)

test("hovered at rest: the hover ring, icon lit, still, its label shown", function()
	for _, motion: HudNames.Motion in MOTIONS do
		local look = EdgeDiscRules.look(State.Rest, true, motion, false)
		eq(look.ring, Ring.Hover, "ring")
		eq(look.icon, State.Lit, "icon")
		eq(look.motion, Motion.Still, "motion")
		eq(look.label, true, "label")
	end
end)

test("at rest: the resting ring and icon, its own motion, no label", function()
	for _, motion: HudNames.Motion in MOTIONS do
		local look = EdgeDiscRules.look(State.Rest, false, motion, false)
		eq(look.ring, Ring.Rest, "ring")
		eq(look.icon, State.Rest, "icon")
		eq(look.motion, motion, "motion")
		eq(look.label, false, "label")
	end
end)

test("reduce motion: at rest it holds still", function()
	for _, motion: HudNames.Motion in MOTIONS do
		eq(EdgeDiscRules.look(State.Rest, false, motion, true).motion, Motion.Still, "motion " .. motion)
	end
end)

test("hoverable: only while available, visible and in the game", function()
	eq(EdgeDiscRules.hoverable(State.Rest, true, true), true, "shown at rest")
	eq(EdgeDiscRules.hoverable(State.Lit, true, true), true, "shown lit")
	eq(EdgeDiscRules.hoverable(State.Rest, false, true), false, "hidden at rest")
	eq(EdgeDiscRules.hoverable(State.Lit, false, true), false, "hidden lit")
	eq(EdgeDiscRules.hoverable(State.Rest, true, false), false, "removed at rest")
	eq(EdgeDiscRules.hoverable(State.Lit, true, false), false, "removed lit")
	eq(EdgeDiscRules.hoverable(State.Unavailable, true, true), false, "unavailable")
end)

test("unavailable: dimmed ring and icon, still, no hover, no label", function()
	for _, motion: HudNames.Motion in MOTIONS do
		for _, hovered in { false, true } do
			local look = EdgeDiscRules.look(State.Unavailable, hovered, motion, false)
			eq(look.ring, Ring.Unavailable, "ring")
			eq(look.icon, State.Unavailable, "icon")
			eq(look.motion, Motion.Still, "motion")
			eq(look.label, false, "label")
		end
	end
end)

test("period: breathe and pulse take theirs, still none", function()
	eq(EdgeDiscRules.period(Motion.Breathe, BREATHE, PULSE), BREATHE, "breathe")
	eq(EdgeDiscRules.period(Motion.Pulse, BREATHE, PULSE), PULSE, "pulse")
	eq(EdgeDiscRules.period(Motion.Still, BREATHE, PULSE), nil, "still")
end)

test("driven: an outside level drives at rest or lit, unhovered, reduce off", function()
	eq(EdgeDiscRules.driven(State.Rest, false, false), true, "at rest")
	eq(EdgeDiscRules.driven(State.Rest, true, false), false, "hovered")
	eq(EdgeDiscRules.driven(State.Rest, false, true), false, "reduce motion")
	eq(EdgeDiscRules.driven(State.Lit, false, false), true, "lit")
	eq(EdgeDiscRules.driven(State.Lit, true, false), false, "lit hovered")
	eq(EdgeDiscRules.driven(State.Lit, false, true), false, "lit under reduce motion")
	eq(EdgeDiscRules.driven(State.Unavailable, false, false), false, "unavailable")
end)

test("ringFloor: the resting ring at rest, the dim end while lit", function()
	eq(EdgeDiscRules.ringFloor(State.Rest, REST, DIM), REST, "at rest")
	eq(EdgeDiscRules.ringFloor(State.Lit, REST, DIM), DIM, "lit")
end)

test("lit level: the ring from the dim end (0) to fully lit (1), the glow clear to peak", function()
	local floor = EdgeDiscRules.ringFloor(State.Lit, REST, DIM)
	local ring, glow = EdgeDiscRules.glowAt(0, floor, LIT, CLEAR, PEAK)
	eq(ring, DIM, "ring at 0")
	eq(glow, CLEAR, "glow at 0")
	ring, glow = EdgeDiscRules.glowAt(1, floor, LIT, CLEAR, PEAK)
	eq(ring, LIT, "ring at 1")
	eq(glow, PEAK, "glow at 1")
	ring = EdgeDiscRules.glowAt(0.5, floor, LIT, CLEAR, PEAK)
	eq(ring, (DIM + LIT) / 2, "ring at half")
end)

test("glowAt: level 0 rests, 1 lights, between mixes, outside held", function()
	local ring, glow = EdgeDiscRules.glowAt(0, REST, LIT, CLEAR, PEAK)
	eq(ring, REST, "ring at 0")
	eq(glow, CLEAR, "glow at 0")
	ring, glow = EdgeDiscRules.glowAt(1, REST, LIT, CLEAR, PEAK)
	eq(ring, LIT, "ring at 1")
	eq(glow, PEAK, "glow at 1")
	ring, glow = EdgeDiscRules.glowAt(0.5, REST, LIT, CLEAR, PEAK)
	eq(ring, (REST + LIT) / 2, "ring at half")
	eq(glow, (CLEAR + PEAK) / 2, "glow at half")
	ring, glow = EdgeDiscRules.glowAt(-1, REST, LIT, CLEAR, PEAK)
	eq(ring, REST, "ring below 0")
	eq(glow, CLEAR, "glow below 0")
	ring, glow = EdgeDiscRules.glowAt(2, REST, LIT, CLEAR, PEAK)
	eq(ring, LIT, "ring above 1")
	eq(glow, PEAK, "glow above 1")
end)

test("every rail disc's hover label stands in a box wider than its words, and leaves the screen once hidden", function()
	local D = Kit.Display
	local words: { string } = string.split(D.EdgeButtons, ",")
	table.insert(words, Kit.DjLine.EdgeName)
	for _, w in words do
		local shown = string.upper(w)
		for _, px in { D.LabelTextSize, D.LabelTextSize * D.MinScale, D.LabelTextSize * D.MaxScale } do
			local need = HudFontMetrics.width(shown, px)
			local box = EdgeDiscRules.labelWidth(w, px)
			assert(
				box >= need + 1,
				string.format("%s at %.1f px: a %.1f px box for %.2f px of words", shown, px, box, need)
			)
			eq(box, math.floor(box), shown .. ": a whole px box")
		end
	end
	eq(EdgeDiscRules.labelShown(true, false), true, "shown")
	eq(EdgeDiscRules.labelShown(false, true), true, "fading out")
	eq(EdgeDiscRules.labelShown(false, false), false, "hidden")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("edge disc tests failed: " .. table.concat(failed, "; "))
end
