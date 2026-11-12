--!strict
-- Offline tests for the house text tiers' strength rule (brief 61 item 179; components.md section 1.2 and 2 "Text"):
-- the pure module studio/player/client/HudTypeRules.luau on Kit.Display's seven tiers (TextTiers, Tier<Name>Size and
-- Tier<Name>Role, as HudLook.tier reads them). It fails when a strength changes a tier's size, when Rest or Dim lands on
-- the wrong text role, when Full doesn't keep the tier's own look, when an unknown strength passes silently, or when
-- MoonType's strengths stop matching the house rule they delegate to. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_type.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local HudTypeRules = require("../client/HudTypeRules")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")
local MoonType = require("../client/MoonType")

local Kit = KitArg.load(...)
local D = Kit.Display
local Strength, TextRole = HudNames.Strength, HudNames.TextRole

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

-- each tier's full look from Kit.Display, as HudLook.tier reads it
local function full(tier: string): HudTypes.TierLook
	return { size = D["Tier" .. tier .. "Size"], role = D["Tier" .. tier .. "Role"] }
end

local function tiers(): { string }
	return string.split(D.TextTiers, ",")
end

test("Full (and no strength) keeps each of the seven tiers' own size and role", function()
	eq(#tiers(), 7, "Kit.Display.TextTiers")
	for _, tier in tiers() do
		local f = full(tier)
		for _, l in { HudTypeRules.look(f), HudTypeRules.look(f, Strength.Full) } do
			eq(l.size, f.size, tier .. " size")
			eq(l.role, f.role, tier .. " role")
		end
	end
end)

test("Rest is the tier's size in Secondary and Dim its size in Disabled, on every tier", function()
	for _, tier in tiers() do
		local f = full(tier)
		local rest, dim = HudTypeRules.look(f, Strength.Rest), HudTypeRules.look(f, Strength.Dim)
		eq(rest.size, f.size, tier .. " at Rest keeps its size")
		eq(rest.role, TextRole.Secondary, tier .. " at Rest")
		eq(dim.size, f.size, tier .. " at Dim keeps its size")
		eq(dim.role, TextRole.Disabled, tier .. " at Dim")
	end
end)

test("an unknown strength raises", function()
	local loud: any = "Loud" -- no strength of HudNames'
	local ok = pcall(function()
		HudTypeRules.look(full(HudNames.Tier.Value), loud)
	end)
	eq(ok, false, "an unknown strength")
end)

test("MoonType's strengths are the house rule's", function()
	local moonTiers: { MoonType.Tier } = { MoonType.Tier.Figure, MoonType.Tier.Item, MoonType.Tier.Tag }
	for _, tier: MoonType.Tier in moonTiers do
		local f = MoonType.look(tier)
		local strengths: { HudNames.Strength } = { Strength.Rest, Strength.Dim }
		for _, s: HudNames.Strength in strengths do
			local m, h = MoonType.look(tier, s), HudTypeRules.look(f, s)
			eq(m.size, h.size, tier .. " " .. s .. " size")
			eq(m.role, h.role, tier .. " " .. s .. " role")
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_type: " .. table.concat(failed, "; "))
end
