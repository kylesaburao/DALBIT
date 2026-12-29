--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_decks.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreDecks.luau studio/build/Build/DataCentreRounded.luau
-- Pinned circulation plan. Walk connected deck seams from the top stair, with
-- both rail shoes subtracted. No rail may cross a full-width junction.
local kitSrc, nativeSrc, decksSrc, roundedSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Frame = require("../BuildingFrame")
local Plan = require("../Plan")
local A = require("../Build/DataCentreLayout")
local Layout = require("../Build/DataCentreDeckLayout")
local Screens = require("../Build/DataCentrePartitionLayout")
local Crossings = require("../Build/DataCentrePartitionCrossings")
local D = require("../Build/DataCentreKitDecks")
local FrameKit = require("../Build/DataCentreKitFrame")
local S = require("../Build/DataCentreKitSuspension")
local Kit = Mock.kit(kitSrc)
local C = Kit.DataCentre
local scale = C.MetresPerStud
local primary = Plan.CLEAR_PRIMARY * scale
local aisle = Plan.CLEAR_AISLE * scale
local width = A.landing[3] - A.landing[1]
local margins = width - A.walkwayLevels.net
local decks: { Layout.Rect } = table.clone(A.walkwayDecks)
assert(margins / 4 >= D.PinRadius, "rod inside guard")
for _, cafe in A.cafes do
	table.insert(decks, Layout.bounds(cafe.footprint))
end
table.insert(decks, C.LocalApron)
table.insert(decks, A.bridges[2])
local edges = Layout.edges(decks, { A.landing, A.room, C.LocalShaft })
local function open(a: Layout.Rect, b: Layout.Rect): boolean
	for axis = 1, 2 do
		local other = 3 - axis
		local lo, hi = math.max(a[axis], b[axis]), math.min(a[axis + 2], b[axis + 2])
		if hi - lo - margins < primary then
			continue
		end
		if a[other] ~= b[other + 2] and a[other + 2] ~= b[other] then
			continue
		end
		local line = math.max(a[other], b[other])
		for _, edge in edges do
			if edge.alongU == (axis == 1) and edge.line == line then
				assert(edge.hi <= lo or edge.lo >= hi, "rail across shared deck")
			end
		end
		return true
	end
	return false
end
local queue: { Layout.Rect } = { A.landing }
local seen: { [number]: boolean } = {}
local cursor = 1
while cursor <= #queue do
	for i, r in decks do
		if not seen[i] and open(queue[cursor], r) then
			table.insert(queue, r)
			seen[i] = true
		end
	end
	cursor += 1
