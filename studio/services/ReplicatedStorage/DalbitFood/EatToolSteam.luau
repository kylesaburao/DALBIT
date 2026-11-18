--!strict
-- Steam on a hot Tool's copy (brief 74 item 1), on every client: a food Tool in a character's hand whose
-- Kit.Food.Tools.ToolAttr.HotUntil (server time) is ahead steams from the top of its visible copy (the model named
-- Kit.Food.Eat.HeldName) until then. A blow sets HotUntil to the blow's moment, so it ends the steam at once. The heat
-- test is EatFxRules.toolHotUntil (BiteRules.hotAt); EatSteam keeps the emitters.
--
--   EatToolSteam.watch(kit, steams, session)   watches every player's character now and as they come and go;
--       session (a Scope) ends every connection
-- Values: Kit.Food.Tools.ToolAttr.HotUntil, Kit.Food.Eat.HeldName.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatToolSteam. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/EatToolSteam.luau.
local Players = game:GetService("Players")

local EatFxRules = require("./EatFxRules")
local EatSteam = require("./EatSteam")
local Scope = require("./Scope")

type KitT = typeof(require("../DalbitShared/Kit")) -- a type only, never run

local EatToolSteam = {}

local TOOL, MODEL, BASE_PART = "Tool", "Model", "BasePart"

-- the part the copy's steam hangs on: its PrimaryPart, else its first part
local function partOf(copy: Model): BasePart?
	if copy.PrimaryPart ~= nil then
		return copy.PrimaryPart
	end
	return copy:FindFirstChildWhichIsA(BASE_PART, true) :: BasePart?
end

local function watchTool(kit: KitT, steams: EatSteam.Steams, tool: Tool, scope: Scope.Scope)
	local hotName, copyName = kit.Food.Tools.ToolAttr.HotUntil, kit.Food.Eat.HeldName
	local function refresh()
		local hotUntil = EatFxRules.toolHotUntil(tool:GetAttribute(hotName), workspace:GetServerTimeNow())
		local copy = tool:FindFirstChild(copyName)
		local model = if copy ~= nil and copy:IsA(MODEL) then copy :: Model else nil
		local part = if model ~= nil then partOf(model) else nil
		if hotUntil == nil or model == nil or part == nil then
			steams:show(tool, nil)
			return
		end
		local box, size = model:GetBoundingBox()
		local anchor: EatSteam.Anchor = {
			parent = part :: Instance,
			at = box.Position + Vector3.new(0, size.Y / 2, 0),
			untilAt = hotUntil,
		}
		steams:show(tool, anchor)
	end
	scope:add(tool:GetAttributeChangedSignal(hotName):Connect(refresh))
	-- the copy and its parts may arrive in any order on another client: each arrival asks again
	scope:add(tool.DescendantAdded:Connect(refresh))
	scope:add(tool.ChildRemoved:Connect(refresh))
	scope:add(function()
		steams:show(tool, nil)
	end)
	refresh()
end

local function watchCharacter(kit: KitT, steams: EatSteam.Steams, character: Model, scope: Scope.Scope)
	local owned: { [Instance]: () -> () } = {} -- one per Tool in hand, dropped when it leaves
	scope:add(function()
		for _, clean in owned do
			clean()
		end
		table.clear(owned)
	end)
	local function release(tool: Instance)
		local clean = owned[tool]
		if clean ~= nil then
			owned[tool] = nil
			clean()
		end
	end
	local function adopt(child: Instance)
		if not child:IsA(TOOL) or owned[child] ~= nil then
			return
		end
		local mine = Scope.new()
		owned[child] = function()
			mine:clean()
		end
		watchTool(kit, steams, child :: Tool, mine)
		mine:add(child.AncestryChanged:Connect(function()
			if child.Parent ~= character then
				release(child)
			end
		end))
	end
	scope:add(character.ChildAdded:Connect(adopt))
	for _, child in character:GetChildren() do
		adopt(child)
	end
end

function EatToolSteam.watch(kit: KitT, steams: EatSteam.Steams, session: Scope.Scope)
	local function track(player: Player)
		local current = Scope.new()
		session:add(function()
			current:clean()
		end)
		local function onCharacter(character: Model)
			current:clean()
			watchCharacter(kit, steams, character, current)
		end
		session:add(player.CharacterAdded:Connect(onCharacter))
		session:add(player.CharacterRemoving:Connect(function()
			current:clean()
		end))
		if player.Character ~= nil then
			onCharacter(player.Character)
		end
	end
	session:add(Players.PlayerAdded:Connect(track))
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return table.freeze(EatToolSteam)
