-- Sprint on the local player's character: while LeftShift or RightShift is held, the Humanoid's WalkSpeed is the
-- base times SprintScale (Kit.Player.SprintScale, published by Sprint, the server script, on ReplicatedStorage.
-- DalbitPlayer.Config). The base is the WalkSpeed the Humanoid has at spawn. It yields to other systems: a Shift
-- the chat or a TextBox took is ignored, sprint doesn't start (or ends) while seated, and the release restores the
-- base only if WalkSpeed is still the value sprint set, so a lift, seat or cutscene that set its own keeps it. Bound
-- again on each spawn; its connections last one character. NPCs are untouched: only the LocalPlayer's character.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Sprint. Mirror of studio/player/client/Sprint.client.luau in
-- the project folder.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local scale: number = script.Parent:WaitForChild("Config"):GetAttribute("SprintScale")

local KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }

local connections = {}
local function unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
end

local function bind(character: Model)
	unbind()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local base = humanoid.WalkSpeed
	local sprinting: number? = nil -- the WalkSpeed sprint set, as the Humanoid reads it back; nil when not sprinting
	local down = {}

	local function start()
		-- only from the base: a WalkSpeed another system set isn't sprint's to scale
		if sprinting or humanoid.SeatPart or humanoid.WalkSpeed ~= base then
			return
		end
		humanoid.WalkSpeed = base * scale
		sprinting = humanoid.WalkSpeed
	end
	local function stop()
		if sprinting and humanoid.WalkSpeed == sprinting then
			humanoid.WalkSpeed = base
		end
		sprinting = nil
	end
	local function clear()
		table.clear(down)
		stop()
	end

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and table.find(KEYS, input.KeyCode) then
			down[input.KeyCode] = true
			start()
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if down[input.KeyCode] then
			down[input.KeyCode] = nil
			if next(down) == nil then
				stop()
			end
		end
	end))
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(clear))
	table.insert(connections, humanoid.Seated:Connect(function(active)
		if active then
			stop()
		elseif next(down) ~= nil then
			start()
		end
	end))
	table.insert(connections, humanoid.Died:Connect(clear))
end

player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(unbind)
if player.Character then
	task.spawn(bind, player.Character)
end
