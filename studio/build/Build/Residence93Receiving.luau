--!strict
-- One removable, unpowered trim model in the residence construction frame.
-- Rebuild the two small H01 templates outside the DataModel so the separate
-- Edit insert uses exactly the same references as a fresh Residence.build.
-- The existing furniture, hoist enclosure and diffuser never become operands.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local Services = require("./ResidenceServices")
local Utility = require("./ResidenceUtility")
local M, P = N.MetresPerStud, N.P
local DECOR: N.Options = table.freeze({ decor = true, CastShadow = false })
local BOTH = table.freeze({ -1, 1 })
local FRONT = CFrame.Angles(math.pi / 2, 0, 0)
local NAME = table.freeze({
	root = "ReceivingDetail",
	unpacking = "Unpacking",
	parcels = "Parcels",
	incoming = "Incoming",
	returns = "Returns",
	delivery = "Delivery",
	supplies = "Supplies",
	diffuser = "Diffuser",
	shade = "TaskSurround",
	case = "Case",
	top = "Counter",
	pull = "Pull",
	door = "Veneer",
	board = "Shelf",
	jamb = "Upright",
	back = "Backing",
	bin = "Bin",
	lid = "Lid",
	ticket = "Ticket",
	escutcheon = "PullBezel",
	keeper = "Keeper",
	basket = "ReturnTray",
	handle = "LeatherLoop",
	card = "TicketFrame",
	band = "BellyBand",
	piping = "LidWelt",
	chase = "Binding",
	lens = "GlareShield",
})

local function offset(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x / M, y / M, z / M)
end

local function solid(
	parent: Model,
	label: string,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	r: number,
	finish: N.Finish
)
	Form.place(parent, label, cf, w, d, h, r, finish, DECOR)
end

local function rim(
	parent: Model,
	label: string,
	cf: CFrame,
	w: number,
	d: number,
	h: number,
	r: number,
	t: number,
	finish: N.Finish
)
	Form.rimAt(parent, label, cf, w, d, h, r, t, finish, DECOR)
end

-- A fine oval around the pull leaves the original grip exposed. All
-- face trim stops within the door's outer seams and behind its handle.
local function panel(m: Model, door: BasePart, pull: BasePart)
	local p, d = pull.Size * M, door.Size * M
	local face = offset(door.CFrame, 0, 0, -d.Z / 2)
	local centre = face:PointToObjectSpace(pull.Position).Y * M
	local w, h = p.X + 0.116, p.Y + 0.038
	rim(m, NAME.escutcheon, offset(face, 0, centre, -0.004) * FRONT, w, h, 0.008, h / 2, 0.008, P.Fin)
	for _, s in BOTH do
		local x = s * (p.X / 2 + 0.021)
		solid(m, "Rosette", offset(face, x, centre, -0.005) * FRONT, 0.034, 0.034, 0.01, 0.017, P.Brass)
		solid(m, "Stud", offset(face, x, centre, -0.013) * FRONT, 0.014, 0.014, 0.006, 0.007, P.Fin)
	end
	local function field(low: number, high: number)
		local height = high - low
		local width = d.X - 0.078
		local cf = offset(face, 0, (low + high) / 2, -0.004) * FRONT
		rim(m, "RaisedMoulding", cf, width, height, 0.008, 0.065, 0.019, P.Walnut)
		rim(m, "FineLine", cf, width - 0.038, height - 0.038, 0.008, 0.046, 0.005, P.Brass)
		solid(
			m,
			"Inset",
			cf,
			width - 0.062,
			height - 0.062,
			0.008,
			0.034,
			if m.Name == NAME.parcels then P.Oak else P.Celadon
		)
	end
	field(-d.Y / 2 + 0.041, centre - h / 2 - 0.03)
	if m.Name == NAME.parcels then
		field(centre + h / 2 + 0.03, d.Y / 2 - 0.041)
	end
end

