--!strict
-- One streamed assembly, with one moving degree of freedom. The unbroken
-- face and channel sections extend from the feed. Each hinge follows the
-- same strip from the sliding spindle, around the roll and into the guides.
local Scope = require("./Scope")
local Reel = require("./Residence93Reel")
local NAME = Reel.name
local SECTION = CFrame.Angles(0, 0, Reel.extrusion)

local function bind(scope: Scope.Scope, panel: BasePart): (number) -> ()
	local unit = assert(panel.Parent, "Residence93OLED: detached sheet")
	local function piece(name: string): BasePart
		local item = unit:FindFirstChild(name)
		assert(item ~= nil and item:IsA("BasePart"), "Residence93OLED: missing " .. name)
		return item
	end
	local right, left = piece(NAME.right), piece(NAME.left)
	local pieces = { panel, right, left, piece(NAME.bar), piece(NAME.axle) }
	local base = #pieces
	for index = 1, Reel.count do
		table.insert(pieces, piece(NAME.link .. index))
	end
	local frames: { CFrame } = table.create(#pieces)
	local scale = panel.Size.X / Reel.width
	local feed = panel.CFrame * CFrame.new(0, panel.Size.Y / 2, 0)
	local edge = CFrame.new((panel.Size.X + right.Size.X) / 2, 0, 0)
	local opposite = edge:Inverse()
	local function draw(fraction: number)
		local drop = Reel.leader + fraction * (Reel.travel - Reel.leader)
		local height = drop * scale
		local sheet = feed * CFrame.new(0, -height / 2, 0)
		local radius = Reel.radius(drop)
		panel.Size = Vector3.new(panel.Size.X, height, panel.Size.Z)
		right.Size = Vector3.new(right.Size.X, height, right.Size.Z)
		left.Size = right.Size
		frames[1], frames[2], frames[3] = sheet, sheet * edge, sheet * opposite
		frames[4] = feed * CFrame.new(0, -height - Reel.rail * scale / 2, 0)
		frames[5] = feed * CFrame.new(0, Reel.axis * scale, Reel.spindle(radius) * scale)
		for index = 1, Reel.count do
			local y, z, turn = Reel.link(index, drop, radius)
			frames[base + index] = feed * CFrame.new(0, y * scale, z * scale) * CFrame.Angles(turn, 0, 0) * SECTION
		end
		workspace:BulkMoveTo(pieces, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	scope:add(function()
		if panel:IsDescendantOf(workspace) then
			draw(0)
		end
	end)
	return draw
end

return table.freeze({ bind = bind })
