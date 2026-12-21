--!strict
-- Offline tests for the house Card's states (brief 61 item 179; components.md section 5 "Card"): the pure module
-- studio/player/client/HudCardRules.luau, which HudCard paints by, on Kit.Display's transparencies. It fails when a
-- state paints the wrong ring (Rest the rest ring, Selected lit, Unavailable disabled), when hover stops lifting a resting
-- ring to HoverRingTransparency or dims a lit one, when a press stops tinting the face, when Unavailable takes a press or
-- reacts to the pointer, or when the name's and amount's strengths drift (Full and Rest; Dim when unavailable). Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_card.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local ButtonRoles = require("../client/ButtonRoles")
local HudCardRules = require("../client/HudCardRules")
local HudNames = require("../client/HudNames")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local PickState = HudNames.PickState
local Strength = HudNames.Strength
local Interaction = ButtonRoles.Interaction

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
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

local TOKENS: HudTypes.CardTokens = {
	ringRest = D.RingTransparency,
	ringLit = D.RingLitTransparency,
	ringDisabled = D.RingDisabledTransparency,
	hoverRing = D.HoverRingTransparency,
	face = D.TrackFillTransparency,
	press = D.SelectedFillTransparency,
}
local POINTERS: { ButtonRoles.Interaction } = { Interaction.Idle, Interaction.Hover, Interaction.Press }

test("keyboard activation follows the current card permission without pointer state", function()
	local presses = 0
	for _, state in { PickState.Rest, PickState.Unavailable, PickState.Selected } do
		if HudCardRules.look(state :: HudNames.PickState, Interaction.Idle, TOKENS).presses then
			presses += 1
		end
	end
	assert(presses == 2, "unavailable cards must reject activation")
end)

test("Rest: the rest ring on the TrackFill glass, Full name, Rest amount, takes a press", function()
	local l = HudCardRules.look(PickState.Rest, Interaction.Idle, TOKENS)
	eq(l.ring, D.RingTransparency, "ring")
	eq(l.face, D.TrackFillTransparency, "face")
	eq(l.name, Strength.Full, "name")
	eq(l.amount, Strength.Rest, "amount")
	eq(l.presses, true, "presses")
end)

test("hover lifts a resting ring to HoverRingTransparency and leaves a lit one lit", function()
	eq(HudCardRules.look(PickState.Rest, Interaction.Hover, TOKENS).ring, D.HoverRingTransparency, "rest hovered")
	eq(HudCardRules.look(PickState.Selected, Interaction.Hover, TOKENS).ring, D.RingLitTransparency, "selected")
end)

test("a press tints the face with SelectedFillTransparency", function()
	eq(HudCardRules.look(PickState.Rest, Interaction.Press, TOKENS).face, D.SelectedFillTransparency, "rest")
	eq(HudCardRules.look(PickState.Selected, Interaction.Press, TOKENS).face, D.SelectedFillTransparency, "selected")
end)

test("Selected: the lit ring, Full name, takes a press", function()
	local l = HudCardRules.look(PickState.Selected, Interaction.Idle, TOKENS)
	eq(l.ring, D.RingLitTransparency, "ring")
	eq(l.face, D.TrackFillTransparency, "face")
	eq(l.name, Strength.Full, "name")
	eq(l.presses, true, "presses")
end)

test("Unavailable: the disabled ring, Dim words, no press, and the pointer changes nothing", function()
	for _, pointer: ButtonRoles.Interaction in POINTERS do
		local l = HudCardRules.look(PickState.Unavailable, pointer, TOKENS)
		eq(l.ring, D.RingDisabledTransparency, pointer .. " ring")
		eq(l.face, D.TrackFillTransparency, pointer .. " face")
		eq(l.name, Strength.Dim, pointer .. " name")
		eq(l.amount, Strength.Dim, pointer .. " amount")
		eq(l.presses, false, pointer .. " presses")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_card: " .. table.concat(failed, "; "))
end
