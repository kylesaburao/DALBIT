--!strict
-- Three open service cupboards, each with the charge contacts facing the
-- NARAE back terminal. All loose tools and the fitted furniture stay editable.
-- A single optional addition owns the cupboards and vacuum bases together.
local Forward = require("../KitForward")
local Service =
	require(Forward.shared("ResidenceService")) :: typeof(require(game.ReplicatedStorage.DalbitShared.ResidenceService))
local Staff =
	require(Forward.shared("ResidenceStaff")) :: typeof(require(game.ReplicatedStorage.DalbitShared.ResidenceStaff))
local N = require("./ResidenceNative")
local A = require("./Residence93EastDetails")
local Form = require("./Residence93Form")
local Swap = require("./Residence93DetailSwap")
local Docks = require("./Residence93VacuumDocks")
local OnFrame = require("./OnFrame")
local Floor = require("./ResidenceFloorsPlan").top
local K, P = N.Kit, N.P
local DECOR = table.freeze({ decor = true, CastShadow = false })
local STOCK = 0.038
local BACK, FRONT = -0.175, 0.58
local CENTRE, DEPTH = (FRONT + BACK) / 2, FRONT - BACK
local TOP = 2.12
local AXIS = 0.074
local RACK_WIDTH = 0.22
local RACK = AXIS + (Staff.Width - RACK_WIDTH) / 2 - STOCK
local DIVIDER = RACK - (RACK_WIDTH + STOCK) / 2
local TOOL_BASE = 0.698
local SIDES = table.freeze({ -1, 1 })

type Round = typeof(Staff.rounds[1])
local function equipment(t: A.Frame, task: string)
	local edge = RACK
	local width = RACK_WIDTH
	-- A removable liner behind each dark return. The two side stiles and
	-- the shelf lips leave the mouths open for used microfibre sleeves.
	local rise = (TOOL_BASE - Floor - STOCK) / 3
	for i = 0, 2 do
		local y = Floor + STOCK + i * rise
		A.edge(t, "ReturnBin", 0.013, edge, CENTRE, width, DEPTH, y, y + 0.129, P.Fin, DECOR)
		A.face(t, "Pull", 0.009, edge, FRONT + 0.008, 0.105, 0.016, y + 0.074, y + 0.092, P.Brass, DECOR)
		A.edge(t, "UsedDusterSlot", 0.012, edge, 0.07, width, 0.47, y + 0.129, y + rise, P.Grate, DECOR)
	end
	for _, y in { Floor, TOOL_BASE, 1.387, 1.955 } do
		A.edge(t, "ToolShelf", 0.012, edge, CENTRE, width, DEPTH, y, y + STOCK, P.Oak, DECOR)
	end
	for i, sign in SIDES do
		local x = edge + sign * 0.052
		local a, b = t.point(x, CENTRE)
		local base, cap = TOOL_BASE + STOCK, 1.22 + 0.04 * i
		N.cylinder(t.model, "Handle", a, b, base, base + 0.18, 0.023, P.Fin, DECOR)
		N.cylinder(t.model, "Tool", a, b, base + 0.18, cap, 0.012, P.Stainless, DECOR)
		N.cylinder(t.model, "Ferrule", a, b, cap, cap + 0.022, 0.022, P.Brass, DECOR)
		local finish = if task == "Dial" then P.Grate elseif task == "Skim" then P.Celadon else P.OatmealLinen
		A.edge(t, "Head", 0.019, x, CENTRE, 0.067, 0.103, cap + 0.022, cap + 0.078, finish, DECOR)
	end
	for i = 0, 4 do
		local y = 1.387 + STOCK + 0.068 * i
		A.edge(t, "CleanSleeve", 0.029, edge, CENTRE, 0.20, 0.56, y, y + 0.068, P.OatmealLinen, DECOR)
		A.face(t, "Hem", 0.006, edge, CENTRE + 0.284, 0.134, 0.008, y + 0.019, y + 0.031, P.TealVelvet, DECOR)
	end
