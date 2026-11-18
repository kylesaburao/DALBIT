-- Offline tests for the tools' hold pose (brief 37 answers 94, 130, 82; brief 61's tray: ToolWorld.holdPose over
-- ToolPose, ServerScriptService/DalbitFood/ToolWorld.luau and ToolPose.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/tool_pose.luau studio/services/ServerScriptService/DalbitFood/ToolWorld.luau studio/services/ServerScriptService/DalbitFood/ToolPose.luau
-- ToolWorld's and ToolPose's sources are passed in and loaded on the new-wrapper stand-ins (tests/wrap_stage.luau):
-- each read of an Instance hands out a new wrapper, as Roblox does once the old one has been collected, so every call
-- here passes the character as a new wrapper. A stow has to stop the looped pose and an equip must load no second track
-- whichever wrapper it gets; the track is only found again on the character's Animator. A tray in hand (ToolPose.tray)
-- rides on the character's attribute for the same reason. The values are the tests' own (not Kit's). Exits with an
-- error when a test fails.
local twSrc, tpSrc = ...
assert(twSrc ~= nil and tpSrc ~= nil, "pass ToolWorld.luau's and ToolPose.luau's sources (see the header)")

local PourRules = require("../PourRules")
local ToolFlip = require("../ToolFlip")
local ToolNames = require("../../../ReplicatedStorage/DalbitFood/ToolNames")
local Stage = require("./wrap_stage")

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
local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local Instance, unwrap, again, fadeOut = Stage.Instance, Stage.unwrap, Stage.again, Stage.fadeOut

-- ---------------------------------------------------------------- ToolWorld, loaded on the stand-ins
local LEFT = "TestLeftHanded"
local KIT = {
	Npc = { Anim = { TestHold = 101, TestHoldLeft = 202, TestNone = 0 } },
	Food = {
		Tools = {
			Anims = { Hold = "TestHold", HoldLeft = "TestHoldLeft" },
			HoldPriority = "Action2",
			ToolAttr = {},
		},
		Eat = {},
		Detail = { Attr = {} },
		Hand = { LeftHandedAttr = LEFT },
	},
}
local owners = {} -- [character record] = its owner's wrapper
local game = {
	GetService = function(_, name)
		if name == "Players" then
			return {
				GetPlayerFromCharacter = function(_, char)
					return owners[unwrap(char)]
				end,
			}
		end
		return {}
	end,
}
local Enum = {
	AnimationPriority = {
		FromName = function(_, name)
			return name
		end,
	},
}
local warnings = {}
local ToolPose = Stage.load(tpSrc, "ToolPose", {}, { Enum = Enum }, warnings)
local ToolWorld = Stage.load(twSrc, "ToolWorld", {
	["./CarriedItems"] = {},
	["./HeldTools"] = {},
	["../../ReplicatedStorage/DalbitFood/ToolNames"] = ToolNames,
	["./PourRules"] = PourRules,
	["./ToolFlip"] = ToolFlip,
	["./PairInHand"] = require("../PairInHand"),
	["./ToolPose"] = ToolPose,
	["./ToolStore"] = {},
}, { game = game, Enum = Enum }, warnings)

local function newWorld(kit)
	local world = {}
	ToolWorld.install(world, { Kit = kit or KIT, items = {} })
	return world
end

-- a player's character with a Humanoid and its Animator
local function character()
	local char = Instance.new("Model")
	local h = Instance.new("Humanoid")
	h.Parent = char
	local animator = Instance.new("Animator")
	animator.Parent = h
	owners[unwrap(char)] = Instance.new("Player")
	return char
end
local function animatorOf(char)
	return char:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator")
end
local function loaded(char)
	return #unwrap(animatorOf(char)).tracks
end
-- the content ids of the tracks playing once every stopped track has faded out (time passing)
local function playing(char)
	fadeOut(animatorOf(char))
	local ids = {}
	for _, t in animatorOf(char):GetPlayingAnimationTracks() do
		table.insert(ids, t.Animation.AnimationId)
	end
	table.sort(ids)
	return table.concat(ids, ",")
end
local HOLD, HOLD_LEFT = "rbxassetid://101", "rbxassetid://202"

-- ---------------------------------------------------------------- tests
test("an equip plays the hold pose, looped", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	eq(playing(char), HOLD)
	eq(animatorOf(char):GetPlayingAnimationTracks()[1].Looped, true, "looped")
end)

test("a stow stops the pose, the character read as a new wrapper", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	world.holdPose(again(char), false)
	eq(playing(char), "", "nothing playing after a stow")
end)

test("an equip with the pose playing loads no second track", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	world.holdPose(again(char), true)
	eq(loaded(char), 1, "one track loaded")
	eq(playing(char), HOLD, "one playing")
end)

test("stow and equip again: one pose playing", function()
	local world = newWorld()
	local char = character()
	for _ = 1, 3 do
		world.holdPose(again(char), true)
		world.holdPose(again(char), false)
	end
	world.holdPose(again(char), true)
	eq(playing(char), HOLD, "one playing")
end)

test("a stow and an equip in one frame (one Tool replacing another): the pose plays on", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	world.holdPose(again(char), false)
	world.holdPose(again(char), true) -- the stopped track still fades out, listed as playing
	eq(loaded(char), 2, "a new track for the fading one")
	eq(playing(char), HOLD, "one pose playing once the fade ends")
	world.holdPose(again(char), true)
	eq(loaded(char), 2, "and no third")
end)

test("an equip while a stopped pose fades, then a stow: nothing playing", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	world.holdPose(again(char), false)
	world.holdPose(again(char), true)
	world.holdPose(again(char), false)
	eq(playing(char), "", "nothing playing after the fades")
end)

test("turning LEFT-HANDED between equips swaps the pose, never both", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	owners[unwrap(char)]:SetAttribute(LEFT, true)
	world.holdPose(again(char), true)
	eq(playing(char), HOLD_LEFT, "the left pose alone")
	world.holdPose(again(char), false)
	eq(playing(char), "", "and stopped")
end)

test("an id not uploaded yet is skipped and warned", function()
	local kit = table.clone(KIT)
	kit.Food = table.clone(KIT.Food)
	kit.Food.Tools = table.clone(KIT.Food.Tools)
	kit.Food.Tools.Anims = { Hold = "TestNone", HoldLeft = "TestNone" }
	local world = newWorld(kit)
	local char = character()
	local before = #warnings
	world.holdPose(again(char), true)
	eq(loaded(char), 0, "nothing loaded")
	eq(#warnings, before + 1, "warned")
end)

-- ---------------------------------------------------------------- a tray in hand (ToolPose.tray, brief 61)
local function directPose()
	return ToolPose.new({
		ids = KIT.Npc.Anim,
		hold = KIT.Food.Tools.Anims.Hold,
		holdLeft = KIT.Food.Tools.Anims.HoldLeft,
		priority = KIT.Food.Tools.HoldPriority,
	}, "test")
end

test("a tray in hand stops the hold pose and an equip plays none", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	directPose().tray(again(char), true)
	eq(ToolPose.trayHeld(again(char)), true, "held, read on a new wrapper")
	eq(playing(char), "", "stopped by the tray")
	world.holdPose(again(char), true)
	eq(playing(char), "", "no pose while the tray is in hand")
end)

test("the tray set down plays nothing until the tool's owner asks again", function()
	local world = newWorld()
	local char = character()
	local pose = directPose()
	pose.tray(again(char), true)
	pose.tray(again(char), false)
	eq(ToolPose.trayHeld(again(char)), false, "cleared")
	eq(playing(char), "", "nothing played by the set-down")
	world.holdPose(again(char), true)
	eq(playing(char), HOLD, "the pose again")
end)

test("a second caller's pose (a work tool's) finds the first's track: one pose", function()
	local world = newWorld()
	local char = character()
	world.holdPose(again(char), true)
	directPose().hold(again(char), true, false)
	eq(loaded(char), 1, "one track loaded")
	directPose().hold(again(char), false, false)
	eq(playing(char), "", "and either caller stops it")
end)

test("the left hand's pose by the caller's word", function()
	local char = character()
	directPose().hold(again(char), true, true)
	eq(playing(char), HOLD_LEFT, "left")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("tool_pose: " .. table.concat(failed, "; "))
end
