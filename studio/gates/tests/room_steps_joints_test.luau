-- Offline joints test of the room of GUST's sitting steps (Build/RoomSteps, brief 66 answer 21.23; design sections 4,
-- 13 and 15): RoomSteps.steps()' boxes and runs (planned by Kit.Joint.plan as Kit.run builds them), read as the joints
-- gate reads parts (each finish role's material and colour its family key), audited by Kit.Joint.audit and
-- Kit.Joint.coplanar, the gate's own geometry, in the gate's scope (Kit.Joint.member: the structure; the pads and their
-- decor cleats and lines close joints as solids): 0 offenders and 0 coplanar overlaps. Also: the parts per class against
-- the design's counts (tier 70, corner 5, back 2, cheek 10, astep 120, sjoint 135, pad 192; the near-view detail's
-- anose 120, tnose 80, tjoint 135 of which 68 start behind a pad, cheekjoint 8, padcleat 384, padline 384: Room/Steps
-- 1,645), no two parts sharing volume (Room.overlaps), every pad a Seat facing out of its own face, and only the pads'
-- cleats and lines decor and not structure. No Roblox runtime: Plan.luau, Kit.luau, Build/Facade.luau, Snapshot.luau, Build/Room.luau and
-- Build/RoomSteps.luau are passed in as source text and loaded in a shim environment (as hall_joints_test.luau).
-- Run from the repo root:
--   python3 studio/gates/luau_bundle.py studio/gates/tests/room_steps_joints_test.luau studio/build/Plan.luau kit \
--     studio/build/Build/Facade.luau studio/build/Snapshot.luau studio/build/Build/Room.luau \
--     studio/build/Build/RoomSteps.luau
-- Prints one line per check and "ALL PASS" or the failures; errors on a failure.
local planSrc, kitSrc, facadeSrc, snapshotSrc, roomSrc, stepsSrc = ...
assert(
	planSrc and kitSrc and facadeSrc and snapshotSrc and roomSrc and stepsSrc,
	"pass Plan, Kit, Facade, Snapshot, Room and RoomSteps source as arguments (see the header)"
)

-- shims ---------------------------------------------------------------------------------------
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
		__tostring = function()
			return path
		end,
	})
end
local V3
V3 = {
	__index = function(v, k)
		if k == "Magnitude" then
			return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		end
		return nil
	end,
}
function V3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end

