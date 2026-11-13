-- The harness studio/build/tests/ground_hall.luau hands to build_mock_test.luau's mock (its EXTRA.harness), run once the
-- mock has built the Building. Not a suite: ground_hall.luau runs it. It sets the build beside a DalbitContext holding
-- the context plan (the source the driver passes, as the place holds it, so Kit has its street floor), builds the G
-- elevator hall (Build/GroundHall.build) into a folder with Kit as it is (Kit.ARRIVAL.Gust, the move's switch), and
-- checks:
-- (a) the hall is one Model named Kit.GroundHallNames.Root with its core (Kit.GroundHallNames.Core) holding the
--     LiftLobby that Kit.Lifts.Floors.G's lobby path names under Kit.ARRIVAL.Gust, and how many parts it holds;
-- (b) every part stands inside the hall's keep-out (GroundHall.keepOut) once taken back through Kit.GroundHall to
--     plate terms, and the parts reach the box's walls, its wall tops and the run-out's outer edge;
-- (c) the hall is the existing one without the 150 and 151 cores' extras: six lift doors' leaves, the core door's
--     pocket leaves, no service or fire door, no lobby back wall, no moon, the run-out's brass line;
-- (d) no attribute that holds a place (OnFrame.CARRY) is stamped in it (setting the Model on the frame carries none);
-- (e) under Kit.ARRIVAL.Site (a second tree, its Kit's source at Site) the hall holds no spawn; the spawn
--     (GroundHall.spawn) set on the G frame stands at plate (68, 138) on the finished floor, world (1463.612, y0,
--     -233.435), facing the core door (world yaw 119.072).
-- (f) under Kit.ARRIVAL.Gust (Kit as it is) the hall holds the one spawn, at plate (68, 138).
-- Its Snapshot rows in the frame are studio/gates/mock_snapshot.py's GroundHall root.
-- The mock's Model pivot is a plain property: PivotTo moving every part under a Model (as in Roblox) is stood in for
-- here, this run only, as studio/lifts/tests/runtime.luau does. Prints one line per check and errors on the first
-- failure.
local ctx, contextSrc = ...
local env, m, req = ctx.env, ctx.methods, ctx.requireModule
local Vector3 = env.Vector3
local new = env.Instance.new

local DESIGN_TOL = 1e-3 -- the design notes' world numbers are rounded to 0.001
local TOL = 1e-6 -- studs: the frame's float error on the hall, far under the snapshot's 0.001
local SPAWN_WORLD = { 1463.612, -233.435 } -- the spawn's world X and Z in the design notes
local SPAWN_YAW = 119.072 -- its world yaw there

local passed = 0
local function check(ok, what)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end

-- ---------------------------------------------------------------- the mock's stand-in, this run only
local mockGetPivot, mockPivotTo = m.GetPivot, m.PivotTo
m.GetPivot = function(o)
	local primary = o.ClassName == "Model" and rawget(o, "__props").PrimaryPart
	return if primary then primary.CFrame else mockGetPivot(o)
end
m.PivotTo = function(o, c)
	if o.ClassName == "Model" then
		local delta = c * m.GetPivot(o):Inverse()
		for _, d in m.GetDescendants(o) do
			if ctx.BASEPART[d.ClassName] then
				d.CFrame = delta * d.CFrame
			end
		end
	end
	mockPivotTo(o, c)
end

-- ---------------------------------------------------------------- the build beside its context plan
local tree = new("Folder")
tree.Name = "Tree"
local kit = m.Clone(ctx.kit)
kit.Parent = tree
local dc = new("Folder")
dc.Name = "DalbitContext"
dc.Parent = tree
local plan = new("ModuleScript")
plan.Name = "ContextPlan"
rawset(plan, "__source", contextSrc)
plan.Parent = dc

local Kit = req(kit.Kit)
local Build = req(kit.Build)
local BuildingFrame = req(kit.BuildingFrame)
local GroundHall = req(m.FindFirstChild(kit.Build, "GroundHall"))
local Plan, F = Kit.Plan, Kit.GroundHall
check(Kit.Arrival == Kit.ARRIVAL.Gust, "Kit.Arrival is the switch's, Gust")

local folder = new("Folder")
folder.Name = "Dalbit"
local ok, hall = xpcall(GroundHall.build, debug.traceback, folder)
check(ok, "GroundHall.build: " .. tostring(hall))

-- ---------------------------------------------------------------- (a) the model
local NAMES = Kit.GroundHallNames
check(hall.ClassName == "Model" and hall.Name == NAMES.Root and hall.Parent == folder, "(a) one Model under the parent")
local core = m.FindFirstChild(hall, NAMES.Core)
local lobby = core and m.FindFirstChild(core, "LiftLobby")
check(lobby ~= nil, "(a) the core holds its LiftLobby")
local gustPath = "Dalbit." .. NAMES.Root .. "." .. NAMES.Core .. ".LiftLobby"
local steps = string.split(gustPath, ".")
check(
	m.FindFirstChild(folder, steps[2]) == hall and m.FindFirstChild(hall, steps[3]) == core and lobby.Name == steps[4],
	"(a) the path Kit names under Gust reaches its lobby"
)
local parts = {}
for _, d in m.GetDescendants(hall) do
	if ctx.BASEPART[d.ClassName] then
		table.insert(parts, d)
	end
end
check(#parts > 0, string.format("(a) the hall holds %d parts", #parts))

-- ---------------------------------------------------------------- (b) inside the keep-out, through the frame
local boxes = GroundHall.keepOut()
local EPS = Kit.Detail.COPLANAR_SET
local lo = { math.huge, math.huge, math.huge }
local hi = { -math.huge, -math.huge, -math.huge }
local stray = 0
for _, p in parts do
	local cf, h = p.CFrame, p.Size / 2
	local a = { math.huge, math.huge, math.huge }
	local b = { -math.huge, -math.huge, -math.huge }
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local w = cf * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)
				local q = { BuildingFrame.toPlate(F, w) }
				for i = 1, 3 do
					a[i], b[i] = math.min(a[i], q[i]), math.max(b[i], q[i])
					lo[i], hi[i] = math.min(lo[i], q[i]), math.max(hi[i], q[i])
				end
			end
		end
	end
	local inside = false
	for _, k in boxes do
		inside = inside
			or (
				a[1] >= k[1] - EPS
				and a[2] >= k[2] - EPS
				and a[3] >= k[3] - EPS
				and b[1] <= k[4] + EPS
				and b[2] <= k[5] + EPS
				and b[3] <= k[6] + EPS
			)
	end
	if not inside then
		stray += 1
		print("      outside: " .. m.GetFullName(p))
	end
end
check(stray == 0, "(b) every part stands inside the keep-out in plate terms")
local box, run = boxes[1], boxes[2]
local function near(a, b)
	return math.abs(a - b) <= TOL
end
check(
	near(lo[1], box[1]) and near(hi[1], box[4]) and near(hi[2], box[5]),
	"(b) the walls reach the box's sides and end"
)
check(near(lo[2], run[2]), string.format("(b) the run-out reaches plate y %.2f", run[2]))
check(near(hi[3], box[6]) and near(lo[3], box[3]), "(b) from the walls' foot to their tops")
check(near(box[6] - box[3], 16.2), "(b) the wall tops stand 16.2 over the pave, the walls' foot (street z 16.2)")

-- ---------------------------------------------------------------- (c) the existing hall, no extras
local count = {}
for _, d in m.GetDescendants(hall) do
	count[d.Name] = (count[d.Name] or 0) + 1
end
check((count.LiftDoor or 0) == 2 * 2 * Plan.LIFTS_PER_BANK, "(c) six lift doors, two leaves each")
check((count.CoreDoorLeaf or 0) > 0, "(c) the core door's pocket leaves")
check(count[Kit.Lifts.Service.DoorName] == nil and count.FireDoor == nil, "(c) no service or fire door")
check(count.LobbyBackWall == nil, "(c) the north core wall is the lobby's end wall")
check(count.MoonDisc == nil, "(c) no moon")
check((count.ThresholdLine or 0) == 1, "(c) one brass line at the run-out's edge")

-- ---------------------------------------------------------------- (d) no carried attribute
local carried = 0
for _, d in m.GetDescendants(hall) do
	for name in m.GetAttributes(d) do
		if Build.OnFrame.CARRY[name] ~= nil then
			carried += 1
		end
	end
end
check(carried == 0, "(d) no attribute that holds a place")

-- ---------------------------------------------------------------- (e) the spawn, and under Kit.ARRIVAL.Site
local function spawnsIn(root)
	local found = {}
	for _, d in m.GetDescendants(root) do
		if d.ClassName == "SpawnLocation" then
			table.insert(found, d)
		end
	end
	return found
end
-- a second tree whose Kit's source has Kit.Arrival at Site in place of the switch's Gust: the hall holds no spawn
local SITE_LINE, GUST_LINE = "Kit.Arrival = Kit.ARRIVAL.Site\n", "Kit.Arrival = Kit.ARRIVAL.Gust\n"
local siteTree = new("Folder")
local siteKit = m.Clone(ctx.kit)
siteKit.Parent = siteTree
local kitModule = m.FindFirstChild(siteKit, "Kit")
local src = rawget(kitModule, "__source")
local at = string.find(src, GUST_LINE, 1, true)
check(at ~= nil, "(e) Kit's source holds its Arrival line at Gust")
rawset(kitModule, "__source", string.sub(src, 1, at - 1) .. SITE_LINE .. string.sub(src, at + #GUST_LINE))
m.Clone(dc).Parent = siteTree
local SK = req(siteKit.Kit)
check(SK.Arrival == SK.ARRIVAL.Site, "(e) the second Kit is at Site")
local siteHall = req(m.FindFirstChild(siteKit.Build, "GroundHall")).build(new("Folder"))
check(#spawnsIn(siteHall) == 0, "(e) under Site the hall holds no spawn")
local pad = new("Model")
local spawn = GroundHall.spawn(pad, 0)
BuildingFrame.setModel(F, Kit.Y0, pad)
local top = spawn.CFrame * Vector3.new(0, spawn.Size.Y / 2, 0)
local px, py, pz = BuildingFrame.toPlate(F, top)
check(
	near(px, Plan.LOBBY_SPAWN[1]) and near(py, Plan.LOBBY_SPAWN[2]) and near(pz, 0),
	"(e) the spawn at plate (68, 138)"
)
check(
	math.abs(top.X - SPAWN_WORLD[1]) < DESIGN_TOL
		and near(top.Y, F.y0)
		and math.abs(top.Z - SPAWN_WORLD[2]) < DESIGN_TOL,
	"(e) its top at world (1463.612, -1999.8, -233.435)"
)
local look = spawn.CFrame.rz * -1 -- a part's look vector
local yaw = math.deg(math.atan2(-look.X, -look.Z))
check(math.abs(((yaw - SPAWN_YAW) + 180) % 360 - 180) < DESIGN_TOL, "(e) facing the core door, world yaw 119.072")
local dx, dy = BuildingFrame.worldVectorToPlate(F, look.X, look.Y, look.Z)
check(near(dx, 0) and near(dy, -1), "(e) facing plate -y, the core door")

-- ---------------------------------------------------------------- (f) under Kit.ARRIVAL.Gust
-- Kit as it is: the hall holds the one spawn, at plate (68, 138) through the frame
local found = spawnsIn(hall)
check(#found == 1, "(f) under Gust the hall holds the one spawn")
local gtop = found[1].CFrame * Vector3.new(0, found[1].Size.Y / 2, 0)
local gx, gy, gz = BuildingFrame.toPlate(F, gtop)
check(near(gx, Plan.LOBBY_SPAWN[1]) and near(gy, Plan.LOBBY_SPAWN[2]) and near(gz, 0), "(f) at plate (68, 138)")

print("ALL PASS (" .. passed .. " checks)")
return 0