end

local function cupboard(parent: Instance, round: Round)
	local home = round.home
	local model = N.model(parent, round.name)
	local t = A.at(model, home.u, home.v, math.deg(home.yaw))
	local width = Staff.Width
	local b = BACK - STOCK / 2
	A.edge(t, "WalnutBack", 0.013, AXIS, b, width, STOCK, Floor, TOP, P.Walnut, DECOR)
	for _, sign in SIDES do
		local x = AXIS + sign * (width - STOCK) / 2
		A.edge(t, "Cheek", 0.012, x, CENTRE, STOCK, DEPTH, Floor, TOP, P.Walnut, DECOR)
		A.face(t, "Inlay", 0.007, x, FRONT + 0.004, 0.014, 0.008, 0.112, TOP - 0.112, P.Brass, DECOR)
	end
	A.edge(t, "Cap", 0.019, AXIS, CENTRE, width - 2 * STOCK, DEPTH, TOP - STOCK, TOP, P.Fin, DECOR)
	A.edge(t, "Divider", 0.012, DIVIDER, CENTRE, STOCK, DEPTH, Floor, TOP - STOCK, P.Oak, DECOR)
	for i = -5, 5 do
		A.face(
			t,
			"Reed",
			0.024,
			AXIS + i * 0.109,
			b - STOCK / 2 - 0.008,
			0.091,
			0.016,
			0.083,
			TOP - 0.083,
			P.Oak,
			DECOR
		)
	end
	local h = Floor + Staff.Terminal
	local seat = BACK + 0.018
	A.face(t, "ChargingPlate", 0.038, 0, (BACK + seat) / 2, 0.23, seat - BACK, h - 0.046, h + 0.046, P.Grate, DECOR)
	-- Land both contacts on the terminal, clear of the raised key on its left.
	for _, side in SIDES do
		local u, v = t.point(side * 0.014, (seat - Staff.Contact) / 2)
		local cf = N.cf(u, v, h, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0)
		Form.place(model, "ChargingContact", cf, 0.009, 0.014, -Staff.Contact - seat, 0.004, P.Brass, DECOR)
	end
	equipment(t, round.tool)
	for _, part in model:GetChildren() do
		assert(part:IsA("BasePart"), part.Name)
		part.CanQuery = false
	end
end

local function build(root: Instance): Folder
	assert(root ~= game and not root:IsDescendantOf(game), "Residence93Service: detached root required")
	assert(root:FindFirstChild(Service.Root) == nil, "Residence93Service: already installed")
	local folder = Instance.new("Folder")
	folder.Name = Service.Root
	for _, round in Staff.rounds do
		cupboard(folder, round)
	end
	Docks.build(folder)
	folder.Parent = root
	return folder
end

local function addition(root: Instance): Swap.Plan
	assert(root:FindFirstChild(Service.Root) == nil, "Residence93Service: already installed")
	local stage = Instance.new("Folder")
	local folder = build(stage)
	OnFrame.set(stage, K.Building, K.Y0)
	folder.Parent = nil
	stage:Destroy()
	return {
		target = root,
		addition = Service.Root,
		removed = {},
		added = { { home = root, item = folder } },
		validate = function()
			for _, p in folder:GetDescendants() do
				assert(#p:GetTags() == 0, p.Name)
				if p:IsA("BasePart") then
					assert(not p.CanTouch and not p.CanCollide and not p.CanQuery, p.Name)
				else
					assert(p:IsA("Model") or p:IsA("Folder"), p.Name)
				end
			end
		end,
	}
end

local function prepare(root: Instance, before: string): Swap.Prepared
	return Swap.prepare(root, before, addition)
end

local function restore(root: Instance, backup: Folder): string
	return Swap.restore(root, backup, root, Service.Root)
end

return table.freeze({ root = Service.Root, build = build, prepare = prepare, restore = restore })
