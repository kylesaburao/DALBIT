--!strict
-- HudHost watches Roblox chat and jump geometry for its client lifetime.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local HudViewport = require("./HudViewport")
local HudRegions = require("./HudRegions")
local Scope = require("../DalbitShared/Scope")
local Names = require("./PlayerNames").Roblox
local HudReservations = {}
local PROP = table.freeze({ Position = "AbsolutePosition", Size = "AbsoluteSize", Enabled = "Enabled" })
local SETTLE_SECONDS = 2 -- Roblox finishes laying out chat after the player GUI mounts
type Claims = { [string]: HudRegions.Claim }
type Adapter = { measure: (HudViewport.Snapshot, Claims, number) -> (), watch: (Scope.Scope, () -> ()) -> () }

function HudReservations.new(): Adapter
	local adapter = {} :: Adapter
	function adapter.measure(screen, claims, priority)
		local box = screen.chat
		if box ~= nil then
			claims.CoreChat = {
				region = HudRegions.Region.LeftStack,
				visible = true,
				reservation = true,
				size = box,
				at = box,
				priority = priority,
			}
		end
	end
	function adapter.watch(life, refresh)
		local player = Players.LocalPlayer
		local views = Scope.new()
		local queued, live = false, true
		life:add(function()
			live = false
			views:clean()
		end)
		local attach: () -> ()
		local function schedule()
			if not live or queued then
				return
			end
			queued = true
			task.defer(function()
				queued = false
				if live then
					attach()
				end
			end)
		end
		function attach()
			views:clean()

			local gui = player:FindFirstChildOfClass(Names.PlayerGui)
			if gui == nil then
				refresh()
				return
			end
			local function observe(node: Instance, properties: { string })
				for _, property in properties do
					views:add(node:GetPropertyChangedSignal(property):Connect(refresh))
				end
			end
			local function changed(node: Instance)
				if node.Name == Names.JumpButton or node.Name == Names.TouchGui then
					schedule()
				end
			end
			views:add(gui.DescendantAdded:Connect(changed))
			views:add(gui.DescendantRemoving:Connect(changed))
			local jump = HudViewport.jumpButton()
			if jump ~= nil then
				observe(jump, { PROP.Position, PROP.Size })
			end
			for _, class in HudViewport.ChatClasses do
				local config = TextChatService:FindFirstChildOfClass(class)
				if config ~= nil then
					observe(config, { PROP.Position, PROP.Size, PROP.Enabled })
				end
			end
			refresh()
		end
		local function playerChanged(child: Instance)
			if child:IsA(Names.PlayerGui) then
				schedule()
			end
		end
		life:add(player.ChildAdded:Connect(playerChanged))
		life:add(player.ChildRemoved:Connect(playerChanged))
		life:add(TextChatService.ChildAdded:Connect(schedule))
		life:add(TextChatService.ChildRemoved:Connect(schedule))
		attach()
		task.delay(SETTLE_SECONDS, function()
			if live then
				refresh()
			end
		end)
	end
	return adapter
end
return table.freeze(HudReservations)
