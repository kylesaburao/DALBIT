--!strict
-- The saved, stationary cloth is the rest pose. Each streamed pleat
-- samples the same server clock and its own dimensions, even on reversal.
-- Only moving layers have a render connection. Rigid fittings run on rails.
local RunService = game:GetService("RunService")
local Scope = require("./Scope")
local Rules = require("./Residence93Rules")
local N = require("./Residence93Names")
local OLED = require("./Residence93OLED")
local A = N.Attr

type Sheet = { frame: CFrame, size: Vector3, distance: number? }

local function fabric(scope: Scope.Scope, layer: Instance): ((number) -> ())?
	local parts: { [BasePart]: Sheet } = {}
	local travel = layer:GetAttribute(A.Travel)
	if typeof(travel) ~= "Vector3" then
		warn("Residence93Fabric: missing stroke", layer:GetFullName())
		return nil
	end
	local vector: Vector3 = travel
	local fixed = layer:GetAttribute(A.Fixed)
	local function sample(part: BasePart, sheet: Sheet, fraction: number)
		local size = sheet.size
		if sheet.distance ~= nil then
			local shift, width = Rules.fabric(sheet.distance, size.X, fraction)
			part.Size = Vector3.new(width, size.Y, size.Z)
			part.CFrame = sheet.frame - vector.Unit * shift
		else
			local up, height = Rules.roller(size.Y, vector.Y, fraction)
			part.Size = Vector3.new(size.X, height, size.Z)
			part.CFrame = sheet.frame + Vector3.yAxis * up
		end
	end
	local fraction = 0
	local function draw(value: number)
		fraction = value
		for part, sheet in parts do
			sample(part, sheet, fraction)
		end
	end
	local function add(inst: Instance)
		if inst:IsA("BasePart") and parts[inst] == nil then
			local sheet = {
				frame = inst.CFrame,
				size = inst.Size,
				distance = if type(fixed) == "number" then fixed - inst.Position:Dot(vector.Unit) else nil,
			}
			parts[inst] = sheet
			sample(inst, sheet, fraction)
		end
	end
	local function remove(inst: Instance)
		if inst:IsA("BasePart") then
			local sheet = parts[inst]
			if sheet ~= nil then
				parts[inst] = nil
				inst.Size, inst.CFrame = sheet.size, sheet.frame
			end
		end
	end
	scope:add(function()
		for part in parts do
			remove(part)
		end
	end)
	if layer:IsA("BasePart") then
		add(layer)
	else
		scope:add(layer.ChildAdded:Connect(add))
		scope:add(layer.ChildRemoved:Connect(remove))
		for _, child in layer:GetChildren() do
			add(child)
		end
	end
	return draw
end

local function bind(scope: Scope.Scope, layer: Instance)
	local draw: ((number) -> ())?
	local duration: number? = nil
	if layer:IsA("BasePart") and layer:GetAttribute(A.Kind) == N.Device.TV then
		draw = OLED.bind(scope, layer)
		duration = Rules.TV_SECONDS
	else
		draw = fabric(scope, layer)
	end
	if draw == nil then
		return
	end
	local sample = draw
	local motion = Scope.new()
	local stamp = 0
	local function render(): boolean
		local phase, moving = Rules.cloth(stamp, workspace:GetServerTimeNow(), duration)
		sample(phase * phase * (3 - 2 * phase))
		return moving
	end
	local function change()
		motion:clean()
		local value = layer:GetAttribute(A.Stroke)
		stamp = if type(value) == "number" then value else 0
		if render() then
			motion:add(RunService.RenderStepped:Connect(function()
				if not render() then
					motion:clean()
				end
			end))
		end
	end
	scope:add(function()
		motion:clean()
	end)
	scope:add(layer:GetAttributeChangedSignal(A.Stroke):Connect(change))
	change()
end

return table.freeze({ bind = bind })
