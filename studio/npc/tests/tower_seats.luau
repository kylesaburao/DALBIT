--!strict
-- python3 studio/gates/luau_bundle.py studio/npc/tests/tower_seats.luau kit studio/npc/TowerSeats.luau studio/context/SeoulRowsRead.luau
-- Check every affected seat and board against their generated, rotated rows.
local kitSrc, seatsSrc, rowsSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Seoul = require("../../context/SeoulNames")
local kit = Mock.seoulKit(kitSrc)
local details = kit.Kit.Detail
local seats = Mock.load(seatsSrc, "TowerSeats", {})
local reader = Mock.load(rowsSrc, "SeoulRowsRead", { SeoulNames = Seoul, SeoulParts = {} })
local block = Mock.load("return Enum.PartType.Block", "Block", {})
local c = Seoul.Rows.Columns
local P, M = c.Parts, c.Meta
local function child(parent: any, class: string, name: string)
	local node = Mock.new(class)
	node.Name = name
	node.Parent = parent
	return node
end
local root = child(nil, "Model", Seoul.Root)
local section = child(root, "Model", Seoul.Models.Towers)
local gust = child(section, "Model", "Gust")
local sky = child(section, "Model", "SkyGate")
local all: { any } = {}
local function read(page: any, tower: any, pattern: string)
	local strings, rows = page.Strings, page.Rows
	local groups: { [number]: any } = {}
	for i, model in rows.Models do
		local name = strings[model[c.Models.name]]
		if string.match(name, pattern) then
			groups[i] = child(tower, "Model", name)
		end
	end
	for _, r in rows.Parts do
		local group = groups[r[P.model]]
		if group == nil or strings[r[P.shape]] ~= Seoul.Rows.Shape.Box then
			continue
		end
		local flags = strings[r[P.flags]] or ""
		if reader.hasFlag(flags, Seoul.Rows.Flag.Decor) then
			continue
		end
		local isSeat = reader.hasFlag(flags, Seoul.Rows.Flag.Seat)
		local class = if isSeat then "Seat" else "Part"
		local part = child(group, class, class)
		local id = strings[rows.Meta[r[P.meta]][M.sourceId]]
		part:SetAttribute(Seoul.Attr.SourceObjectId, id)
		part.Size = reader.sizeOf({ sx = r[P.sx], sy = r[P.sy], sz = r[P.sz] })
		part.CFrame = reader.frame(
			kit,
			{ Root = { z = 0 } },
			{ r[P.cx], r[P.cy], r[P.cz], r[P.yaw], r[P.pitch], r[P.roll] }
		)
		part.Shape = block
		part.CanCollide, part.CanTouch, part.Anchored = true, true, true
		part.Transparency = if strings[r[P.finish]] == "P:Invisible" then 1 else 0
		if isSeat then
			part.AssemblyRootPart = part
			part.GetJoints = function()
				return {}
			end
			part.GetConnectedParts = function()
				return { part }
			end
			table.insert(all, part)
		end
	end
end
read(require("../../context/SeoulPlanTowers3"), gust, "^detail%-16%-[135]%-0$")
read(require("../../context/SeoulPlanTowers23"), sky, "^garden_fit%-[23]%-[46]%-[1234]$")
read(require("../../context/SeoulPlanTowers26"), sky, "^terrace%-[23]%-[46]%-[1234]$")
local function expose(seat: any)
	return seats.expose(root, seat, Seoul, details.COPLANAR_SET)
end
local stone, terrace = 0, 0
for _, seat in all do
	local before = seat.CFrame
	local lift = if seat.Parent.Parent == gust then 0.08 else 0.24
	local restore = expose(seat)
	assert(restore ~= nil, "unreachable seat in " .. seat.Parent.Name)
	local moved = seat.CFrame
	assert(math.abs(moved.Position.Y - before.Position.Y - lift - details.COPLANAR_SET) < 1e-5, "wrong top")
	assert(
		moved.Position.X == before.Position.X
			and moved.Position.Z == before.Position.Z
			and moved.LookVector == before.LookVector,
		"seat centre or direction moved"
	)
	assert(expose(seat) == nil and seat.CFrame == moved, "cumulative adjustment")
	restore()
	assert(seat.CFrame == before, "restore original on swap")
	if seat.Parent.Parent == gust then
		stone += 1
	else
		terrace += 1
	end
end
assert(stone == 42 and terrace == 192, "all affected hosts covered")
local seat = all[1]
local original = seat.CFrame
seat.Anchored = false
assert(expose(seat) == nil, "moving seat")
seat.Anchored = true
seat.Transparency = 0
assert(expose(seat) == nil, "visible seat")
seat.Transparency = 1
seat.Occupant = {}
assert(expose(seat) == nil, "occupied seat")
seat.Occupant = nil
seat.CFrame = all[#all].CFrame
assert(expose(seat) == nil, "not on this board")
seat.CFrame = original
local restore = expose(seat)
seat.CFrame = all[#all].CFrame
restore()
assert(seat.CFrame == all[#all].CFrame, "a newer external change wins")
print("PASS 42 GUST and 192 SkyGate seat faces, native centring, fixed mounts and reversible registration")
