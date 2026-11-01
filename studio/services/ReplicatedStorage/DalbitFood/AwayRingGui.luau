--!strict
-- Draws the away timer's ring (brief 31, 6b3) from AwayRing's numbers; PlaceClient places it round the way-back disc in
-- the world and as the screen-edge copy. Built-in UI only: two clipping half Frames, each with a no-fill circle Frame
-- whose UIStroke carries a stepped UIGradient (how and why: AwayRing's header).
--
--   AwayRingGui.build(parent, side, width, colour) -> Ring
--       a Frame `side` px across (the ring's outer diameter, in the parent's own units), centred in `parent`; the ring
--       is `width` thick and lies inside it, so the circle it rings is side - 2 * width across. ring.apply(halves)
--       turns the two gradients (AwayRing.halves); ring.destroy() removes it.
local AwayRing = require(script.Parent:WaitForChild("AwayRing"))

local AwayRingGui = {}

export type Ring = { apply: (AwayRing.Halves) -> (), destroy: () -> () }

local CENTRE = 0.5
-- the gradient's step is this wide, as keypoint times must differ: a hard edge to the eye at any ring size
local STEP = 0.001
local HIDDEN, SHOWN = 1, 0 -- Transparency
local RIGHT_NAME, LEFT_NAME = "RightHalf", "LeftHalf"

-- one half of the ring: a clip over the right or left half of the square, holding the full circle; returns the gradient
local function half(parent: any, width: number, colour: Color3, right: boolean): any
	local clip = Instance.new("Frame")
	clip.Name = if right then RIGHT_NAME else LEFT_NAME
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ClipsDescendants = true
	clip.Size = UDim2.new(CENTRE, 0, 1, 0)
	clip.Position = UDim2.new(if right then CENTRE else 0, 0, 0, 0)
	clip.Parent = parent
	local circle = Instance.new("Frame")
	circle.Name = "Circle"
	circle.BackgroundTransparency = 1
	circle.BorderSizePixel = 0
	-- the circle spans the whole square less the ring's width on every side, which its stroke (outside it) fills; in the
	-- right half's clip its left edge is one clip width (half the side) back
	circle.Size = UDim2.new(2, -2 * width, 1, -2 * width)
	circle.Position = UDim2.new(if right then -1 else 0, width, 0, width)
	circle.Parent = clip
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(CENTRE, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = width
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = colour
	stroke.Parent = circle
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, HIDDEN),
		NumberSequenceKeypoint.new(CENTRE - STEP / 2, HIDDEN),
		NumberSequenceKeypoint.new(CENTRE + STEP / 2, SHOWN),
		NumberSequenceKeypoint.new(1, SHOWN),
	})
	gradient.Parent = stroke
	return gradient
end

function AwayRingGui.build(parent: any, side: number, width: number, colour: Color3): Ring
	local root = Instance.new("Frame")
	root.Name = "AwayRing"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	root.Position = UDim2.fromScale(CENTRE, CENTRE)
	root.Size = UDim2.fromOffset(side, side)
	root.Parent = parent
	local rightGradient = half(root, width, colour, true)
	local leftGradient = half(root, width, colour, false)
	local ring = {} :: Ring
	function ring.apply(halves: AwayRing.Halves)
		rightGradient.Rotation = halves.right
		leftGradient.Rotation = halves.left
	end
	function ring.destroy()
		root:Destroy()
	end
	ring.apply(AwayRing.halves(0))
	return ring
end

return AwayRingGui
