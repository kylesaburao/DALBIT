--!strict
-- Steady recessed lines on the fixed door heads. Read the physical trim
-- in its own frame, whether a fresh construction or a fitted apartment.
-- The Edit preview adds one named folder. Its journal owns no original.
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Core = require("./ResidenceCore")
local Plan = require("./Residence93Plan")
local Door = require("../ResidenceDoor")
local Survey = require("./Residence93FitoutSurvey")
local Detail = require("./Residence93DetailSwap")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local ROOT = "DoorMarkers"
local HOST = table.freeze({
	walls = "Architecture",
	head = require("./Residence93Architecture").names.beam,
	inlay = "ArchitecturalInlay",
	readers = "DoorHeads",
	shell = "CoreShell",
	track = "PortalTrack",
})
local STOCK = table.freeze({ hood = "BronzeRecess", lens = "Diffuser" })
local BOTH = table.freeze({ -1, 1 })
local UPRIGHT = CFrame.Angles(math.pi / 2, 0, 0)
local TOL = K.Detail.JOINT_TOL
-- Match the rounded escutcheons. The liner ends one lip shy of the rim
-- on all four sides and in depth. Both backs seat directly on the head.
local LIP = K.Detail.WELT_D * M / 2
local DEPTH = K.Detail.PANELLING_REVEAL * M
local HEIGHT = K.Detail.BRASS_LINE_D * M

local function line(group: Model, face: CFrame, width: number, height: number, side: number)
	local frame = C.offset(face, 0, 0, side * DEPTH / 2) * UPRIGHT
	local h = height + 2 * LIP
	K.structural(C.rim(group, STOCK.hood, frame, width, h, DEPTH, h / 2, LIP, P.Fin))
	local lens = C.offset(face, 0, 0, side * (DEPTH - LIP) / 2) * UPRIGHT
	C.solid(group, STOCK.lens, lens, width - 2 * LIP, height, DEPTH - LIP, height / 2, P.Glow)
end

-- A wall can have several transoms. The lobby's two tracks run on their
-- local Z, and a single leaf's header reaches farther on the pocket side.
local function seat(sensor: BasePart, beams: { BasePart }): (CFrame, number)
	local chosen: BasePart? = nil
	local depth = 0
	for _, beam in beams do
		local rel = sensor.CFrame:ToObjectSpace(beam.CFrame)
		local across = beam.Name == HOST.track
		local span = if across then beam.Size.Z else beam.Size.X
		local along = if across then rel.LookVector else rel.RightVector
		if math.abs(rel.Position.X) + sensor.Size.X / 2 > span / 2 + TOL then
			continue
		end
		local gap = rel.Position.Y - (beam.Size.Y + sensor.Size.Y) / 2
		local depthHere = if across then beam.Size.X else beam.Size.Z
		if math.abs(gap) > TOL or math.abs(rel.Position.Z) > depthHere / 2 then
			continue
		end
		local drift = math.max(math.abs(along.Y), math.abs(along.Z)) * span / 2
		assert(chosen == nil and beam.Locked and drift <= TOL, "ambiguous door head " .. beam.Name)
		chosen, depth = beam, depthHere
	end
	assert(chosen ~= nil, "Residence93DoorMarkers: missing fixed head " .. sensor:GetFullName())
	assert(chosen.Size.Y * M > HEIGHT + 2 * LIP, "Residence93DoorMarkers: shallow head")
	local centre = sensor.CFrame:PointToObjectSpace(chosen.Position)
	return sensor.CFrame * CFrame.new(0, centre.Y, centre.Z), depth * M / 2
end

