--!strict
-- The hall DJ panel's hold on the player's movement (brief 61 item 212; the user: fix the DJ in place so they can't
-- walk). While the panel is open (MixPanelMoveHoldRules.held: open, and the character alive) the character neither
-- walks nor jumps, whatever the input device, and without reading PlayerScripts' PlayerModule (a place or a live game
-- may ship its own or none). Two parts, both bound only while held:
--   - ContextActionService sinks the movement keys (WASD, the arrows), the left stick and the jump keys one over High,
--     so Roblox's keyboard and gamepad controls get nothing; the panel's own binds sit above (MixPanelInput) and
--     keep working, and the camera (the mouse, the right stick) is untouched.
--   - a render step after Roblox's controls (Input priority, one later) sets Humanoid:Move to zero and Jump false
--     each frame, which also stops the touch thumbstick and jump button, which don't go through actions.
-- Sprint's Shift and disc only set the WalkSpeed, which moves nothing with no move direction. This owner unbinds only
-- what it bound, so another system's hold (the sky car's seat lock and its own actions) is never undone. The hold
-- ends with the panel closing, the decks being left, a death (Humanoid.Died, CharacterRemoving) and the owner's
-- destroy; a respawn re-reads the state, so a panel still open on the new character holds again.
--   MixPanelMoveHold.new(player) -> Hold
--   hold.set(open)     MixPanel's open state, called on each relayout; idempotent
--   hold.destroy()     releases and disconnects (the panel's scope cleanup)
-- Test (the rule): studio/player/tests/mix_panel_move_hold.luau. ModuleScript at
-- ReplicatedStorage.DalbitPlayer.MixPanelMoveHold. Mirror of studio/player/client/MixPanelMoveHold.luau in the
-- project folder.
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local PlayerNames = require("./PlayerNames")
local Rules = require("./MixPanelMoveHoldRules")
local Scope = require("../DalbitShared/Scope")

local NAME = table.freeze({ Sink = "MixPanelMoveHoldSink", Step = "MixPanelMoveHoldStep" })
local PRIORITY = Enum.ContextActionPriority.High.Value + 1
local STEP_PRIORITY = Enum.RenderPriority.Input.Value + 1
local KEYS: { Enum.KeyCode } = table.freeze({
	Enum.KeyCode.W,
	Enum.KeyCode.A,
	Enum.KeyCode.S,
	Enum.KeyCode.D,
	Enum.KeyCode.Up,
	Enum.KeyCode.Down,
	Enum.KeyCode.Left,
	Enum.KeyCode.Right,
	Enum.KeyCode.Thumbstick1,
	Enum.KeyCode.Space,
	Enum.KeyCode.ButtonA,
})

export type Hold = { set: (open: boolean) -> (), destroy: () -> () }

local MixPanelMoveHold = {}

function MixPanelMoveHold.new(player: Player): Hold
	local scope = Scope.new()
	local open = false
	local alive = false
	local holding = false -- this owner has its binds up
	local humanoid: Humanoid? = nil

	local function hold()
		ContextActionService:BindActionAtPriority(NAME.Sink, function()
			return Enum.ContextActionResult.Sink
		end, false, PRIORITY, table.unpack(KEYS))
		RunService:BindToRenderStep(NAME.Step, STEP_PRIORITY, function()
			local h = humanoid
			if h ~= nil then
				h:Move(Vector3.zero, false)
				h.Jump = false
			end
		end)
	end

	local function release()
		ContextActionService:UnbindAction(NAME.Sink)
		RunService:UnbindFromRenderStep(NAME.Step)
	end

	local function apply()
		local action = Rules.action(Rules.held(open, alive), holding)
		if action == Rules.Action.Hold then
			holding = true
			hold()
		elseif action == Rules.Action.Release then
			holding = false
			release()
		end
	end

	local function bind(character: Model?)
		alive = false
		humanoid = nil
		local found = if character ~= nil then character:FindFirstChildOfClass(PlayerNames.Roblox.Humanoid) else nil
		if found ~= nil and found:IsA("Humanoid") then
			local h: Humanoid = found
			humanoid = h
			alive = h.Health > 0
			scope:add(h.Died:Connect(function()
				alive = false
				apply()
			end))
		end
		apply()
	end

	scope:add(player.CharacterAdded:Connect(bind))
	scope:add(player.CharacterRemoving:Connect(function()
		alive = false
		humanoid = nil
		apply()
	end))
	bind(player.Character)

	-- the hold ends with this scope
	scope:add(function()
		open = false
		apply()
	end)

	local result = {} :: Hold
	function result.set(now: boolean)
		open = now
		apply()
	end
	function result.destroy()
		scope:clean()
	end
	return result
end

return table.freeze(MixPanelMoveHold)
