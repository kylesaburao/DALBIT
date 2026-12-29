--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_network_build.luau kit studio/build/Build/DataCentreNative.luau studio/build/Build/DataCentreNetworkSupports.luau studio/build/Build/DataCentreNetworkTerminals.luau studio/build/Build/DataCentreNetwork.luau
-- Compare the actual constructors and cloned stock with each graph span.
local kitSrc, nativeSrc, supportSrc, terminalSrc, networkSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local A = require("../Build/DataCentreLayout")
local D = require("../Build/DataCentreKitDecks")
local F = require("../Build/DataCentreKitFrame")
local Suspension = require("../Build/DataCentreKitSuspension")
local R = require("../Build/DataCentreKitRacks")
local Deck = require("../Build/DataCentreDeckLayout")
local Routes = require("../Build/DataCentreNetworkLayout")
local S = Routes.Service
local K = Mock.kit(kitSrc)
local N = Mock.load(
	nativeSrc,
	"Native",
	{ ["../Kit"] = K, ["../BuildingFrame"] = require("../BuildingFrame"), Common = {}, DataCentreLayout = A }
)
local pieces: { [BasePart]: { BasePart } } = {}
local dies, unions = 0, 0
local function join(parts: { BasePart }): BasePart
	dies += 1
	local f = parts[1]
	local function stamp()
		local p = Mock.new("UnionOperation")
		p.Name, p.Size, p.CFrame = f.Name, f.Size, f.CFrame
		p.Transparency = f.Transparency
		p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = f.Anchored, f.CanCollide, f.CanTouch, f.CastShadow
		pieces[p] = parts
		return p
	end
	local p = stamp()
	p.Clone = stamp
	return p
end
local modules = {
	DataCentreNetworkLayout = Routes,
	DataCentreNative = N,
	DataCentreKitDecks = D,
	DataCentreDeckLayout = Deck,
	DataCentreKitFrame = F,
	DataCentreKitSuspension = Suspension,
	DataCentreKitRacks = R,
	DataCentreUnion = { join = join },
}
local builder = Mock.load(networkSrc, "Network", {
	DataCentreNetworkLayout = Routes,
	DataCentreNative = N,
	DataCentreKitRacks = R,
	DataCentreUnion = modules.DataCentreUnion,
	DataCentreNetworkSupports = Mock.load(supportSrc, "Supports", modules),
	DataCentreNetworkTerminals = Mock.load(terminalSrc, "Terminals", modules),
})
local g = Routes.build()
local root = Mock.new("Folder")
builder.build(root)
local total = 0
local groups: { [string]: { BasePart } } = {}
local function record(name: string, p: BasePart)
	local list = groups[name]
	if list == nil then
		list = {}
		groups[name] = list
	end
	table.insert(list, p)
end
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery and not p.CastShadow, p.Name)
		assert(math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0 and p.Transparency == 0, p.Name)
		total += 1
		if p:IsA("UnionOperation") then
			unions += 1
		end
		record(p.Name, p)
	end
end
local scale = N.MetresPerStud
local origin = N.cf(0, 0, 0)
local function pos(p: BasePart): Vector3
	return origin:PointToObjectSpace(p.Position) * scale
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < K.Detail.JOINT_TOL * scale
end

-- Trace the material from each terminal to the next fitting. Include
-- both cheeks of the ladder and keep the mid-channel open above the rungs.
local material = { Main = true, Pipe = true, Busway = true, Branch = true, Drop = true, Jacket = true, Ladder = true }
local links: { [string]: { BasePart } } = {}
local keys = {
	[S.A] = K.Palette.Stainless,
	[S.B] = K.Palette.Brass,
	[S.Supply] = K.Palette.Ceramic,
	[S.Return] = K.Palette.Brass,
}
for _, id in { S.A, S.B, S.Fibre, S.Supply, S.Return } do
	local marked = false
	local list = {}
	for _, p in root:FindFirstChild(id):GetChildren() do
		if p.Name == "Band" then
			assert(p.Color == keys[id][2], "incorrect service key")
			marked = true
		end
		if material[p.Name] then
			table.insert(list, p)
		end
	end
	assert(marked or id == S.Fibre, "missing service bands")
	links[id] = list
