--!strict
-- The local player's tipsy state for the client's HUD (the tipsy indicator, brief 37 answers 116 to 129; contract C5,
-- docs/detail-notes/6b/6b3-c5-tipsy.md): thin glue over the pure machine (Tipsy) that reads the three attributes the
-- server tracker (ServerScriptService.DalbitPlayer.TipsyTracker, their one writer) keeps on the local character:
-- Kit.Food.Tipsy.LevelAttribute (absent is 0, sober), ShotsAttribute (absent is none) and DropAtAttribute (the next
-- drop's server time; absent with no drop to come). It holds no state of its own: each call reads the character, and
-- each subscription owns its connections until its disconnect function runs.
--
-- API:
--   level() -> number                     the local character's level, 0 sober to #Kit.Food.Tipsy.Steps (0 with no
--                                         character)
--   decayProgress() -> number             the share of the current level's DecayPeriod still left before its drop
--                                         (Tipsy.decayProgress on workspace:GetServerTimeNow()): 1 just after a drink
--                                         or a drop, 0 at the drop, 0 when sober
--   amount() -> number                    the tipsy meter, 0 with no shots to 1 at SPINNING (Tipsy.amount on
--                                         workspace:GetServerTimeNow()): rises at once on a counted drink and drains
--                                         smoothly toward each drop. Time-based: sample it each frame while the ring
--                                         shows (like decayProgress it reads attributes and allocates nothing)
--   changed(fn) -> Disconnect             calls fn(level) each time the local character's level differs from the one
--                                         last reported (a drink, a drop, a new character starting sober); not called
--                                         on subscribing (read level() then). The returned function disconnects it
--   activeChanged(fn) -> Disconnect       calls fn(true) when the local character's shots go from none to some (the
--                                         first counted drink: the ring appears) and fn(false) when they clear to none
--                                         (fully sober, or the character goes: the ring fades); not called on
--                                         subscribing (read amount() > 0 then). The returned function disconnects it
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
local SHOTS: string = RULES.ShotsAttribute

local TipsyClient = {}

-- ends a subscription: disconnects everything it made
export type Disconnect = () -> ()

local function levelOf(model: Model?): number
	local value = if model ~= nil then model:GetAttribute(LEVEL) else nil
	if type(value) ~= "number" then
		return 0
	end
	return math.clamp(value, 0, Tipsy.maxLevel(RULES))
end

local function shotsOf(model: Model?): number
	local value = if model ~= nil then model:GetAttribute(SHOTS) else nil
	return if type(value) == "number" then value else 0
end

local function dropAtOf(model: Model): number?
	local value = model:GetAttribute(DROP_AT)
	return if type(value) == "number" then value else nil
end

local function isActive(model: Model?): boolean
	return shotsOf(model) > 0
end

function TipsyClient.level(): number
	return levelOf(Players.LocalPlayer.Character)
end

function TipsyClient.decayProgress(): number
	local model = Players.LocalPlayer.Character
	if model == nil then
		return 0
	end
	return Tipsy.decayProgress(RULES, levelOf(model), dropAtOf(model), workspace:GetServerTimeNow())
end

function TipsyClient.amount(): number
	local model = Players.LocalPlayer.Character
	if model == nil then
		return 0
	end
	return Tipsy.amount(RULES, shotsOf(model), levelOf(model), dropAtOf(model), workspace:GetServerTimeNow())
end

-- calls fn(read(character)) each time `attribute` on the local character, or the character itself, changes what
-- `read` gives from the value last reported; not on subscribing. Returns the disconnect
local function watch<T>(attribute: string, read: (model: Model?) -> T, fn: (value: T) -> ()): Disconnect
	local player = Players.LocalPlayer
	local last = read(player.Character)
	local characterConnections: { RBXScriptConnection } = {}

	local function report(model: Model?)
		local value = read(model)
		if value ~= last then
			last = value
			fn(value)
		end
	end
	local function unwatch()
		for _, c in characterConnections do
			c:Disconnect()
		end
		table.clear(characterConnections)
	end
	local function watchModel(model: Model)
		unwatch()
		table.insert(
			characterConnections,
			model:GetAttributeChangedSignal(attribute):Connect(function()
				report(model)
			end)
		)
		report(model)
	end

	local connections: { RBXScriptConnection } = {
		player.CharacterAdded:Connect(watchModel),
		player.CharacterRemoving:Connect(function()
			unwatch()
			report(nil)
		end),
	}
	local model = player.Character
	if model ~= nil then
		watchModel(model)
	end
	return function()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		unwatch()
	end
end

function TipsyClient.changed(fn: (level: number) -> ()): Disconnect
	return watch(LEVEL, levelOf, fn)
end

function TipsyClient.activeChanged(fn: (active: boolean) -> ()): Disconnect
	return watch(SHOTS, isActive, fn)
end

return table.freeze(TipsyClient)
