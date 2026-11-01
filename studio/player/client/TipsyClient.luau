--!strict
-- The local player's tipsy state for the client's HUD (the tipsy indicator, brief 37 answers 116 to 123; contract C5,
-- docs/detail-notes/6b/6b3-c5-tipsy.md): thin glue over the pure machine (Tipsy) that reads the two attributes the
-- server tracker (ServerScriptService.DalbitPlayer.TipsyTracker, their one writer) keeps on the local character:
-- Kit.Food.Tipsy.LevelAttribute (absent is 0, sober) and DropAtAttribute (the next drop's server time; absent with no
-- drop to come). It holds no state of its own: each call reads the character, and each `changed` subscription owns its
-- connections until its disconnect function runs.
--
-- API:
--   level() -> number                     the local character's level, 0 sober to #Kit.Food.Tipsy.Steps (0 with no
--                                         character)
--   decayProgress() -> number             the share of the current level's DecayPeriod still left before its drop
--                                         (Tipsy.decayProgress on workspace:GetServerTimeNow()): 1 just after a drink
--                                         or a drop, 0 at the drop, 0 when sober. Time-based: sample it each frame
--                                         while the ring shows (it reads two attributes and allocates nothing)
--   changed(fn) -> Disconnect             calls fn(level) each time the local character's level differs from the one
--                                         last reported (a drink, a drop, a new character starting sober); not called
--                                         on subscribing (read level() then). The returned function disconnects it
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyClient (client only: it reads Players.LocalPlayer). Mirror of
-- studio/player/client/TipsyClient.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAMES = table.freeze({
	Shared = "DalbitShared",
	Kit = "Kit",
})
-- the shared Kit's type from its static path; the runtime require below waits for it by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local Kit = require(ReplicatedStorage:WaitForChild(NAMES.Shared):WaitForChild(NAMES.Kit)) :: KitT
local Tipsy = require("./Tipsy")

local RULES = Kit.Food.Tipsy
local LEVEL: string = RULES.LevelAttribute
local DROP_AT: string = RULES.DropAtAttribute

local TipsyClient = {}

-- ends a `changed` subscription: disconnects everything it made
export type Disconnect = () -> ()

local function levelOf(model: Model?): number
	local value = if model ~= nil then model:GetAttribute(LEVEL) else nil
	if type(value) ~= "number" then
		return 0
	end
	return math.clamp(value, 0, Tipsy.maxLevel(RULES))
end

function TipsyClient.level(): number
	return levelOf(Players.LocalPlayer.Character)
end

function TipsyClient.decayProgress(): number
	local model = Players.LocalPlayer.Character
	if model == nil then
		return 0
	end
	local value = model:GetAttribute(DROP_AT)
	local dropAt = if type(value) == "number" then value else nil
	return Tipsy.decayProgress(RULES, levelOf(model), dropAt, workspace:GetServerTimeNow())
end

function TipsyClient.changed(fn: (level: number) -> ()): Disconnect
	local player = Players.LocalPlayer
	local last = levelOf(player.Character)
	local characterConnections: { RBXScriptConnection } = {}

	local function report(model: Model?)
		local level = levelOf(model)
		if level ~= last then
			last = level
			fn(level)
		end
	end
	local function unwatch()
		for _, c in characterConnections do
			c:Disconnect()
		end
		table.clear(characterConnections)
	end
	local function watch(model: Model)
		unwatch()
		table.insert(
			characterConnections,
			model:GetAttributeChangedSignal(LEVEL):Connect(function()
				report(model)
			end)
		)
		report(model)
	end

	local connections: { RBXScriptConnection } = {
		player.CharacterAdded:Connect(watch),
		player.CharacterRemoving:Connect(function()
			unwatch()
			report(nil)
		end),
	}
	local model = player.Character
	if model ~= nil then
		watch(model)
	end
	return function()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		unwatch()
	end
end

return table.freeze(TipsyClient)