end
local section: { [Routes.Span]: number } = {}
local levels: { [number]: { Routes.Span } } = {}
for _, s in g.spans do
	local p = assert(table.remove(links[s.id], 1))
	local a, b = s.a, s.b
	local length = math.abs(a.u - b.u) + math.abs(a.v - b.v) + math.abs(a.h - b.h)
	local u, v, h = (a.u + b.u) / 2, (a.v + b.v) / 2, (a.h + b.h) / 2
	local centre = pos(p)
	local measure = p.Size.X * scale
	if s.id == S.Supply or s.id == S.Return then
		assert(p.Name == (if s.main then "Main" else "Pipe") and near(p.Size.Y, p.Size.Z), "cooling tube")
	end
	if p.Name == "Ladder" then
		local parts = pieces[p]
		assert(#parts >= 3 and parts[3].Size.X < parts[1].Size.X, "open rungs")
		local shift = p.CFrame * parts[1].CFrame:Inverse()
		local far = origin:PointToObjectSpace((shift * parts[2].CFrame).Position) * scale
		assert((far - centre).Magnitude > parts[1].Size.Z * scale, "spaced cheeks")
		centre = (centre + far) / 2
	elseif p.Name == "Drop" or p.Name == "Jacket" then
		measure = p.Size.Y * scale
		if a.h == A.heights.rows[2] then
			local tap = assert(table.remove(groups["Tap" .. s.id], 1))
			local foot = pos(tap)
			local high = foot.Y + tap.Size.Y * scale / 2
			assert(near(foot.X, u) and near(-foot.Z, v) and near(high, centre.Y - measure / 2), "open bus tap")
			assert(near(foot.Y - tap.Size.Y * scale / 2, a.h), "unsupported tap")
			-- Roof number plates span the space between the inner
			-- edges of the bus rails, including the first and last bay.
			local inner = R.Shoulder - R.Rail / 2
			assert(R.Shoulder - math.max(p.Size.X, tap.Size.Z) * scale / 2 > inner, "row plate")
			length -= R.End.Tongue
			h += R.End.Tongue / 2
		end
	end
	assert(
		near(centre.X, u) and near(-centre.Z, v) and near(centre.Y, h) and near(measure, length),
		s.id .. " " .. p.Name
	)
	if s.main and a.h == b.h then
		local spans = levels[h] or {}
		levels[h] = spans
		table.insert(spans, s)
		section[s] = p.Size.Y * scale / 2
	end
end
for _, list in links do
	assert(#list == 0, "extra route material")
end
for _, n in g.nodes do
	local kind = if n.kind == Routes.Kind.Bend then "Elbow" elseif n.kind == Routes.Kind.Tee then "Tee" else "Cross"
	local p = assert(table.remove(groups[kind], 1))
	local v = pos(p)
	assert(p.Parent and p.Parent.Name == n.id and near(v.X, n.at.u) and near(-v.Z, n.at.v) and near(v.Y, n.at.h), kind)
end
print("PASS", total, "parts", unions, "unions", dies, "dies", #g.spans, "spans", #g.nodes, "fittings")

-- Reconstruct the carrier handoff. Grating ribs share the plate axes
-- but stop above the channels and end closures.
local function contains(r: { number }, p: Vector3): boolean
	return r[1] <= p.X and p.X <= r[3] and r[2] <= -p.Z and -p.Z <= r[4]
end
local function bearing(p: Vector3): string
	for _, beam in groups.ServiceChannel do
		local here = beam.CFrame:PointToObjectSpace(origin * (p / scale))
		if
			math.abs(here.X) <= beam.Size.X / 2
			and math.abs(here.Z) <= beam.Size.Z / 2
			and near((here.Y + beam.Size.Y / 2) * scale, 0)
		then
			return "roof"
		end
	end
	local base = A.walkwayLevels.lowest
	for _, c in A.cafes do
		if contains(Deck.bounds(c.footprint), p) and near(p.Y, base) then
			return "pan"
		end
	end
	for _, r in A.walkwayDecks do
		if not contains(r, p) then
			continue
		end
		local du, dv = r[3] - r[1], r[4] - r[2]
		local length = math.max(du, dv)
		local bins = math.max(1, math.round(length / D.BearerPitch))
		local x = if du > dv then p.X - r[1] else -p.Z - r[2]
		local side = if du > dv then math.min(-p.Z - r[2], r[4] + p.Z) else math.min(p.X - r[1], r[3] - p.X)
		if
			near(p.Y, base)
			and (
				side <= (A.landing[3] - A.landing[1] - A.walkwayLevels.net) / 2
				or math.min(x, length - x) <= D.BearerWidth
			)
		then
			return "edge"
		end
		local pitch = (length - D.BearerWidth) / bins
		local t = (x - D.BearerWidth / 2) / pitch
		assert(near(p.Y, A.walkwayLevels.top - D.BearerDrop - D.BearerDepth / 2) and near(t, math.round(t)), "rib")
		return "rib"
	end
	error("unseated rod head")
end
-- Signed distance to the outward fork face is linear along a rod.
-- Test its two ends and the innermost upper corner of the carrier.
local function outsideFork(u: number, h: number, radius: number)
	local arm = Suspension.ForkOutward
	local rise = Suspension.ForkTop - Suspension.ForkBase
	local shaft = (A.hangers[1][1] + A.hangers[1][3]) / 2
	local offset = (math.abs(u) - math.abs(shaft)) * rise - (h - Suspension.ForkBase) * arm
	assert(offset > (Suspension.ForkSection / 2 + radius) * math.sqrt(arm ^ 2 + rise ^ 2), "gallery fork")
end
local counts: { [string]: number } = {}
for _, beam in groups.ServiceChannel do
	local found = false
	local mid = pos(beam)
	local half = beam.Size.Z * scale / 2
	local alongU = math.abs(origin:ToObjectSpace(beam.CFrame).RightVector.X) > 0.5
	if not alongU and mid.X > A.core[1] and mid.X < A.core[3] and mid.Z > 0 then
		outsideFork(math.abs(mid.X) - half, mid.Y + beam.Size.Y * scale / 2, 0)
	elseif alongU then
		for _, pin in A.walkwayPins do
			if math.abs(mid.X - pin[1]) <= beam.Size.X * scale / 2 + F.Pickup then
				assert(math.abs(-mid.Z - pin[2]) > half + D.UpperRadius, "pin through rail")
			end
		end
	end
	for _, cleat in groups.Cleat do
		local p = pos(cleat)
		local here = beam.CFrame:PointToObjectSpace(cleat.Position)
		if math.abs(here.X) < beam.Size.X / 2 and math.abs(here.Z) < beam.Size.Z / 2 then
			assert(near((here.Y - beam.Size.Y / 2 - cleat.Size.Y / 2) * scale, 0), "cleat foot")
			assert(near(p.Y + cleat.Size.Y * scale / 2, F.LowerChord), "cleat head")
			if alongU then
				for _, pin in A.walkwayPins do
					if pin[2] < A.core[2] or pin[2] > A.core[4] then
						assert(math.abs(-p.Z - pin[2]) > (cleat.Size.Z * scale + F.Pickup) / 2, "pickup at cleat")
					end
				end
			end
			local u, v = F.foot(A.truss_lines, p.X, -p.Z, false)
			assert(near(u, p.X) and near(v, -p.Z), "missing truss")
			found = true
		end
	end
	assert(found, "unsupported channel")
end
for i, s in g.stations do
	local saddle, strap, rod, head = groups.Saddle[i], groups.Strap[i], groups.Rod[i], groups.Head[i]
	local p = pos(saddle)
	local bottom = p.Y - saddle.Size.Y * scale / 2
	local lower = pos(strap).Y + strap.Size.Y * scale / 2
	assert(near(p.X, s.at.u) and near(-p.Z, s.at.v) and near(saddle.Size.X * scale, s.length), "transverse saddle")
	local supported = 0
	for _, line in levels[s.at.h] do
		local a, b = line.a, line.b
		if (a.v == b.v) ~= s.alongU then
			continue
		end
		local x = if s.alongU then a.v - s.at.v else a.u - s.at.u
		local t = if s.alongU then s.at.u else s.at.v
		local lo, hi = if s.alongU then a.u else a.v, if s.alongU then b.u else b.v
		if math.abs(x) <= s.length / 2 and t >= lo and t <= hi then
			assert(s.at.h + section[line] >= bottom - K.Detail.JOINT_TOL * scale, "saddle gap")
			if line.id == S.Supply or line.id == S.Return then
				assert(near(s.at.h - section[line], lower), "strap gap")
			end
			supported += 1
		end
	end
	local cooling = s.alongU and near(s.at.v, (R.PlantPorts.Supply + R.PlantPorts.Return) / 2)
	assert(supported == (if cooling then 2 else 5), "unseated main")
	local foot = pos(saddle) + origin.UpVector * saddle.Size.Y * scale / 2
	local tip = pos(head)
	assert(
		near((pos(rod) * 2 - foot - tip).Magnitude, 0) and near((tip - foot).Magnitude, rod.Size.X * scale),
		"rod gap"
	)
	local pick = bearing(tip + origin.UpVector * head.Size.X * scale / 2)
	if pick == "roof" and not s.alongU and s.at.v < 0 and s.at.u > A.core[1] and s.at.u < A.core[3] then
		outsideFork(foot.X, foot.Y, rod.Size.Y * scale / 2)
		outsideFork(tip.X, tip.Y + head.Size.X * scale / 2, head.Size.Y * scale / 2)
		assert(math.min(math.abs(foot.X), math.abs(tip.X)) - head.Size.Y * scale / 2 > A.room[3], "portal")
		assert(-foot.Z > A.stairs[4] or -foot.Z < A.stairs[2], "stair")
	end
	counts[pick] = (counts[pick] or 0) + 1
end
print("PASS", #g.stations, "supports", counts.roof, "roof", counts.pan, "pan", counts.rib, "rib", counts.edge, "edge")
