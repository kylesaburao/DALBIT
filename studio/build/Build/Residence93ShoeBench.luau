--!strict
-- A single removable fitting in ArrivalReading. The open side of the west
-- coat recess faces the lift axis. Keep its floor and case controls clear.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local Plan = require("./Residence93Plan")
local Floor = require("./ResidenceFloorsPlan")
local Case = require("./Residence93EastCabinets")
local R = require("./Residence93")
local Names = require("./Residence93Names")
local C = require("./Residence93CraftKit")
local Form = require("./Residence93Form")
local OnFrame = require("./OnFrame")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local ROOM, ROOT = Plan.rooms.Coats, "ShoeBench"
local PAD, SEAT, GLASS = "SeatBay", "Seat", "FullLength"
local SIDES = table.freeze({ -1, 1 })
local BOARD, WELT = K.Detail.BOARD_T * M, K.Detail.WELT_D * M
local WIDTH, DEPTH, LEDGE = 0.72, 0.72, 0.26
local WEST = ROOM.u0 + Plan.typical / 2
local U, V = WEST + LEDGE + DEPTH / 2, ROOM.v0 + WIDTH / 2 + 2 * WELT
local FACING = -90
local TURN = CFrame.Angles(math.pi / 2, 0, 0)

local function owner(root: Instance): Instance
	local fitout = C.one(root, Survey.names.group)
	return C.one(C.one(C.one(fitout, "East"), "HallCorners"), "ArrivalReading")
end

-- A hollow half-cylinder over a cushioned footbed, open at both ends.
-- Cut it about the origin and place the result in the same shoe frame.
local function strap(m: Model, cf: CFrame, radius: number, width: number, ink: N.Finish)
	local function roll(r: number, w: number): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(w, 2 * r, 2 * r) / M
		p.CFrame = CFrame.Angles(0, math.pi / 2, 0)
		return p
	end
	local lower = Instance.new("Part")
	lower.Anchored = true
	lower.Size = Vector3.new(4 * radius, 4 * radius, 2 * width) / M
	lower.CFrame = CFrame.new(0, -lower.Size.Y / 2, 0)
	local upper = Form.combine(
		m,
		"Vamp",
		{ roll(radius, width) },
		{ roll(radius - WELT, 2 * width), lower },
		ink,
		C.DECOR
	)
	upper.CFrame = cf * upper.CFrame
	upper.CanQuery = false
end

local function slipper(parent: Model, cf: CFrame)
	local shoe = N.model(parent, "Slipper")
	local r = 0.067
	C.solid(shoe, "Sole", C.offset(cf, 0, WELT / 2, 0), 2 * r, 0.318, WELT, r, P.CognacLeather)
	C.solid(shoe, "Footbed", C.offset(cf, 0, 1.5 * WELT, 0), 2 * r - WELT, 0.306, WELT, r - WELT / 2, P.OatmealLinen)
	strap(shoe, C.offset(cf, 0, 2 * WELT, 0.058), r, 0.105, P.TealVelvet)
	strap(shoe, C.offset(cf, 0, 2 * WELT, 0), r, 0.011, P.Celadon)
end