local function mark(root: Folder, portal: Instance, beams: { BasePart }, concealed: boolean, reader: Instance?)
	assert(portal:IsA("Model") and portal:HasTag(Door.Tag) and portal.PrimaryPart ~= nil, portal.Name)
	assert(root:FindFirstChild(portal.Name) == nil, "Residence93DoorMarkers: duplicate " .. portal.Name)
	local sensor = portal.PrimaryPart
	local cf, seatDepth = seat(sensor, beams)
	local half = sensor.Size.X * M / 2
	local group = N.model(root, portal.Name)
	-- Reserve the centre half of the opening around a fitted reader.
	-- The blind seams get a short, fine line within the walnut joinery.
	if reader ~= nil then
		for _, piece in reader:GetChildren() do
			assert(piece:IsA("BasePart"), piece.Name)
			local x = sensor.CFrame:PointToObjectSpace(piece.Position).X
			assert((math.abs(x) + piece.Size.X / 2) * M < half / 2, "reader in door reveal " .. portal.Name)
		end
	end
	for _, side in BOTH do
		local face = C.offset(cf, 0, 0, side * seatDepth)
		if reader ~= nil then
			local inner, outer = half / 2, half - HEIGHT
			for _, hand in BOTH do
				line(group, C.offset(face, hand * (inner + outer) / 2, 0, 0), outer - inner, HEIGHT, side)
			end
		elseif concealed then
			line(group, face, 2 * K.Detail.BRASS_LINE * M, HEIGHT / 2, side)
		else
			line(group, face, half, HEIGHT, side)
		end
	end
end

local function assemble(root: Instance): Folder
	assert(root:FindFirstChild(ROOT) == nil, "Residence93DoorMarkers: already installed")
	local fit = C.one(root, Survey.names.group)
	local doors, walls = C.one(fit, Survey.names.doors), C.one(fit, HOST.walls)
	local gallery = C.one(C.one(root, require("./Residence93Craft").root), Survey.names.gallery)
	local readers = C.one(C.one(gallery, HOST.inlay), HOST.readers)
	local folder = Instance.new("Folder")
	folder.Name = ROOT
	for _, wall in Plan.walls do
		for _, opening in wall.doors do
			if opening.leaves > 0 then
				local beams = C.parts(C.one(walls, wall.name), HOST.head)
				local reader = readers:FindFirstChild(opening.name)
				mark(folder, C.one(doors, opening.name), beams, opening.concealed, reader)
			end
		end
	end
	local lobby = C.one(C.one(root, Survey.names.core), K.Residence.Lobby)
	local tracks = C.parts(C.one(lobby, HOST.shell), HOST.track)
	local portals = C.one(lobby, Core.portals)
	assert(#tracks == #BOTH and #portals:GetChildren() == #tracks, "incomplete corridor portals")
	for _, portal in portals:GetChildren() do
		mark(folder, portal, tracks, false, nil)
	end
	assert(#folder:GetChildren() == #doors:GetChildren() + #portals:GetChildren(), "unmarked apartment door")
	return folder
end

local function validate(folder: Folder)
	for _, item in folder:GetDescendants() do
		assert(#item:GetTags() == 0, item.Name)
		if item:IsA("BasePart") then
			assert(item.Name == STOCK.lens or item.Name == STOCK.hood, item.Name)
			assert(item.Locked == (item.Name == STOCK.hood), item.Name)
			assert(not item.CanCollide and not item.CanTouch and not item.CastShadow and not item.CanQuery, item.Name)
		else
			assert(item:IsA("Model"), "Residence93DoorMarkers: unexpected item " .. item.Name)
		end
	end
	Survey.inventory(folder)
end

local function build(root: Instance): Folder
	assert(root ~= game and not root:IsDescendantOf(game), "Residence93DoorMarkers: detached root required")
	local folder = assemble(root)
	validate(folder)
	folder.Parent = root
	return folder
end

local function addition(root: Instance): Detail.Plan
	local folder = assemble(root)
	return {
		target = root,
		addition = ROOT,
		removed = {},
		added = { { home = root, item = folder } },
		validate = function()
			validate(folder)
		end,
	}
end

local function prepare(root: Instance, before: string): Detail.Prepared
	return Detail.prepare(root, before, addition)
end

local function restore(root: Instance, backup: Folder): string
	return Detail.restore(root, backup, root, ROOT)
end

return table.freeze({ root = ROOT, build = build, prepare = prepare, restore = restore })
