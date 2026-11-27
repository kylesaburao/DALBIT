--!strict
-- MixAbsenceWatch: tells MixLineAbsence when a player's character dies or is removed (brief 86 item 7.5), so a respawn keeps the
-- DJ line's out-of-area grace. Roblox glue; the rule is MixLineAbsence's.
--   MixAbsenceWatch.bind(absence, scope)   every player's character, those in the server now and those who join: its Humanoid.Died
--       and the player's CharacterRemoving call absence.died(userId, character). Held in `scope`; a player's own connections are
--       cleaned and their record dropped (absence.forget) when they leave
-- ModuleScript at ServerScriptService.DalbitMix.MixAbsenceWatch. Runtime only; the rule's tests are tests/mix_line_absence.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local MixLineAbsence = require("../../ReplicatedStorage/DalbitMix/MixLineAbsence")

local HUMANOID_WAIT = 5 -- seconds a new character is given to show its Humanoid; without one only its removal is noted

local CLASS = table.freeze({ Humanoid = "Humanoid" })

local MixAbsenceWatch = {}

local function watch(player: Player, absence: MixLineAbsence.Absence): () -> ()
	local id = player.UserId
	local mine = Scope.new()
	local character: Scope.Scope? = nil -- the current character's connections
	local function release()
		if character ~= nil then
			character:clean()
			character = nil
		end
	end
	local function onCharacter(model: Model)
		release()
		local held = Scope.new()
		character = held
		local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid)
			or model:WaitForChild(CLASS.Humanoid, HUMANOID_WAIT)
		if humanoid ~= nil and humanoid:IsA(CLASS.Humanoid) and character == held then
			held:add((humanoid :: Humanoid).Died:Connect(function()
				absence.died(id, model)
			end))
		end
	end
	mine:add(player.CharacterAdded:Connect(onCharacter))
	mine:add(player.CharacterRemoving:Connect(function(model: Model)
		absence.died(id, model)
		release()
	end))
	mine:add(release)
	if player.Character ~= nil then
		task.spawn(onCharacter, player.Character)
	end
	return function()
		mine:clean()
	end
end

function MixAbsenceWatch.bind(absence: MixLineAbsence.Absence, scope: Scope.Scope)
	local watching: { [Player]: () -> () } = {}
	local function add(player: Player)
		if watching[player] == nil then
			watching[player] = watch(player, absence)
		end
	end
	scope:add(Players.PlayerAdded:Connect(add))
	scope:add(Players.PlayerRemoving:Connect(function(player: Player)
		local stop = watching[player]
		if stop ~= nil then
			stop()
			watching[player] = nil
		end
		absence.forget(player.UserId)
	end))
	scope:add(function()
		for _, stop in watching do
			stop()
		end
		table.clear(watching)
	end)
	for _, player in Players:GetPlayers() do
		add(player)
	end
end

return table.freeze(MixAbsenceWatch)
