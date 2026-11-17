--!strict
-- The glowsticks as a hotbar Tool (brief 37 answers 16, 44, 131, 135): each player carries one Tool named
-- ClubNames.Tool.Glowsticks in their Backpack, with no Handle (RequiresHandle false), not droppable, and the gear
-- attribute Kit.Food.Tools.GearAttribute set to Kit.Food.Tools.GearDance, so the food system's hotbar shows it as gear
-- with the DANCE violet ring and never counts it toward Kit.Food.Tools.Max. Equipping it is Roblox's one equipped
-- tool: it puts away whatever else was in hand (a drink), and equipping anything else puts it away. The Tool is only
-- the switch: the sticks in the hands are the player system's (Emotes.server puts them on and off from changed).
--   ClubStickTool.give(player)         -- the player's Tool for their current character, in their Backpack: made once
--                                      -- per character (a second call for the same character keeps the one it has),
--                                      -- the previous character's taken away (reported off first if it was on).
--                                      -- Emotes.server calls it as each character's Humanoid arrives
--   ClubStickTool.equipped(player) -> boolean -- whether the sticks are on: the Tool in the character's hand and the
--                                      -- character alive (ClubStickToolRules.held), as last told to the handlers
--   ClubStickTool.set(player, on)      -- on equips the Tool (Humanoid:EquipTool); off unequips (Humanoid:UnequipTools)
--                                      -- only when this Tool is the one in hand; asking for the state it is in does
--                                      -- nothing (ClubStickToolRules.act). Dropped, warned, with no Tool, a stale
--                                      -- character or no living Humanoid for on
--   ClubStickTool.changed(handler) -> disconnect -- handler(player, on) runs (task.spawn) each time the state flips:
--                                      -- from the Tool's Equipped, Unequipped and AncestryChanged and the Humanoid's
--                                      -- Died at most once per Kit.Emotes.SticksGap (the client equips the Tool itself,
--                                      -- at any rate, and each flip makes or destroys the sticks in the hands): a flip
--                                      -- within the gap waits out the rest of it, then the Tool's state then applies
--                                      -- (ToolFlip.flip), so a burst ends in the real final state. The Tool's
--                                      -- Destroying, a new character's give and the player leaving tell off at once.
--                                      -- The returned function unsubscribes
-- State: this module owns `state` (below), written here alone: each player's record (their Tool, the character it was
-- given for, the state last told and when, the waiting look's task, its connections), the changed handlers, the
-- player-leave hook (made on the first give, kept for the server's life) and the warnings said. A record's waiting
-- task is cancelled when the record goes (release) or its Tool is destroyed.
-- Names ClubNames (ReplicatedStorage.DalbitClub), the module and folder names ClubLifeNames; decisions
-- ClubStickToolRules, the flip gap ToolFlip (ServerScriptService.DalbitFood); offline test studio/club/tests/sticktool.luau.
-- ModuleScript at ServerScriptService.DalbitClub.ClubStickTool. Mirror of studio/club/ClubStickTool.luau in the
-- project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local LifeNames = require("./ClubLifeNames")
local Rules = require("./ClubStickToolRules")
local ToolFlip = require(game:GetService("ServerScriptService").DalbitFood.ToolFlip)

local M = LifeNames.Module
-- the other folders' modules: each one's type from its fixed location (never run)
type Kit = typeof(require(ServerStorage.DalbitBuild.Kit))
type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
local ClubNames = require(ReplicatedStorage:WaitForChild(M.DalbitClub):WaitForChild(M.ClubNames)) :: ClubNames
local Kit = require(ServerStorage:WaitForChild(M.DalbitBuild):WaitForChild(M.Kit)) :: Kit

local TOOLS = Kit.Food.Tools
local GAP = Kit.Emotes.SticksGap
local ACT, STEP = Rules.ACT, ToolFlip.STEP
-- the class names made or found
local CLASS = table.freeze({ Tool = "Tool", Backpack = "Backpack", Humanoid = "Humanoid" })
local WARN_PREFIX = "ClubStickTool: "

local ClubStickTool = {}

export type Handler = (player: Player, on: boolean) -> ()
-- on: the state last told to the handlers, at onAt (os.clock; nil before the first); waiting: the task that looks at
-- the Tool again once the gap has passed
type Record = {
	tool: Tool,
	character: Model,
	on: boolean,
	onAt: number?,
	waiting: thread?,
	connections: { RBXScriptConnection },
}

local state = {
	records = {} :: { [Player]: Record },
	handlers = {} :: { Handler },
	leaving = nil :: RBXScriptConnection?,
	warned = {} :: { [string]: boolean },
}

local function warnOnce(reason: string)
	if state.warned[reason] == nil then
		state.warned[reason] = true
		warn(WARN_PREFIX .. reason)
	end
end

local function humanoidOf(character: Model): Humanoid?
	return character:FindFirstChildOfClass(CLASS.Humanoid) :: Humanoid?
end

local function isAlive(humanoid: Humanoid?): boolean
	return humanoid ~= nil and humanoid.Health > 0
end

-- the record's state becomes on, now; the handlers hear a flip
local function report(player: Player, rec: Record, on: boolean)
	if rec.on == on then
		return
	end
	rec.on, rec.onAt = on, os.clock()
	for _, handler in table.clone(state.handlers) do
		task.spawn(handler, player, on)
	end
end

-- the record's waiting look, if any, is cancelled
local function stopWaiting(rec: Record)
	local waiting = rec.waiting
	if waiting ~= nil then
		rec.waiting = nil
		task.cancel(waiting)
	end
end

-- the record's state from the world: the Tool in its character's hand and the character alive, told at most once per
-- GAP (a flip within it looks again once the gap has passed). A record that is no longer the player's (a later
-- character's give replaced it) is left as it is
local function sync(player: Player, rec: Record)
	if state.records[player] ~= rec then
		return
	end
	local want = Rules.held(rec.tool.Parent == rec.character, isAlive(humanoidOf(rec.character)))
	local step, wait = ToolFlip.flip(want, rec.on, rec.onAt, os.clock(), GAP, rec.waiting ~= nil)
	if step == STEP.Apply then
		report(player, rec, want)
	elseif step == STEP.Wait then
		rec.waiting = task.delay(wait, function()
			rec.waiting = nil
			sync(player, rec)
		end)
	end
end

-- the record's waiting look and connections go, then its Tool
local function release(rec: Record)
	stopWaiting(rec)
	for _, c in rec.connections do
		c:Disconnect()
	end
	table.clear(rec.connections)
	rec.tool:Destroy()
end

-- the player-leave hook, made once and kept for the server's life: the leaver's record goes (reported off)
local function hookLeaving()
	if state.leaving ~= nil then
		return
	end
	state.leaving = Players.PlayerRemoving:Connect(function(player: Player)
		local rec = state.records[player]
		if rec ~= nil then
			state.records[player] = nil
			report(player, rec, false)
			release(rec)
		end
	end)
end

local function makeTool(): Tool
	local tool = Instance.new(CLASS.Tool) :: Tool
	tool.Name = ClubNames.Tool.Glowsticks
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool:SetAttribute(TOOLS.GearAttribute, TOOLS.GearDance)
	return tool
end

-- the record's connections: every way the Tool goes in or out of the hand, the character's death and the Tool's end
local function watch(player: Player, rec: Record, humanoid: Humanoid)
	local function resync()
		sync(player, rec)
	end
	local tool = rec.tool
	table.insert(rec.connections, tool.Equipped:Connect(resync))
	table.insert(rec.connections, tool.Unequipped:Connect(resync))
	table.insert(rec.connections, tool.AncestryChanged:Connect(resync))
	table.insert(rec.connections, humanoid.Died:Connect(resync))
	table.insert(
		rec.connections,
		tool.Destroying:Connect(function()
			stopWaiting(rec)
			if state.records[player] == rec then
				report(player, rec, false)
			end
		end)
	)
end

function ClubStickTool.give(player: Player)
	local character = player.Character
	local backpack = player:FindFirstChildOfClass(CLASS.Backpack)
	local humanoid = if character ~= nil then humanoidOf(character) else nil
	if character == nil or backpack == nil or humanoid == nil then
		warnOnce("a player with no character, Backpack or Humanoid was given no glowsticks Tool")
		return
	end
	local old = state.records[player]
	if old ~= nil and old.character == character and (old.tool.Parent == backpack or old.tool.Parent == character) then
		return -- this character has its Tool already
	end
	if old ~= nil then
		report(player, old, false)
		release(old)
	end
	hookLeaving()
	local rec: Record =
		{ tool = makeTool(), character = character, on = false, onAt = nil, waiting = nil, connections = {} }
	state.records[player] = rec
	watch(player, rec, humanoid)
	rec.tool.Parent = backpack
end

function ClubStickTool.equipped(player: Player): boolean
	local rec = state.records[player]
	return rec ~= nil and rec.on
end

function ClubStickTool.set(player: Player, on: boolean)
	local rec = state.records[player]
	if rec == nil or rec.tool.Parent == nil then
		warnOnce("a glowsticks set for a player with no glowsticks Tool is dropped")
		return
	elseif rec.character ~= player.Character then
		warnOnce("a glowsticks set for a player whose Tool belongs to an earlier character is dropped")
		return
	end
	local humanoid = humanoidOf(rec.character)
	local act = Rules.act(on, rec.tool.Parent == rec.character, isAlive(humanoid))
	if act == ACT.None then
		if on and not isAlive(humanoid) then
			warnOnce("a glowsticks set on for a player with no living Humanoid is dropped")
		end
		return
	elseif humanoid == nil then
		warnOnce("a glowsticks set for a character with no Humanoid is dropped")
		return
	end
	if act == ACT.Equip then
		humanoid:EquipTool(rec.tool)
	else
		humanoid:UnequipTools()
	end
end

function ClubStickTool.changed(handler: Handler): () -> ()
	table.insert(state.handlers, handler)
	return function()
		local at = table.find(state.handlers, handler)
		if at ~= nil then
			table.remove(state.handlers, at)
		end
	end
end

return table.freeze(ClubStickTool)