local function cabinet(parent: Model, case: Model)
	local m = N.model(parent, case.Name)
	local doors: { BasePart } = {}
	local pulls: { BasePart } = {}
	for _, item in case:GetChildren() do
		if not item:IsA("BasePart") then
			continue
		end
		local size = item.Size * M
		if item.Name == NAME.door then
			table.insert(doors, item)
		elseif item.Name == NAME.pull then
			table.insert(pulls, item)
		elseif item.Name == NAME.top then
			local lip = offset(item.CFrame, 0, -size.Y / 2 - 0.004, -size.Z / 2 + 0.0125)
			solid(m, "Bullnose", lip, size.X - 0.018, 0.019, 0.008, 0.009, P.Brass)
		elseif item.Name == NAME.case then
			for _, s in BOTH do
				local side = offset(item.CFrame, s * (size.X / 2 + 0.004), 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
				rim(m, "EndMoulding", side * FRONT, size.Z - 0.082, size.Y - 0.082, 0.008, 0.078, 0.012, P.Oak)
			end
		end
	end
	assert(#doors == #pulls and #doors > 0, "Receiving: cabinet fronts")
	for _, door in doors do
		for i, grip in pulls do
			if math.abs(door.CFrame:PointToObjectSpace(grip.Position).X) <= N.Kit.Detail.JOINT_TOL then
				panel(m, door, grip)
				table.remove(pulls, i)
				break
			end
		end
	end
	assert(#pulls == 0, "Receiving: off-axis pull")
end

-- Empty trays leave room for returned goods. The punched handhold is
-- built into a raised tab on the front, clear of the shelf nosing.
local function tray(m: Model, base: CFrame, width: number, depth: number)
	local w, d = width - 0.13, depth - 0.145
	solid(m, "TrayFloor", offset(base, 0, 0.009, 0), w, d, 0.018, 0.066, P.Walnut)
	rim(m, NAME.basket, offset(base, 0, 0.081, 0), w, d, 0.126, 0.066, 0.015, P.Oak)
	rim(m, "RolledLip", offset(base, 0, 0.15, 0), w + 0.008, d + 0.008, 0.012, 0.07, 0.023, P.Brass)
	local tab = offset(base, 0, 0.203, -d / 2 + 0.007)
	rim(m, "Handhold", tab * FRONT, 0.326, 0.094, 0.014, 0.043, 0.024, P.CognacLeather)
	for _, s in BOTH do
		local cf = offset(base, s * 0.32, 0.087, -d / 2 - 0.004)
		solid(m, "CornerBand", cf * FRONT, 0.056, 0.097, 0.008, 0.018, P.CognacLeather)
		for _, j in BOTH do
			solid(m, "Rivet", offset(cf, 0, j * 0.028, -0.007) * FRONT, 0.016, 0.016, 0.006, 0.008, P.Brass)
		end
	end
end

local function shelves(parent: Model, rack: Model)
	local m = N.model(parent, rack.Name)
	local back = assert(rack:FindFirstChild(NAME.back), "Receiving: missing backing")
	assert(back:IsA("BasePart"), "Receiving: shelf datum")
	for _, p in rack:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local size = p.Size * M
		if p.Name == NAME.board then
			-- The top course also closes the two uprights. Stop the tray
			-- schedule at its underside, keeping the top completely clear.
			if p.Position.Y < back.Position.Y + back.Size.Y / 2 - p.Size.Y then
				local cf = offset(p.CFrame, 0, size.Y / 2, 0)
				local lip = offset(cf, 0, 0.018, -size.Z / 2 + 0.014)
				solid(m, NAME.keeper, lip * FRONT, size.X - 0.044, 0.036, 0.018, 0.016, P.Walnut)
				solid(m, "Rail", offset(lip, 0, 0, -0.011) * FRONT, size.X - 0.078, 0.009, 0.004, 0.004, P.Brass)
				if rack.Name == NAME.returns then
					tray(m, cf, size.X, size.Z)
				end
			end
		elseif p.Name == NAME.jamb then
			-- A small saddle is fixed to each upright, inside the opening.
			local top = offset(p.CFrame, 0, size.Y / 2 + 0.009, 0)
			solid(m, "Finial", top, size.X - 0.004, size.Z - 0.012, 0.018, 0.02, P.Brass)
		end
	end
end

-- Leather handles frame the retained ceramic tickets. The clasps are
-- clipped to the face, with a continuous rolled welt on each lid.
local function supplies(parent: Model, bins: Model)
	local m = N.model(parent, bins.Name)
	for _, p in bins:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local size = p.Size * M
		local front = offset(p.CFrame, 0, 0, size.Z / 2)
		if p.Name == NAME.bin then
			for _, s in BOTH do
				local grip = offset(front, s * size.X * 0.315, 0, 0)
				rim(
					m,
					NAME.handle,
					offset(grip, 0, 0, 0.012) * FRONT,
					0.208,
					0.105,
					0.024,
					0.052,
					0.018,
					P.CognacLeather
				)
				for _, j in BOTH do
					local a = offset(grip, j * 0.094, 0, 0.028)
					solid(m, "Snap", a * FRONT, 0.028, 0.028, 0.008, 0.014, P.Brass)
				end
			end
		elseif p.Name == NAME.ticket then
			rim(
				m,
				NAME.card,
				offset(front, 0, 0, 0.003) * FRONT,
				size.X - 0.005,
				size.Y - 0.005,
				0.006,
				0.016,
				0.006,
				P.Brass
			)
		elseif p.Name == NAME.lid then
			local top = offset(p.CFrame, 0, size.Y / 2 + 0.004, 0)
			rim(m, NAME.piping, top, size.X - 0.033, size.Z - 0.033, 0.008, 0.046, 0.009, P.CognacLeather)
			solid(m, "Cover", top, size.X - 0.062, size.Z - 0.062, 0.008, 0.032, P.CharcoalWool)
		end
	end
end

-- The lift-off bands surround the box. The two folded sheets and wax
-- seal sit to either side of the original tape.
local function parcel(parent: Model, box: BasePart)
	local m = N.model(parent, box.Name)
	local size = box.Size * M
	local strap = 0.006
	rim(m, NAME.band, box.CFrame, size.X + 2 * strap, size.Z + 2 * strap, 0.039, strap, strap, P.CognacLeather)
	local top = offset(box.CFrame, 0, size.Y / 2, 0)
	for _, s in BOTH do
		local x = s * size.X * 0.352
		solid(m, NAME.chase, offset(top, x, 0.003, 0), 0.036, size.Z, 0.006, 0.006, P.Fin)
		for _, j in BOTH do
			local face = offset(box.CFrame, x, 0, j * (size.Z / 2 + strap + 0.003))
			-- Keep the straps flat against the parcel above and below the belt.
			local height = (size.Y - 0.039) / 2
			for _, k in BOTH do
				local side = offset(face, 0, k * (size.Y - height) / 2, -j * strap)
				solid(m, "Tie", side * FRONT, 0.036, height, strap, 0.005, P.Fin)
			end
			solid(m, "Buckle", face * FRONT, 0.05, 0.037, 0.006, 0.011, P.Brass)
		end
	end
	local note = offset(top, -0.118, 0.003, 0.034)
	solid(m, "Note", note, 0.127, 0.232, 0.006, 0.017, P.Ceramic)
	rim(m, "Envelope", offset(note, 0, 0.005, 0), 0.112, 0.213, 0.004, 0.013, 0.005, P.Oak)
	local tie = offset(top, 0.117, 0.003, -0.023)
	solid(m, "Ribbon", tie, 0.044, 0.241, 0.006, 0.019, P.TealVelvet)
	solid(m, "Seal", offset(tie, 0, 0.01, 0), 0.088, 0.088, 0.014, 0.044, P.Brass)
	rim(m, "Impression", offset(tie, 0, 0.019, 0), 0.059, 0.059, 0.004, 0.0295, 0.006, P.Fin)
end

local function surround(parent: Model, diffuser: BasePart)
	local m = N.model(parent, NAME.shade)
	local size = diffuser.Size * M
	local h = size.Y
	local cf = diffuser.CFrame
	local width, depth = size.X + 0.107, size.Z + 0.067
	rim(m, NAME.lens, cf, width, depth, h, 0.036, 0.021, P.Walnut)
	rim(m, "Trim", offset(cf, 0, -h / 2 - 0.004, 0), width, depth, 0.008, 0.036, 0.021, P.Brass)
	for _, s in BOTH do
		local x = s * (width / 2 - 0.011)
		solid(m, "Pin", offset(cf, x, -h / 2 - 0.012, 0), 0.016, 0.016, 0.008, 0.008, P.Fin)
	end
end

local function assemble(insert: Model, templates: Folder): boolean
	Services.hoist(N.Kit.folder(templates, "Cabinetry"))
	Utility.hoist(N.Kit.folder(templates, "Stock"))
	for _, item in templates:GetDescendants() do
		local name = item.Name
		if item:IsA("Model") then
			if name == NAME.unpacking or name == NAME.parcels then
				cabinet(insert, item)
			elseif name == NAME.incoming or name == NAME.returns then
				shelves(insert, item)
			elseif name == NAME.supplies then
				supplies(insert, item)
			end
		elseif item:IsA("BasePart") then
			if name == NAME.delivery then
				parcel(insert, item)
			elseif name == NAME.diffuser then
				surround(insert, item)
			end
		end
	end
	for _, item in insert:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanQuery = false
		end
	end
	return true
end

local function build(residence: Instance): Model
	assert(residence ~= game and not residence:IsDescendantOf(game), "Receiving: detached parent required")
	assert(residence:FindFirstChild(NAME.root) == nil, "Receiving: already fitted")
	local templates = Instance.new("Folder")
	local insert = Instance.new("Model")
	insert.Name = NAME.root
	local ok, message = pcall(assemble, insert, templates)
	templates:Destroy()
	if not ok then
		insert:Destroy()
		error(message)
	end
	insert.Parent = residence
	return insert
end

return table.freeze({ build = build, names = NAME })
