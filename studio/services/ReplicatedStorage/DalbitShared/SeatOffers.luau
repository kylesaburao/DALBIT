--!strict
-- The server owns eligibility. Keep it separate from local Enabled so a
-- claim made during walk-only mode survives a switch back to touch input.
-- SeatClient supplies only the two seat acquisition tags. Food menus,
-- booth jobs, vehicle boarding and posture choices keep their own controls.
local Scope = require("./Scope")
local READY = "SeatAvailable"
local INPUTS = table.freeze({ "TouchEnabled", "KeyboardEnabled", "MouseEnabled" })

local function publish(prompt: ProximityPrompt, available: boolean)
	if prompt:GetAttribute(READY) ~= available then
		prompt:SetAttribute(READY, available)
		prompt.Enabled = available
	end
end

-- A touch laptop with keyboard and trackpad stays walk-only. Changing the
-- most recent input (including a connected gamepad) cannot flip the mode.
local function mobile(input: UserInputService, vr: VRService): boolean
	return input.TouchEnabled and not (input.KeyboardEnabled and input.MouseEnabled) and not vr.VREnabled
end

local function bind(
	owner: Scope.Scope,
	tags: { string },
	collection: CollectionService,
	input: UserInputService,
	vr: VRService
)
	local blocked: { [ProximityPrompt]: RBXScriptConnection? } = {}
	local touch = mobile(input, vr)

	local function block(p: Instance)
		if touch or not p:IsA("ProximityPrompt") or blocked[p] ~= nil then
			return
		end
		-- Enabled unregisters the engine's keyboard and gamepad actions.
		-- Stop clicks on a house pill even during its final rendered frame.
		p.ClickablePrompt = false
		local function disable()
			if p.Enabled then
				p.Enabled = false
			end
		end
		blocked[p] = p:GetPropertyChangedSignal("Enabled"):Connect(disable)
		disable()
	end

	local function release(p: Instance)
		if not p:IsA("ProximityPrompt") then
			return
		end
		local connection = blocked[p]
		if connection ~= nil then
			connection:Disconnect()
			blocked[p] = nil
			p.ClickablePrompt = true
			p.Enabled = p:GetAttribute(READY) == true
		end
	end

	local function restore()
		for p in blocked do
			release(p)
		end
	end
	local function refresh()
		local nextTouch = mobile(input, vr)
		if nextTouch == touch then
			return
		end
		touch = nextTouch
		if touch then
			restore()
		else
			for _, tag in tags do
				for _, p in collection:GetTagged(tag) do
					block(p)
				end
			end
		end
	end

	owner:add(restore)
	for _, tag in tags do
		owner:add(collection:GetInstanceAddedSignal(tag):Connect(block))
		owner:add(collection:GetInstanceRemovedSignal(tag):Connect(release))
		for _, p in collection:GetTagged(tag) do
			block(p)
		end
	end
	for _, property in INPUTS do
		owner:add(input:GetPropertyChangedSignal(property):Connect(refresh))
	end
	owner:add(vr:GetPropertyChangedSignal("VREnabled"):Connect(refresh))
end

return table.freeze({ bind = bind, publish = publish })