local function tray(parent: Model, base: CFrame)
	local m = N.model(parent, "KeyTray")
	local height = 0.82
	local top = C.offset(base, 0, height, (DEPTH + LEDGE) / 2)
	local leg = height - BOARD - Floor.top
	C.solid(m, "Pedestal", C.offset(top, 0, -BOARD - leg / 2, 0), WIDTH, LEDGE, leg, BOARD, P.Walnut)
	C.solid(m, "Cap", C.offset(top, 0, -BOARD / 2, 0), WIDTH, LEDGE, BOARD, BOARD, P.Stone)
	local deck = C.offset(top, BOARD, WELT / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
	C.solid(m, "Pad", deck, 0.21, 0.352, WELT, BOARD, P.CognacLeather)
	C.rim(m, "Lip", C.offset(deck, 0, WELT, 0), 0.21, 0.352, WELT, BOARD, WELT, P.Brass)
	local ring = C.offset(deck, 0, WELT, 0) * CFrame.Angles(0, math.rad(19), 0)
	C.rim(m, "Ring", ring, 0.072, 0.072, WELT, 0.036, 0.006, P.Brass)
	C.solid(m, "Fob", C.offset(ring, 0, 0, 0.079), 0.064, 0.089, WELT, 0.024, P.TealVelvet)
	C.solid(m, "Key", C.offset(ring, 0, 0, -0.075), 0.018, 0.082, WELT, 0.007, P.Brass)
	for _, z in { -0.107, -0.087 } do
		C.solid(m, "Bit", C.offset(ring, 0.014, 0, z), 0.011, WELT, WELT, 0, P.Brass)
	end
end

local function mirror(group: Model)
	local height, w, t = 2.12, WIDTH - 2 * BOARD, WELT
	local level = 0.16 + height / 2
	local at = N.cf(ROOM.u1 - BOARD, V, level, -FACING)
	local frame = C.offset(at, 0, 0, -t / 2) * TURN
	C.solid(
		group,
		"Back",
		C.offset(at, 0, 0, BOARD / 2) * TURN,
		w + 2 * BOARD,
		height + 2 * BOARD,
		BOARD,
		BOARD,
		P.Walnut
	)
	C.rim(group, "Bezel", frame, w + 2 * t, height + 2 * t, t, t, t, P.Brass)
	local glass = N.boxAt(group, GLASS, ROOM.u1 - BOARD - t / 2, V, level, w, t, height, -FACING, P.Stainless, C.DECOR)
	R.mirror(glass, Enum.NormalId.Front)
end

local function assemble(home: Instance): Model
	assert(not home:FindFirstChild(ROOT), "Residence93ShoeBench: already fitted")
	local group = Instance.new("Model")
	group.Name = ROOT
	local pad, rail = F.padded(group, PAD, U, V, FACING, WIDTH, DEPTH, 0, 1, P.CognacLeather)
	R.seat(C.part(pad, SEAT), R.Pose.Sit)
	local at = N.cf(U, V, 0, FACING)
	local shelf = Floor.top + BOARD + WELT
	local span = WIDTH - 2 * BOARD
	local panel = rail - Floor.top
	C.solid(group, "Shelf", C.offset(at, 0, shelf - WELT, 0), span, DEPTH, 2 * WELT, WELT, P.Walnut)
	C.solid(group, "Rail", C.offset(at, 0, rail - WELT, 0), span, DEPTH, 2 * WELT, WELT, P.Walnut)
	for _, side in SIDES do
		local x = side * (WIDTH - BOARD) / 2
		C.solid(group, "Gable", C.offset(at, x, Floor.top + panel / 2, 0), BOARD, DEPTH, panel, WELT, P.Walnut)
		C.solid(group, "Inlay", C.offset(at, x, Floor.top + panel / 2, -DEPTH / 2), WELT, WELT, panel, 0, P.Brass)
		slipper(group, C.offset(at, side * 0.09, shelf, -0.168) * CFrame.Angles(0, math.rad(side * 6), 0))
	end
	tray(group, at)
	mirror(group)
	return group
end

local function validate(group: Model, home: Instance)
	local cap = C.part(C.one(home, Case.Stock.Coats), Case.coat.top)
	local seat = C.part(C.one(group, PAD), SEAT)
	local mirrorPane = C.part(group, GLASS)
	local q = cap.CFrame:PointToObjectSpace(seat.Position)
	assert(-q.Z * M > cap.Size.Z * M / 2 + WIDTH / 2 and math.abs(q.X) < cap.Size.X / 2, "Seat outside coat bay")
	assert(seat:IsA("Seat") and seat.CanTouch and seat.CanCollide and seat:HasTag(Names.Tag.Seat), "Inactive seat")
	assert(seat:GetAttribute(Names.Attr.Kind) == R.Pose.Sit, "Seat pose")
	assert(
		mirrorPane:HasTag(Names.Tag.Mirror) and mirrorPane:GetAttribute(Names.Attr.Face) == Enum.NormalId.Front.Name,
		"Mirror face"
	)
	for _, item in group:GetDescendants() do
		local active = item == seat or item == mirrorPane
		assert(#item:GetTags() == (if active then 1 else 0), "Unexpected action")
		if item:IsA("BasePart") then
			assert(item.Anchored and not item.Locked, "Unfixed or structural stock")
			assert(item == seat or (not item.CanTouch and not item.CanCollide), "Blocked arrival")
		else
			assert(item:IsA("Model"), "Unexpected fitting")
		end
	end
end

local function build(root: Instance): Model
	assert(root ~= game and not root:IsDescendantOf(game), "Residence93ShoeBench: detached root required")
	local home = owner(root)
	local group = assemble(home)
	validate(group, home)
	group.Parent = home
	return group
end

local function addition(root: Instance): Detail.Plan
	local home = owner(root)
	local group = assemble(home)
	OnFrame.set(group, K.Building, K.Y0)
	return {
		target = home,
		addition = ROOT,
		removed = {},
		added = { { item = group, home = home } },
		validate = function()
			assert(owner(root) == home and not home:FindFirstChild(ROOT), "Changed coat recess")
			validate(group, home)
		end,
	}
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, addition)
end

local function restore(root: Instance, backup: Folder): string
	return Detail.restore(root, backup, owner(root), ROOT)
end

return table.freeze({ root = ROOT, build = build, prepare = prepare, restore = restore })