end
assert(#queue == #decks + 1, "all walks, approaches and cafe pans reached")
assert(open(A.bridges[2], A.room), "operations portal")
local apron, shaft = C.LocalApron, C.LocalShaft
assert(apron[1] == shaft[3] and apron[2] == shaft[2], "apron touches lift face")
for _, e in edges do
	if not e.alongU and e.line == shaft[3] then
		assert(e.hi <= shaft[2] or e.lo >= shaft[4], "lift threshold")
	end
end
local s = A.stairs
assert(s[4] - s[2] - margins >= primary, "finished stair width")
local flights = Layout.flights(A.landing, s, A.walkwayLevels.top, Plan.STAIR_RISER * scale, aisle)
for i, f in flights do
	local drop = f.top - f.bottom
	assert(math.round(drop * 1000) <= math.round(Plan.STAIR_RISER * scale * 1000) * f.steps, "house riser limit")
	assert(math.abs(f.finish - f.start) > drop, "positive going beyond rise")
	if i % 2 == 0 then
		assert(f.top == flights[i - 1].bottom and f.bottom == 0, "rest to floor")
		assert(f.finish == s[i - 1], "foot lands at apron")
		local upper = flights[i - 1]
		local path = Layout.guardPath(upper, f, D.Newel)
		local direction = math.sign(f.finish - f.start)
		assert(path[1][1] == upper.start + direction * D.Newel, "newel meets glass")
		assert(path[1][2] > upper.bottom and path[1][2] < upper.top, "newel seats on slope")
		assert(
			path[2][1] == upper.finish and path[3][1] == f.start and path[2][2] == path[3][2],
			"flat guard between slopes"
		)
		assert(path[4][1] == f.finish and path[4][2] == f.bottom, "guard at stair foot")
	else
		for _, r in A.walkwayDecks do
			if r[4] > s[2] and r[2] < s[4] then
				assert(r[1] >= math.abs(f.finish) or r[3] <= -math.abs(f.finish), "deck above upper flight")
			end
		end
	end
end
print("PASS", #decks, "linked decks", #edges, "open-edge guards", #flights, "flights", flights[1].steps, "rises each")
print(
	"PASS clear studs",
	A.walkwayLevels.net / scale,
	(s[4] - s[2] - margins) / scale,
	(apron[3] - apron[1] - margins) / scale,
	"headroom",
	(A.walkwayLevels.lowest - flights[1].bottom) / scale
)

-- Inspect the real constructor. Every flat panel is a lattice of separate
-- crossing members over air, with just one walkable invisible face.
local native = Mock.load(
	nativeSrc,
	"Native",
	{ ["../Kit"] = Kit, ["../BuildingFrame"] = Frame, Common = {}, DataCentreLayout = A }
)
-- Keep the actual CSG inputs, including those represented by template clones.
-- The Building mock's union proxy alone cannot show holes or shifted strips.
local operands: { [BasePart]: { BasePart } } = {}
local calls, batches, ribCalls, ribs, floorCalls = 0, 0, 0, 0, 0
local nuts, boardCount = 0, 0
local function proxy(parts: { BasePart }): BasePart
	local batch = Mock.new(if #parts == 1 then "Part" else "UnionOperation")
	local first = parts[1]
	batch.Name, batch.CFrame = first.Name, first.CFrame
	batch.Anchored, batch.CanCollide = first.Anchored, first.CanCollide
	batch.CanTouch, batch.CanQuery = first.CanTouch, first.CanQuery
	batch.Clone = function()
		return proxy(parts)
	end
	operands[batch] = parts
	return batch
end
local function join(parts: { BasePart }): BasePart
	assert(#parts <= D.Batch, "oversized grate batch")
	if #parts > 1 then
		if parts[1].Name == "Ribs" then
			ribCalls += 1
		elseif parts[1].Name == "OakBoard" then
			floorCalls += 1
		elseif parts[1].Name == "LockNut" then
			nuts += 1
		else
			calls += 1
		end
	end
	return proxy(parts)
end
-- This lightweight environment provides the CFrame constructor, but omits
-- the identity constant used by detached rounded stock.
local identity = "local CFrame = setmetatable({identity = CFrame.new(0, 0, 0)}, {__index = CFrame})\n"
local rounded = Mock.load(identity .. roundedSrc, "Rounded", {
	DataCentreNative = native,
	DataCentreKitSuspension = S,
	DataCentreUnion = { join = proxy },
})
local builder = Mock.load(decksSrc, "Decks", {
	DataCentreNative = native,
	DataCentreRounded = rounded,
	DataCentreKitSuspension = S,
	Circulation = {
		sign = function(parent: Instance, name: string)
			local plate = Mock.new("Part")
			plate.Name = name
			plate.Anchored = true
			plate.Parent = parent
			return plate
		end,
	},
	DataCentreUnion = { join = join },
	DataCentreDeckLayout = Layout,
	DataCentreKitDecks = D,
	DataCentreKitFrame = FrameKit,
})
local root = Mock.new("Folder")
builder.build(root)
local panels, bars, ties, slopes, floors = 0, 0, 0, 0, 0
local edge = margins / 2
local origin = native.cf(0, 0, 0)
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= Kit.Detail.JOINT_TOL * scale
end

-- Verify all centre lines, including the two boundaries of each panel and
-- every seam between clones. Neither family can turn into an opaque sheet.
local function checkBars(parts: { BasePart }, r: Layout.Rect, top: number, alongU: boolean, diagonal: boolean): number
	local u0, v0, u1, v1 = r[1], r[2], r[3], r[4]
	local lo, hi = if alongU then v0 else u0, if alongU then v1 else u1
	local index = math.ceil((lo + D.Bar / 2) / D.Pitch - 0.5)
	local area = 0
	for _, batch in parts do
		batches += 1
		local pieces = operands[batch]
		local offset = origin:ToObjectSpace(batch.CFrame) * pieces[1].CFrame:Inverse()
		for _, part in pieces do
			local p = (offset * part.CFrame).Position * scale
			local d = part.Size * scale
			local at = (index + 0.5) * D.Pitch
			local cut = if diagonal then (u1 - u0) / (v1 - v0) else 0
			assert(
				part.Name == batch.Name and not part.CanCollide and not part.CanQuery and not part.CanTouch,
				"non-interactive bars"
			)
			if alongU then
				local start = u0 + cut * (at + D.Bar / 2 - v0)
				assert(near(-p.Z, at) and near(d.Z, D.Bar) and near(d.Y, D.TieDepth), "tie section")
				assert(near(p.X - d.X / 2, start) and near(p.X + d.X / 2, u1), "tie ends")
				assert(near(p.Y + d.Y / 2, top - D.BarDepth), "tie top")
			else
				local stop = if diagonal then v0 + (at - D.Bar / 2 - u0) / cut else v1
				assert(near(p.X, at) and near(d.X, D.Bar) and near(d.Y, D.BarDepth), "bearing section")
				assert(near(-p.Z - d.Z / 2, v0) and near(-p.Z + d.Z / 2, stop), "bearing ends")
				assert(near(p.Y + d.Y / 2, top), "bearing top")
			end
			area += d.X * d.Z
			index += 1
		end
	end
	assert((index + 0.5) * D.Pitch + D.Bar / 2 > hi, "missing last bars")
	return area
end
local function checkRibs(parts: { BasePart }, r: Layout.Rect)
	local du, dv = r[3] - r[1], r[4] - r[2]
	local longU = du > dv
	local first = if longU then r[1] else r[2]
	local length = math.max(du, dv)
	local bays = math.max(1, math.round(length / D.BearerPitch))
	local count, channels, webs = 0, 0, 0
	for _, batch in parts do
		local pieces = operands[batch]
		local offset = origin:ToObjectSpace(batch.CFrame) * pieces[1].CFrame:Inverse()
		for _, part in pieces do
			local p = (offset * part.CFrame).Position * scale
			local d = part.Size * scale
			local at = first + count / bays * (length - D.BearerWidth) + D.BearerWidth / 2
			assert(not part.CanCollide and not part.CanQuery and not part.CanTouch, "non-interactive rib")
			if part.Name == "Closure" then
				assert(near(p.Y - d.Y / 2, A.walkwayLevels.lowest) and near(d.X, D.BearerWidth), "edge seat")
				continue
			elseif part.Name == "Channel" then
				assert(near(p.Y - d.Y / 2, A.walkwayLevels.lowest), "channel underside")
				assert(near(p.Y + d.Y / 2, A.walkwayLevels.top - D.BearerDrop - D.BearerDepth / 2), "channel seat")
				channels += d.X
				continue
			elseif part.Name == "SeatWeb" then
				assert(near(p.Y - d.Y / 2, A.walkwayLevels.top - D.BearerDrop + D.BearerDepth / 2), "web seat")
				assert(near(p.Y + d.Y / 2, A.walkwayLevels.top - D.BarDepth - D.TieDepth), "web crown")
				webs += d.X
				continue
			end
			assert(near(p.Y, A.walkwayLevels.top - D.BearerDrop) and near(d.Y, D.BearerDepth), "rib datum")
			if longU then
				assert(near(p.X, at) and near(d.X, D.BearerWidth), "rib station U")
				assert(near(-p.Z, (r[2] + r[4]) / 2) and near(d.Z, dv), "rib span V")
			else
				assert(near(-p.Z, at) and near(d.X, D.BearerWidth), "rib station V")
				assert(near(p.X, (r[1] + r[3]) / 2) and near(d.Z, du), "rib span U")
			end
			count += 1
		end
	end
	assert(count == bays + 1, "rib stations including both ends")
	assert(near(channels, 2 * length) and near(webs, channels), "continuous paired seats")
	ribs += count
end
local function checkGrid(model: Instance)
	local grate, tie, footing = 0, 0, 0
	local groups: { { BasePart } } = { {}, {}, {} }
	local bounds: Layout.Rect = {}
	local top, diagonal = 0, false
	local available = 0
	for _, p in model:GetChildren() do
		assert(p:IsA("BasePart"), "unexpected grate member")
		local size = p.Size * scale
		if p.Transparency == 1 then
			assert(p.CanCollide and (p.Name == "Footing" or p.Name == "SillFooting"), "continuous grate footing")
			footing += 1
			diagonal = p:IsA("WedgePart")
			local center = origin:PointToObjectSpace(p.Position) * scale
			local w, d = if diagonal then size.Z else size.X, if diagonal then size.Y else size.Z
			bounds = { center.X - w / 2, -center.Z - d / 2, center.X + w / 2, -center.Z + d / 2 }
			top = center.Y + (if diagonal then size.X else size.Y) / 2
			available = if diagonal then w * d / 2 else w * d
		else
			assert(not p.CanCollide, "bars must not catch feet")
			if p.Name == "Grate" then
				grate += #operands[p]
				table.insert(groups[1], p)
			elseif p.Name == "Tie" then
				tie += #operands[p]
				table.insert(groups[2], p)
			elseif p.Name == "Ribs" then
				table.insert(groups[3], p)
			else
				assert(
					p.Name == "Stringer" or p.Name == "Sill" or p.Name == "Channel" or p.Name == "SeatWeb",
					"visible infill in deck"
				)
				assert(math.round(math.min(size.X, size.Z) * 1000) <= math.round(edge * 1000), "wide support")
			end
		end
	end
	local area = checkBars(groups[1], bounds, top, false, diagonal) + checkBars(groups[2], bounds, top, true, diagonal)
	local parent = model.Parent
	local walk = if parent then tonumber(string.match(parent.Name, "^Walk(%d+)$") or "") else nil
	if walk then
		checkRibs(groups[3], A.walkwayDecks[walk])
	else
		assert(#groups[3] == 0, "unexpected ribs outside walks")
	end
	assert(footing == 1 and grate > 0 and tie > 0 and area < available, "open lattice required")
	bars += grate
	ties += tie
	panels += 1
end
for _, p in root:GetDescendants() do
	if p.Name == "Grating" then
		checkGrid(p)
	elseif p.Name == "Slope" then
		slopes += 1
	elseif p.Name == "Floor" or p.Name == "Operations" then
		floors += 1
	end
end
-- Main walk and apron, operations link, upper landing, two rests,
-- and lobby bridge's notched plate (three rectangles and one triangle).
assert(panels == #A.walkwayDecks + 3 + #flights / 2 + 4, "grate coverage")
assert(slopes == #flights and floors == #A.cafes + 1, "flights and separate interiors")
assert(calls < batches and batches < bars + ties, "reuse grate batches")
print("PASS grate panels", panels, "bars", bars, "ties", ties, "batches", batches, "unions built", calls)

local counts: { [string]: number } = {}
local total = 0
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and p.Locked and p:GetAttribute(Kit.STRUCTURAL), p.Name .. " unlocked")
		total += 1
		counts[p.Name] = (counts[p.Name] or 0) + 1
		if p.Name == "Guard" or p.Name == "StairGuard" then
			assert(p.Transparency == 1 and p.CanCollide, "open guard keeps collision")
		end
	end
end
assert(counts.Handrail == counts.Guard + counts.StairGuard, "guard backing follows all rail segments")
assert(counts.Infill == counts.Handrail * #D.RailLevels, "horizontal guard members")
assert(counts.JoistWeb == D.JoistCount and counts.JoistFlange == counts.JoistWeb, "joists span operations")
assert(
	counts.Primary == 2 and counts.Flange == counts.Primary and counts.SoffitDiffuser == counts.Primary,
	"longitudinal beams"
)
assert(counts.Saddle == #A.hangers and counts.CrossHead == 2 and counts.CrossFlange == 2, "hanger support")
local section: { [string]: typeof(D.Bed) } =
	{ SoffitBed = D.Bed, Skirt = D.Skirt, Rim = D.Sill, Reveal = D.Reveal, OakLip = D.Oak, Stone = D.Stone }
local frame = root:FindFirstChild("Cradle")
local uLines, vLines, arcs = 0, 0, 0
for _, j in D.stoneJoints() do
	if j.u ~= j.a and j.v ~= j.b then
		arcs += 1
	elseif j.u == j.a and j.b - j.v > D.DrainLength then
		assert(near(j.u, (uLines - D.TileHalfU + 0.5) * D.TileU), "porcelain U joints")
		uLines += 1
	elseif j.v == j.b and j.a - j.u > D.TileU * (2 * D.TileHalfU - 1) then
		assert(near(j.v, (vLines - D.TileHalfV + 0.5) * D.TileV), "porcelain V joints")
		vLines += 1
	end
end
assert(uLines == 2 * D.TileHalfU and vLines == 2 * D.TileHalfV and arcs == 4 * D.FootCuts, "porcelain grid")
assert(counts.AirSlot == 6 and counts.Drain == 8 and counts.DrainEnd == 2 * counts.AirSlot, "twin drains")
for _, p in frame:GetChildren() do
	if p.Name == "StoneJoint" or p.Name == "Drain" or p.Name == "DrainEnd" or p.Name == "AirSlot" then
		local q = origin:PointToObjectSpace(p.Position) * scale
		assert(not p.CanCollide and not p.CanQuery and not p.CanTouch, "inlaid finish only")
		assert(near(q.Y + p.Size.Y * scale / 2, A.walkwayLevels.top + D.InlayRise), "inlay datum")
		if p.Name == "AirSlot" then
			assert(near(p.Size.Z * scale, D.SlotLength) and near(p.Size.X * scale, D.SlotWidth), "slot stock")
			assert(math.abs(math.abs(q.X) - D.DrainU) <= D.SlotPitch + Kit.Detail.JOINT_TOL * scale, "drain offset")
		end
	end
end
print("PASS porcelain field", (uLines + 1) * (vLines + 1) - 4, "full cells, four corners and", counts.AirSlot, "slots")
for name, layer in section do
	local p = frame:FindFirstChild(name)
	local pieces = operands[p]
	assert(not p.CanCollide and not p.CanQuery and #pieces == 6, "detached rounded layers")
	assert(near(p.Size.X * scale, layer.width * S.Stretch) and near(p.Size.Z * scale, layer.length), "pan plan")
	local centre = origin:PointToObjectSpace(p.Position) * scale
	assert(near(centre.X, A.gallery_origin[1]) and near(-centre.Z, A.gallery_origin[2]), "rounded course pivot")
	assert(near(pieces[1].Position.Magnitude, 0), "first box at pan centre")
	for i = 3, #pieces do
		assert(near(pieces[i].Size.Y * scale, layer.radius * 2), "corner diameter")
		local pos = pieces[i].Position * scale
		assert(near(math.abs(pos.X), layer.width / 2 - layer.radius), "rounded U return")
		assert(near(math.abs(pos.Z), layer.length / 2 - layer.radius), "rounded V return")
	end
	local height = origin:PointToObjectSpace(p.Position).Y * scale
	assert(near(height - p.Size.Y * scale / 2, A.walkwayLevels.top - layer.drop), "course base " .. name)
end
for _, r in A.hangers do
	local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local seated = false
	for _, p in frame:GetChildren() do
		if p.Name == "Primary" then
			local point = origin:PointToObjectSpace(p.Position) * scale
			seated = seated
				or (near(point.X, x) and near(math.abs(-point.Z - y), (p.Size.Z * scale + S.ShaftDepth) / 2))
			local cross = frame:FindFirstChild("CrossHead")
			assert(near(point.Y, origin:PointToObjectSpace(cross.Position).Y * scale), "aligned crosshead centre")
		end
	end
	assert(seated, "primary does not carry a hanger axis")
end
assert(counts.GripShadow == counts.StairGuard, "continuous dark stair grip")
assert(counts.Terminal == 4 * #A.bridges, "two complete rail returns per approach")
assert(counts.Gusset == #A.hangers and counts.TieBolt == counts.Gusset * 2, "paired girder fixings")
assert(
	counts.Adjuster == counts.Suspension and counts.LockNut == counts.Adjuster and nuts == 1,
	"suspension connections"
)
assert(counts.Grip == counts.Tread * D.RibCount and counts.NosingTab == counts.Tread * 2, "finished step edges")
assert(counts.Newel == counts.RestBearing and counts.Newel == counts.NewelFoot, "rest supports")
print("PASS deck parts", total, "guards", counts.Handrail, "joists", counts.JoistWeb)
print("PASS ribs", ribs, "batches", counts.Ribs, "unions built", ribCalls)

-- Probe the built collision line through both inside and outside turns
-- around the hanger, up to the slanted core. Keep the portal clear.
local function checkLobby(bridge: Instance)
	local barriers: { BasePart } = {}
	local corners, terminals = 0, 0
	for _, part in bridge:GetChildren() do
		if part.Name == "Guard" or part.Name == "Corner" then
			assert(part:IsA("BasePart") and part.CanCollide, "unbacked lobby edge")
			table.insert(barriers, part)
			if part.Name == "Corner" then
				corners += 1
			end
		elseif part.Name == "Terminal" then
			terminals += 1
		end
	end
	assert(#barriers == 10 and corners == 4 and terminals == 4, "lobby guard turns and ends")
	local function blocked(u: number, v: number): boolean
		local point = native.cf(u, v, A.walkwayLevels.top + D.RailLevels[2]).Position
		for _, part in barriers do
			local q = part.CFrame:PointToObjectSpace(point)
			local d = part.Size / 2
			local tol = Kit.Detail.JOINT_TOL
			if math.abs(q.X) <= d.X + tol and math.abs(q.Y) <= d.Y + tol and math.abs(q.Z) <= d.Z + tol then
				return true
			end
		end
		return false
	end
	local p, r = A.northLanding, edge / 2
	local path = {
		{ p[2][1] - r, p[2][2] },
		{ p[3][1] - r, p[3][2] + r },
		{ p[4][1] + r, p[4][2] + r },
		{ p[5][1] + r, p[5][2] + r },
		{ p[6][1] - r, p[6][2] + r },
		{ p[7][1] - r, p[7][2] },
	}
	for i = 2, #path do
		local a, b = path[i - 1], path[i]
		local du, dv = b[1] - a[1], b[2] - a[2]
		local steps = math.ceil((math.abs(du) + math.abs(dv)) / r)
		for j = 0, steps do
			assert(blocked(a[1] + du * j / steps, a[2] + dv * j / steps), "gap in hanger return")
		end
	end
	for u = -A.walkwayLevels.net / 2, A.walkwayLevels.net / 2, r do
		assert(not blocked(u, p[1][2]), "blocked gallery entrance")
	end
	print("PASS lobby guard turns", corners, "terminals", terminals)
end
checkLobby(root:FindFirstChild("LobbyBridge"))

-- Measure the actual runs on either side of each fixed pocket. The mock's
-- lookAt drops rotation, so use tube length along the common rail centreline.
local sectionCounts: { [string]: number } =
	table.freeze({ Shoe = 1, ShoeLip = 1, Guard = 1, Handrail = 1, Infill = #D.RailLevels })
local function checkPocket(run: Screens.Run, gate: Screens.Gate, side: number)
	local u, v = Screens.uv(run, gate.station + side * (width - edge) / 2, 0)
	local at = native.cf(u, v, gate.floor, if run.alongU then 0 else 90)
	local ends: { [number]: { [string]: number } } = { [-1] = {}, [1] = {} }
	for _, part in root:FindFirstChild("Perimeter"):GetChildren() do
		local q = at:PointToObjectSpace(part.Position) * scale
		if q.Y < 0 or not near(q.X, 0) then
			continue
		end
		local half = (if part.Name == "Stanchion" then part.Size.Y else part.Size.X) * scale / 2
		local reach = math.abs(q.Z) - half
		assert(reach > Screens.HalfDepth or near(reach, Screens.HalfDepth), gate.code .. " through " .. part.Name)
		if near(reach, Screens.HalfDepth) then
			local face = ends[math.sign(q.Z)]
			face[part.Name] = (face[part.Name] or 0) + 1
		end
	end
	for _, face in ends do
		for name, count in sectionCounts do
			assert(face[name] == count, gate.code .. " missing " .. name .. " at skin")
		end
	end
	local pins: { number } = {}
	for _, part in root:FindFirstChild("Hangers"):GetChildren() do
		if part.Name == "Suspension" then
			local q = at:PointToObjectSpace(part.Position) * scale
			if near(q.X, 0) then
				assert(math.abs(q.Z) - D.Nut / 2 >= Screens.Drive, gate.code .. " hanger through drive")
				for _, pin in pins do
					assert(not near(q.Z, pin), gate.code .. " duplicate hanger")
				end
				table.insert(pins, q.Z)
			end
		end
	end
end
local pockets = 0
local function checkWalk(run: Screens.Run)
	for _, gate in run.gates do
		if gate.floor == A.walkwayLevels.top then
			for _, side in { -1, 1 } do
				checkPocket(run, gate, side)
				pockets += 1
			end
		end
	end
end
for _, run in Screens.runs do
	checkWalk(run)
end
checkWalk(Crossings.north)
print("PASS upper pocket rail pairs", pockets)

-- Both edges of the flat rest must run from bend post to pocket, with
-- no duplicate guard or support through the leaf. Keep one uncut grate.
local function checkStairCrossing(stairs: Instance)
	local run = Crossings.stair
	local gate = run.gates[1]
	local lo, hi = flights[3].finish, flights[4].start
	local half = (s[4] - s[2]) / 2
	local sections: { [string]: number } = {
		Handrail = 1,
		GripShadow = 1,
		Infill = #D.RailLevels,
		StairGuard = 1,
	}
	local footing = 0
	for _, part in stairs:GetDescendants() do
		if part.Name == "Footing" and part:IsA("BasePart") then
			local p = origin:PointToObjectSpace(part.Position) * scale
			local size = part.Size * scale
			if near(p.X, (lo + hi) / 2) then
				assert(near(p.Y + size.Y / 2, gate.floor) and near(-p.Z, gate.station), "rest threshold")
				assert(near(size.X, hi - lo) and near(size.Z, 2 * half), "rest footprint")
				footing += 1
			end
		end
	end
	assert(footing == 1, "continuous stair crossing")
	for _, side in { -1, 1 } do
		local v = gate.station + side * (half - edge / 2)
		local ends: { [number]: { [string]: number } } = { [-1] = {}, [1] = {} }
		for _, part in stairs:GetChildren() do
			if not part:IsA("BasePart") or (sections[part.Name] == nil and part.Name ~= "Stanchion") then
				continue
			end
			local p = origin:PointToObjectSpace(part.Position) * scale
			if not near(-p.Z, v) or p.X < lo or p.X > hi then
				continue
			end
			local face = math.sign(p.X - run.line)
			local reach = math.abs(p.X - run.line)
			if part.Name == "Stanchion" then
				assert(reach - D.LowRail / 2 >= Screens.HalfDepth, "stanchion through stair pocket")
				continue
			end
			local radius = part.Size.X * scale / 2
			assert(near(reach - radius, Screens.HalfDepth), "stair pocket " .. part.Name)
			assert(near(p.X + face * radius, if face < 0 then lo else hi), "stair bend " .. part.Name)
			assert(math.abs(-p.Z - gate.station) - edge / 2 >= Screens.HalfClear, "rail in stair opening")
			ends[face][part.Name] = (ends[face][part.Name] or 0) + 1
		end
		for _, face in ends do
			for name, count in sections do
				assert(face[name] == count, gate.code .. " stair section " .. name)
			end
		end
	end
	print("PASS stair crossing", gate.code, "full rest", hi - lo, 2 * half)
end
checkStairCrossing(root:FindFirstChild("Stairs"))

-- Reconstruct the occupied rectangles from each union's first-operand
-- pivot. Every field must reach the room perimeter with only the oak joints
-- exposed, including rotated clones on the west and east elevations.
for index, cafe in A.cafes do
	local pan = root:FindFirstChild("Pan" .. index)
	local localFrame = native.cf(cafe.anchor[1], cafe.anchor[2], A.walkwayLevels.top, cafe.yaw)
	local floor = pan:FindFirstChild("Floor")
	local bed = pan:FindFirstChild("FloorBed")
	local span = floor.Size * scale
	local w, depth =
		if math.abs(cafe.yaw) == 90 then span.Z else span.X, if math.abs(cafe.yaw) == 90 then span.X else span.Z
	local pitch = depth / D.OakRows
	local rows: { { { number } } } = {}
	assert(floor.CanCollide and floor.Transparency == 1 and not bed.CanCollide, "separate pan footing")
	for _, p in pan:GetChildren() do
		if p.Name ~= "OakBoard" then
			continue
		end
		local pieces = operands[p]
		local offset = localFrame:ToObjectSpace(p.CFrame) * pieces[1].CFrame:Inverse()
		assert(not p.CanCollide and not p.CanTouch and not p.CanQuery, "oak snags")
		for _, board in pieces do
			local point = (offset * board.CFrame).Position * scale
			local size = board.Size * scale
			local row = math.round(-point.Z / pitch + 0.5)
			assert(row >= 1 and row <= D.OakRows and near(-point.Z, (row - 0.5) * pitch), "board row")
			assert(near(size.Z, pitch - D.BoardGap) and near(point.Y + size.Y / 2, 0), "finished oak datum")
			assert(near(size.Y, D.BoardDepth) and board.Color == pieces[1].Color, "oak stock")
			rows[row] = rows[row] or {}
			table.insert(rows[row], { point.X - size.X / 2, point.X + size.X / 2 })
			boardCount += 1
		end
	end
	for j = 1, D.OakRows do
		local row = rows[j]
		table.sort(row, function(a, b)
			return a[1] < b[1]
		end)
		local start = -w / 2
		for k, board in row do
			local length = if k == 1 then D.Board * (1 + (j - 1) % D.Stagger) / D.Stagger else D.Board
			assert(near(board[1], start + D.BoardGap / 2), "open board seam")
			start = math.min(start + length, w / 2)
			assert(near(board[2], start - D.BoardGap / 2), "board stagger")
		end
		assert(near(start, w / 2), "short room row")
	end
end
print("PASS oak boards", boardCount, "batches", counts.OakBoard, "unions built", floorCalls)

local joint = A.walkwayLevels.handrail + D.Ferrule
local adjustment = joint + D.Ferrule
for _, p in root:GetDescendants() do
	if not p:IsA("BasePart") then
		continue
	end
	if p.Name == "LockNut" then
		local pieces = operands[p]
		local offset = origin:ToObjectSpace(p.CFrame) * pieces[1].CFrame:Inverse()
		for i, nut in pieces do
			local height = (offset * nut.CFrame).Position.Y * scale
			local target = if i == 1 then adjustment - D.Shoulder / 2 else adjustment + D.SpliceLength + D.Shoulder / 2
			assert(near(height, target), "nut does not meet sleeve")
		end
	elseif p.Name == "LowerPin" or p.Name == "Suspension" then
		local h = origin:PointToObjectSpace(p.Position).Y * scale
		local upper = p.Name == "Suspension"
		local foot = if upper then joint else A.walkwayLevels.lowest
		local head = if upper then A.heights.trusses[1] + FrameKit.PinSeat else joint
		assert(near(h - p.Size.X * scale / 2, foot) and near(h + p.Size.X * scale / 2, head), "pin ends")
		assert(near(p.Size.Y * scale / 2, if upper then D.UpperRadius else D.PinRadius), "stepped pin")
	elseif p.Name == "EdgeInsert" or p.Name == "StepInsert" then
		assert(not p.CanCollide and not p.CanQuery and not p.CanTouch and #p:GetChildren() == 0, "passive insert")
		if p.Name == "EdgeInsert" then
			local h = origin:PointToObjectSpace(p.Position).Y * scale
			assert(near(h + p.Size.Y * scale / 2, A.walkwayLevels.lowest), "edge insert flush")
		else
			assert(near(p.Size.Z * scale, D.TreadWidth) and near(p.Size.X * scale, D.TreadInsert), "tread insert")
		end
	end
end
assert(counts.LowerPin == counts.Suspension and counts.StepInsert == counts.Tread, "stepped rods and tread inserts")
print("PASS rods", counts.LowerPin, "edge inserts", counts.EdgeInsert, "treads", counts.StepInsert)