-- the keys the shim's require resolves: Kit's and Facade's script paths, and the Room modules' string requires
local KIT, PLAN = {}, {}
local function load(src, name, modules)
	local env = setmetatable({
		script = { Parent = { Plan = PLAN, Parent = { Kit = KIT } } },
		require = function(which)
			return assert(modules[which], "shim require: no module " .. tostring(which))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = V3.new, xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end

local Plan = load(planSrc, "Plan", {})
local Kit = load(kitSrc, "Kit", { [PLAN] = Plan })
local Facade = load(facadeSrc, "Facade", { [KIT] = Kit })
local Snapshot = load(snapshotSrc, "Snapshot", {})
local Room = load(roomSrc, "Room", { ["../Kit"] = Kit, ["./Facade"] = Facade, ["../Snapshot"] = Snapshot })
local RoomSteps = load(stepsSrc, "RoomSteps", { ["../Kit"] = Kit, ["./Room"] = Room })
local J, R = Kit.Joint, Kit.Room
local PART, MODEL, ST = R.Names.Part, R.Names.Model, R.Steps

-- checks ----------------------------------------------------------------------------------------
local failures, checks = {}, 0
local function check(ok, what)
	checks += 1
	print((ok and "pass " or "FAIL ") .. what)
	if not ok then
		table.insert(failures, what)
	end
end

-- a finish's family key, as the gate reads a part: its material and colour
local function key(finish)
	local c = finish[2]
	return string.format("%s|%.4f|%.4f|%.4f", tostring(finish[1]), c.R, c.G, c.B)
end

-- a spec's gate records: its box, or its run's pieces as Kit.run builds them
local function records(list, s, i)
	local k = key(R.Finish[s.role])
	local b = s.box
	if b ~= nil then
		table.insert(list, {
			path = s.element .. "." .. s.name .. i,
			shape = "Block",
			pos = { (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2 },
			axes = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } },
			size = { b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0 },
			key = k,
			structural = s.structural,
		})
		return
	end
	for n, p in J.plan(s.run.points, s.run.section, s.run.opts) do
		table.insert(list, {
			path = s.element .. "." .. s.name .. i .. "." .. p.role .. n,
			shape = p.shape,
			pos = p.centre,
			axes = { p.x, p.y, p.z },
			size = p.size,
			key = k,
			structural = s.structural,
		})
	end
end

local specs = RoomSteps.steps()
-- every part's plan box, with its spec's place and name
local parts = {}
for i, s in specs do
	for _, b in Room.bounds(s) do
		table.insert(parts, { box = b, where = s.element .. "." .. s.name .. i })
	end
end

-- 1. the pieces per class, against the design's counts ---------------------------------------
do
	local want = {
		[PART.Tier] = 70,
		[PART.Corner] = 5,
		[PART.Back] = 2,
		[PART.Cheek] = 10,
		[PART.AisleStep] = 120,
		[PART.StepJoint] = 135,
		[PART.Pad] = 192,
		[PART.AisleNose] = 120,
		[PART.TierNose] = 80,
		[PART.TreadJoint] = 135,
		[PART.CheekJoint] = 8,
		[PART.PadCleat] = 384,
		[PART.PadLine] = 384,
	}
	local got, total = {}, 0
	for _, s in specs do
		got[s.name] = (got[s.name] or 0) + #Room.bounds(s)
	end
	for name, n in want do
		total += n
		check(got[name] == n, string.format("%s: %d parts (want %d)", name, got[name] or 0, n))
	end
	check(#parts == total, string.format("Room/Steps: %d parts (want %d)", #parts, total))
	-- the tread joints that start behind a pad: shorter than the plain ones
	local short, long = 0, 0
	for _, s in specs do
		if s.name == PART.TreadJoint then
			local b = s.box
			local len = math.max(b.x1 - b.x0, b.y1 - b.y0)
			if len < ST.Tread / 2 then
				short += 1
			else
				long += 1
			end
		end
	end
	check(short == 68, string.format("tread joints: %d behind a pad (want 68), %d from the edge line", short, long))
	local elements = {}
	for _, e in Room.elements(specs) do
		elements[e.name] = #e.pieces
	end
	check(
		elements[MODEL.StepsNW] == 5 and elements[MODEL.StepsW] ~= nil and elements[MODEL.StepsN] ~= nil,
		string.format(
			"elements: %s %d, %s %d, %s %d",
			MODEL.StepsW,
			elements[MODEL.StepsW] or 0,
			MODEL.StepsN,
			elements[MODEL.StepsN] or 0,
			MODEL.StepsNW,
			elements[MODEL.StepsNW] or 0
		)
	)
end

-- 1b. the declared contacts (RoomSteps.Declared, b6's ruling): each class's overreach is Kit.Detail.COPLANAR_SET, and
-- no piece of it passes the steps' own keep-outs by more ------------------------------------------------------------
do
	local K, names = R.KeepOut, {}
	for name in RoomSteps.Declared do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local by, worst = RoomSteps.Declared[name].by, 0
		for _, s in specs do
			if s.name == name then
				for _, b in Room.bounds(s) do
					local least = math.huge
					for _, v in { K.StepsW, K.StepsN, K.Plate } do
						least = math.min(
							least,
							math.max(0, v[1] - b.x0, v[2] - b.y0, v[3] - b.z0, b.x1 - v[4], b.y1 - v[5], b.z1 - v[6])
						)
					end
					worst = math.max(worst, least)
				end
			end
		end
		print(string.format("ACCEPTED %s overreach %.3f (measured %.3f)", name, by, worst))
		check(
			by == Kit.Detail.COPLANAR_SET and worst <= by + 1e-6,
			string.format("%s: overreach %.3f is COPLANAR_SET, no piece past it", name, by)
		)
	end
end

-- 2. the pads: Seats, each facing out of its own element's face ------------------------------------------------
do
	local faceOf = { [MODEL.StepsW] = Room.Face.W, [MODEL.StepsN] = Room.Face.N }
	local seats, wrong = 0, 0
	for _, s in specs do
		if s.seat == true then
			seats += 1
			if s.name ~= PART.Pad or s.facing ~= faceOf[s.element] or s.structural then
				wrong += 1
			end
		elseif s.name == PART.Pad or s.facing ~= nil then
			wrong += 1
		end
	end
	check(seats == 192 and wrong == 0, string.format("pads: %d Seats, %d not a pad facing its face", seats, wrong))
	local decor, off = 0, 0
	for _, s in specs do
		local isDecor = s.name == PART.PadCleat or s.name == PART.PadLine
		if s.decor == true then
			decor += 1
		end
		if (s.decor == true) ~= isDecor or (isDecor and s.structural) then
			off += 1
		end
	end
	check(decor == 768 and off == 0, string.format("decor: %d cleats and lines, %d others wrong", decor, off))
end

-- 3. no two pieces share volume -----------------------------------------------------------------------------------
do
	local pairsOf = {}
	for i = 1, #parts do
		for j = i + 1, #parts do
			if Room.overlaps(parts[i].box, parts[j].box) then
				table.insert(pairsOf, parts[i].where .. " / " .. parts[j].where)
			end
		end
	end
	check(#pairsOf == 0, string.format("%d parts, %d overlapping pairs", #parts, #pairsOf))
	for k, p in pairsOf do
		if k > 10 then
			break
		end
		print("  overlap " .. p)
	end
end

-- 4. the joints gate's geometry: 0 offenders, 0 coplanar overlaps ---------------------------------------------------
do
	local list = {}
	for i, s in specs do
		records(list, s, i)
	end
	local res = J.audit(list, {
		up = J.UP,
		skip = function(r)
			return not J.member(r)
		end,
	})
	check(
		#res.offenders == 0,
		string.format(
			"joints: %d records, %d members, joints corner %d tee %d end %d lap %d, met %d, %d offenders",
			res.records,
			res.members,
			res.joints.corner,
			res.joints.tee,
			res.joints["end"],
			res.joints.lap,
			res.met,
			#res.offenders
		)
	)
	for k, o in res.offenders do
		if k > 10 then
			break
		end
		print(
			string.format(
				"  offender %s %s / %s gap %.4f plane %.4f height %.4f",
				o.kind,
				o.a,
				o.b,
				o.gap,
				o.plane,
				o.height
			)
		)
	end
	local cop = J.coplanar(list)
	check(#cop.overlaps == 0, string.format("coplanar: %d faces, %d overlaps", cop.faces, #cop.overlaps))
	for k, o in cop.overlaps do
		if k > 10 then
			break
		end
		print(string.format("  coplanar %s / %s area %.4f", o.a, o.b, o.area))
	end
end

print(string.format("%d checks, %d failures", checks, #failures))
if #failures > 0 then
	error("FAILED: " .. table.concat(failures, "; "))
end
print("ALL PASS")
