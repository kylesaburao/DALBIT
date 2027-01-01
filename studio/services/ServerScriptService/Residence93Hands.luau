--!strict
-- The personal glass, sweet, sleeve and microphone belong to one live character.
-- The house's Eat API owns the mixed drink from the moment it is served,
-- including inventory limits, the sip animation, fill and empty vessel.
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = require("./Residence93Shared")
local Props = require("./Residence93Props")
local N, Kit = Shared.Names, Shared.Kit
local D, A = N.Device, N.Attr
local E, T = Kit.Food.Eat, Kit.Food.Tools
local FOOD = table.freeze({ Eat = "Eat", ToolPose = "ToolPose", HeldSize = "HeldSize", ToolGrip = "ToolGrip" })
local ITEM = "FullMoon"
local LABEL = "Residence93Hands"
local GRIP = N.Ref.Grip
local food = ServerScriptService:WaitForChild(E.ServerFolder)
type EatApi = typeof(require(ServerScriptService.DalbitFood.Eat))
type PoseApi = typeof(require(ServerScriptService.DalbitFood.ToolPose))
type SizeApi = typeof(require(ServerScriptService.DalbitFood.HeldSize))
type GripApi = typeof(require(ServerScriptService.DalbitFood.ToolGrip))
local Eat = require(food:WaitForChild(FOOD.Eat)) :: EatApi
local ToolPose = require(food:WaitForChild(FOOD.ToolPose)) :: PoseApi
local Size = require(food:WaitForChild(FOOD.HeldSize)) :: SizeApi
local Grip = require(food:WaitForChild(FOOD.ToolGrip)) :: GripApi

type Holding = { kind: Shared.Device, release: () -> () }
type Publish = (active: boolean) -> ()
type Use = (player: Player, kind: Shared.Device, target: BasePart, set: Publish) -> ()

local function serve(body: Model, say: (string, string) -> ())
	local attr = Kit.Food.Detail.Attr
	local recipe = Kit.Food.Table.DrinkLay[ITEM].Glass
	local ok, given, reason = pcall(Eat.give, body, recipe, {
		[attr.FoodKind] = Kit.Bars.HeldKind,
		[attr.FoodItem] = ITEM,
		[attr.Fill] = 1,
	})
	if not ok or given ~= true then
		say(ITEM, `{LABEL}: drink refused ({if ok then reason else given})`)
	end
end

local function hold(
	scope: Shared.Lifetime,
	body: Model,
	left: boolean,
	target: BasePart,
	kind: Shared.Device
): BasePart?
	local hand = body:FindFirstChild(if left then E.GripPartLeft else E.GripPart)
		or body:FindFirstChild(if left then E.GripPartLeftR6 else E.GripPartR6)
	if hand == nil or not hand:IsA("BasePart") then
		return nil
	end
	local at = hand:FindFirstChild(if left then E.GripAttachmentLeft else E.GripAttachment)
	local fist = if at ~= nil and at:IsA("Attachment") then { at.Position.X, at.Position.Y, at.Position.Z } else nil
	local by = Grip.offset(fist, { 0, 0, -E.GripOut })
	return Props.attach(scope, body, hand, target, kind, left, CFrame.new(by[1], by[2], by[3]), Size.weld)
end

-- The house prompt renderer shows this only to the holder, even in a crowd.
local function releaseButton(scope: Shared.Lifetime, part: BasePart, owner: Player, kind: Shared.Device)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = if kind == D.Wagashi then "TASTE" elseif Shared.Rules.loan(kind) then "RETURN" else "PUT AWAY"
	p.MaxActivationDistance = Kit.Seats.Distance
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.H
	p.GamepadKeyCode = Enum.KeyCode.ButtonR1
	p.UIOffset = Vector2.new(0, Kit.Display.ScreenPrompt + Kit.Display.ScreenPromptGap)
	p:SetAttribute(A.Occupant, owner.UserId)
	p:AddTag(N.Tag.Choice)
	scope:add(p.Triggered:Connect(function(player)
		if player == owner and player.Character == part.Parent then
			scope:clean()
		end
	end))
	p.Parent = part
end

local function new(owner: Shared.Lifetime): Use
	local hands: { [Player]: Holding } = {}
	local say = Shared.Say.new(warn)
	local pose = ToolPose.new({
		ids = Kit.Npc.Anim :: { [string]: number },
		hold = T.Anims.Hold,
		holdLeft = T.Anims.HoldLeft,
		priority = T.HoldPriority,
	}, LABEL)
	owner:add(function()
		for _, item in hands do
			item.release()
		end
	end)
	return function(player, kind, target, set)
		local body = player.Character
		if body == nil then
			return
		end
		local prior = hands[player]
		local take = Shared.Rules.take(if prior ~= nil then prior.kind else nil, kind)
		if prior ~= nil then
			prior.release()
		end
		if kind == D.Mix then
			serve(body, say)
			return
		elseif take == nil or (Shared.Rules.loan(kind) and target:GetAttribute(A.Active) == true) then
			return
		end
		local humanoid = body:FindFirstChildOfClass(Shared.Humanoid)
		if humanoid == nil or not humanoid:IsA("Humanoid") then
			return
		end
		humanoid:UnequipTools()
		local left = player:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
		local scope = Shared.Scope.new()
		local copy = hold(scope, body, left, target, kind)
		if copy == nil then
			say(GRIP, LABEL .. ": missing grip on " .. body.Name)
			return
		end
		hands[player] = {
			kind = kind,
			release = function()
				scope:clean()
			end,
		}
		scope:add(function()
			hands[player] = nil
			pose.hold(body, false, left)
			if Shared.Rules.loan(kind) then
				set(false)
			end
		end)
		if Shared.Rules.loan(kind) then
			set(true)
		end
		scope:add(player.CharacterRemoving:Connect(function()
			scope:clean()
		end))
		scope:add(humanoid.Died:Connect(function()
			scope:clean()
		end))
		scope:add(body.ChildAdded:Connect(function(child)
			if child:IsA("Tool") then
				scope:clean()
			end
		end))
		releaseButton(scope, copy, player, kind)
		pose.hold(body, true, left)
	end
end

return table.freeze({ new = new })
