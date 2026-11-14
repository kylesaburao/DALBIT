--!strict
-- The hall DJ panel's hold on the player's movement (brief 61 item 212; the user: fix the DJ in place so they can't
-- walk). While the panel is open (MixPanelMoveHoldRules.held: open, and the character alive) the Roblox PlayerModule's
-- controls are disabled: WASD and the arrows, a gamepad's left stick and buttons (jump too) and the touch thumbstick
-- and jump button do nothing, while the camera (its own module: mouse and touch drag, the right stick) stays free and the
-- panel's own binds and gamepad focus navigation are untouched. Sprint's Shift and disc only set the WalkSpeed, which
-- moves nothing while the controls give no move direction. Nothing else in the house touches the controls (photo mode
-- anchors the root, the sky car locks its seat), and this owner enables them only if it disabled them
-- (MixPanelMoveHoldRules.action), so a hold of another system is never undone. The hold ends with the panel closing,
-- the decks being left, a death (Humanoid.Died, CharacterRemoving) and the owner's destroy; a respawn re-reads
-- the state, so a panel still open on the new character holds again.
--   MixPanelMoveHold.new(player) -> Hold
--   hold.set(open)     MixPanel's open state, called on each relayout; idempotent
--   hold.destroy()     releases and disconnects (the panel's scope cleanup)
-- The controls are found lazily (PlayerScripts' PlayerModule loads after the client scripts start): a hold wanted
-- before then applies when they are found, and one not found within WaitSeconds is warned once and left off.
-- Test (the rule): studio/player/tests/mix_panel_move_hold.luau. ModuleScript at
-- ReplicatedStorage.DalbitPlayer.MixPanelMoveHold. Mirror of studio/player/client/MixPanelMoveHold.luau in the
-- project folder.
local PlayerNames = require("./PlayerNames")
local Rules = require("./MixPanelMoveHoldRules")
local Scope = require("../DalbitShared/Scope")

local MODULE = "MixPanelMoveHold"
local NAME = table.freeze({ Scripts = "PlayerScripts", Module = "PlayerModule" })
local WAIT_SECONDS = 30

type Controls = { Enable: (Controls) -> (), Disable: (Controls) -> () }
type PlayerModule = { GetControls: (PlayerModule) -> Controls? }

export type Hold = { set: (open: boolean) -> (), destroy: () -> () }

local MixPanelMoveHold = {}

function MixPanelMoveHold.new(player: Player): Hold
	local scope = Scope.new()
	local open = false
	local alive = false
	local off = false -- this owner has the controls disabled
	local controls: Controls? = nil
	local destroyed = false

	local function apply()
		local c = controls
		if c == nil then
			return
		end
		local action = Rules.action(Rules.held(open, alive), off)
		if action == Rules.Action.Disable then
			off = true
			c:Disable()
		elseif action == Rules.Action.Enable then
			off = false
			c:Enable()
		end
	end

	local function bind(character: Model?)
		alive = false
		local found = if character ~= nil then character:FindFirstChildOfClass(PlayerNames.Roblox.Humanoid) else nil
		if found ~= nil and found:IsA("Humanoid") then
			local humanoid: Humanoid = found
			alive = humanoid.Health > 0
			scope:add(humanoid.Died:Connect(function()
				alive = false
				apply()
			end))
		end
		apply()
	end

	scope:add(player.CharacterAdded:Connect(bind))
	scope:add(player.CharacterRemoving:Connect(function()
		alive = false
		apply()
	end))
	bind(player.Character)

	task.spawn(function()
		local scripts = player:WaitForChild(NAME.Scripts, WAIT_SECONDS)
		local module = if scripts ~= nil then scripts:WaitForChild(NAME.Module, WAIT_SECONDS) else nil
		if destroyed then
			return
		end
		local ok, found = pcall(function()
			local playerModule = require(module :: ModuleScript) :: PlayerModule
			return playerModule:GetControls()
		end)
		if not ok or found == nil then
			warn(`{MODULE}: the PlayerModule's controls were not found; movement is not held`)
			return
		end
		controls = found :: Controls
		apply()
	end)

	-- the hold ends with this scope: the controls come back if this owner switched them off
	scope:add(function()
		destroyed = true
		open = false
		apply()
	end)

	local hold = {} :: Hold
	function hold.set(now: boolean)
		open = now
		apply()
	end
	function hold.destroy()
		scope:clean()
	end
	return hold
end

return table.freeze(MixPanelMoveHold)
