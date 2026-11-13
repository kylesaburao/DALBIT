-- Offline build of the Sky Garden's ceiling art (phase 5g: SkyCeiling.build) on build_mock_test's Roblox mock. Not
-- runnable alone: the driver studio/gates/tests/skyceiling_test.py appends it to the mock (build_mock_test.luau up to
-- its build) with the sources of studio/build and studio/context. Run from the repo root:
--   python3 studio/gates/tests/skyceiling_test.py
-- It builds SkyGarden.build (the garden with its ceiling, through SkyGarden's optional hook) and SkyCeiling.build on
-- a bare stand-in garden, and checks: the hook built a SkyCeiling model; the tiles are one per SkyCeilingPlan
-- rectangle, the seams one per SEAMS row, the collars one per column and the spill lights one per SPILL point; every
-- tile's top face lies at SkyGardenPlan.CEIL (the Deck slab's underside) and it is SKY_TILE_T thick; every tile and
-- seam is built in Kit.SkyArt.DayMaterial (the unlit painting; the client turns the night's Neon); no tile overlaps
-- a cut-out (the core's rect, or a column with its brass ring, Plan.COL_R + ContextPlan's junction ring_out), nor
-- another tile, nor leaves the plate; every sub-model holds at most about SkyGardenPlan.CHUNK parts and streams
-- Atomic; the glow script and its recolour queue module sit in the model, with Kit.SkyArt's values as the model's
-- attributes. Prints the counts, then "ALL PASS" or the failures; errors on a failure.

-- the context kit: ServerStorage.DalbitContext from studio/context (ModuleScripts, and Scripts for the .client
-- templates, which are cloned, never run)
local ctx = new("Folder")
ctx.Name = "DalbitContext"
ctx.Parent = ss
do
	local list = {}
	for path in SOURCES do
		table.insert(list, path)
	end
	table.sort(list)
	for _, path in list do
		local base, kind = string.match(path, "^context/([%w]+)%.?(%a*)%.luau$")
		if base then
			module(base, path, ctx, (kind == "server" or kind == "client") and "Script" or "ModuleScript")
		end
	end
end

local KitM = requireModule(kit.Kit)
local Plan = KitM.Plan
local SG = requireModule(ctx.SkyGardenPlan)
local SC = requireModule(ctx.SkyCeilingPlan)
local CP = requireModule(ctx.ContextPlan)
local SkyCeiling = requireModule(ctx.SkyCeiling)
local D = KitM.Detail
local failures = {}
local function check(ok, label)
	print(string.format("  %s  %s", ok and "PASS" or "FAIL", label))
	if not ok then
		table.insert(failures, label)
	end
end

-- 1. the garden builds its ceiling through SkyGarden's hook
local folder = new("Folder")
folder.Name = "DalbitContext"
folder.Parent = workspace
local okGarden, garden = xpcall(requireModule(ctx.SkyGarden).build, debug.traceback, folder)
if not okGarden then
	print("ERR SkyGarden.build: " .. tostring(garden))
end
local hooked = okGarden and methods.FindFirstChild(garden, "SkyCeiling")
check(hooked ~= nil and hooked.ClassName == "Model", "SkyGarden.build built the SkyCeiling model (the hook)")

-- 2. the ceiling on a bare garden
local bare = new("Model")
bare.Name = KitM.SkyGarden.Model
bare.Parent = workspace
local okCeiling, ceiling = xpcall(SkyCeiling.build, debug.traceback, bare)
check(okCeiling, "SkyCeiling.build ran" .. (okCeiling and "" or ": " .. tostring(ceiling)))
if not okCeiling then
	error("skyceiling_test: " .. #failures .. " failure(s)")
end

-- plan <- world: Kit.world's axes
local o = KitM.world(0, 0, 0)
local ex, ey, ez = KitM.world(1, 0, 0) - o, KitM.world(0, 1, 0) - o, KitM.world(0, 0, 1) - o
local function toPlan(v)
	local d = v - o
	return V3.Dot(d, ex), V3.Dot(d, ey), V3.Dot(d, ez)
end

-- 3. the garden's jeongja tablet place (decision 18; interfaces item 16, names in Kit.Food.Table): one Attachment on
-- the tea table's top, tagged, with its Place and Key; its CFrame the tablet foot's centre at the plan's side, the
-- tablet's inset in, looking in across the table as that side's sitter does (a grill's TabletAt convention; the mock
-- build's tablet facing check measures the screen against the seat); its Seats ObjectValue naming a Folder of
-- ObjectValues to the four cushions' Seats
do
	local TP, tp, pv = KitM.Food.Table, SG.PAVILION.tablet, SG.PAVILION
	local found = {}
	for _, d in (okGarden and garden:GetDescendants() or {}) do
		if d:HasTag(TP.TabletPlaceTag) then
			table.insert(found, d)
		end
	end
	local a = found[1]
	local ok = #found == 1 and a.ClassName == "Attachment" and a.Name == TP.TabletPlaceName
		and a:GetAttribute(TP.TabletPlaceAttribute) == tp.place and a:GetAttribute(TP.TabletPlaceKeyAttribute) == tp.key
		and a.Parent and a.Parent.Name == "TeaTable"
	if ok then
		local cf = a.Parent.CFrame * a.CFrame
		local x, y, z = toPlan(cf.Position)
		local out = pv.sides[tp.side]
		local inset = pv.tea.s / 2 - D.HOST_TABLET_W
		local lx, ly = toPlan(cf.Position + cf.LookVector)
		ok = math.abs(x - (pv.c[1] + out[1] * inset)) < D.JOINT and math.abs(y - (pv.c[2] + out[2] * inset)) < D.JOINT
			and math.abs(z - (SG.Z + pv.maru_z + pv.tea.z + pv.tea.t)) < D.JOINT
			and math.abs(lx - x + out[1]) < D.JOINT and math.abs(ly - y + out[2]) < D.JOINT
	end
	check(ok, string.format("the jeongja tablet's place: %d Attachment tagged %s (Place %s, Key %s) on the tea table's "
		.. "top at its %s side, looking in", #found, TP.TabletPlaceTag, tp.place, tp.key, tp.side))
	local ref = ok and methods.FindFirstChild(a, TP.TabletPlaceSeats)
	local list = ref and ref.ClassName == "ObjectValue" and ref.Value
	local seats, nSides = {}, 0
	for _ in pv.sides do
		nSides += 1
	end
	if list and list.ClassName == "Folder" and list.Name == KitM.Grills.SeatList then
		for _, v in list:GetChildren() do
			if v.ClassName == "ObjectValue" and v.Value and v.Value.ClassName == "Seat"
				and v.Value.Parent and v.Value.Parent.Name == "JeongjaFurniture" then
				seats[v.Value] = true
			end
		end
	end
	local n = 0
	for _ in seats do
		n += 1
	end
	check(n == nSides, string.format("its %s names the Folder %s of %d ObjectValues to the cushions' Seats (%d)",
		TP.TabletPlaceSeats, KitM.Grills.SeatList, nSides, n))
end

-- 4. the service lift at the garden (decision 27; Kit.Lifts.Service.Floors and Landings[GARDEN]): Core181's service
-- door on the core's west face, its span the service landing's (Service.Doors). Where the service lift stops at the
-- garden it opens: the sill under its two leaves and the stainless casing round the opening, its front the landing's
-- casing depth off the bare wall; where it doesn't, its two leaves stay closed (Core.floor), with no sill or casing
do
	local S, key = KitM.Lifts.Service, KitM.Lifts.GARDEN
	local stops = table.find(S.Floors, key) ~= nil
	local landing, span = S.Landings[key], S.Doors.west
	if stops then
		check(
			landing ~= nil and landing.face == "west",
			"Kit.Lifts.Service stops at " .. key .. ", its landing on the core's west face"
		)
	end
	check(
		span ~= nil and span[1] == SG.CORE181.service[1] and span[2] == SG.CORE181.service[2],
		"the west service door's span is the garden's (SkyGardenPlan.CORE181.service)"
	)
	local core = okGarden and methods.FindFirstChild(garden, "Core181", true)
	local sills, leaves, casing, casingBad = 0, 0, 0, 0
	-- the casing's front: west of the core's west face
	local front = if landing ~= nil then Plan.CORE[1] - landing.casing else nil
	for _, p in (core and methods.GetDescendants(core) or {}) do
		if BASEPART[p.ClassName] then
			if p.Name == "ServiceLiftSill" then
				sills += 1
			elseif p.Name == S.DoorName then
				leaves += 1
			elseif string.sub(p.Name, 1, #"ServiceLiftCasing") == "ServiceLiftCasing" then
				casing += 1
				-- its westmost corner: the front face
				local west = math.huge
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local x = toPlan(
								(p.CFrame * CFrame.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, sz * p.Size.Z / 2)).Position
							)
							west = math.min(west, x)
						end
					end
				end
				if front == nil or math.abs(west - front) > D.JOINT then
					casingBad += 1
				end
			end
		end
	end
	if stops then
		check(
			sills == 1 and leaves == 2 and casing >= 3 and casingBad == 0,
			string.format(
				"Core181's service door opens: %d sill, %d leaves, %d casing members (%d with a front off %.2f)",
				sills,
				leaves,
				casing,
				casingBad,
				front or 0
			)
		)
	else
		check(
			sills == 0 and leaves == 2 and casing == 0,
			string.format(
				"Core181's service door stays closed (no stop at %s): %d sill, %d leaves, %d casing members",
				key,
				sills,
				leaves,
				casing
			)
		)
	end
end

local counts, roles = { tile = 0, Seam = 0, BrassLine = 0, Collar = 0, Spill = 0, other = 0 }, {}
for _, r in SC.ROLES do
	roles[r] = true
end
local tol = D.JOINT_TOL / 10
local topBad, thickBad, cutBad, plateBad, matBad = 0, 0, 0, 0, 0
local cover = {}
local overlapBad = 0
local colCut = Plan.COL_R + CP.DETAIL.junction.ring_out
local lights = 0
for _, p in methods.GetDescendants(ceiling) do
	if BASEPART[p.ClassName] then
		if (roles[p.Name] or p.Name == "Seam") and p.Material ~= KitM.SkyArt.DayMaterial then
			matBad += 1
		end
		if roles[p.Name] then
			counts.tile += 1
			local cx, cy, cz = toPlan(p.CFrame.p)
			-- Kit.box: Size X along plan x, Y vertical, Z along plan y
			local hx, hy, hz = p.Size.X / 2, p.Size.Z / 2, p.Size.Y / 2
			if math.abs(cz + hz - SG.CEIL) > tol then
				topBad += 1
			end
			if math.abs(2 * hz - D.SKY_TILE_T) > tol then
				thickBad += 1
			end
			local x0, y0, x1, y1 = cx - hx, cy - hy, cx + hx, cy + hy
			if x0 < -tol or y0 < -tol or x1 > Plan.PLATE + tol or y1 > Plan.PLATE + tol then
				plateBad += 1
			end
			local c = SC.CORE
			local hit = x0 < c[3] - tol and x1 > c[1] + tol and y0 < c[4] - tol and y1 > c[2] + tol
			for _, col in Plan.COLS do
				local dx = math.max(x0 - col[1], 0, col[1] - x1)
				local dy = math.max(y0 - col[2], 0, col[2] - y1)
				hit = hit or math.sqrt(dx * dx + dy * dy) < colCut - tol
			end
			if hit then
				cutBad += 1
			end
			-- each tile's cells (SC.TILE studs) once
			for i = math.round(x0 / SC.TILE), math.round(x1 / SC.TILE) - 1 do
				for j = math.round(y0 / SC.TILE), math.round(y1 / SC.TILE) - 1 do
					local k = i .. "," .. j
					if cover[k] then
						overlapBad += 1
					end
					cover[k] = true
				end
			end
		elseif counts[p.Name] then
			counts[p.Name] += 1
		else
			counts.other += 1
		end
	elseif LIGHT[p.ClassName] then
		lights += 1
	end
end
local chunkBad, atomicBad, chunks = 0, 0, 0
for _, m in methods.GetChildren(ceiling) do
	if m.ClassName == "Model" then
		chunks += 1
		local n = 0
		for _, d in methods.GetDescendants(m) do
			if BASEPART[d.ClassName] then
				n += 1
			end
		end
		if n > SG.CHUNK then
			chunkBad += 1
		end
		if m.ModelStreamingMode ~= Enum.ModelStreamingMode.Atomic then
			atomicBad += 1
		end
	end
end
local glow = methods.FindFirstChild(ceiling, "SkyCeilingGlow")
local queue = methods.FindFirstChild(ceiling, KitM.SkyArt.QueueModule)

print(string.format("SkyCeiling: %d tiles, %d seams, %d frame lines, %d collars, %d spill carriers, %d lights, "
	.. "%d other; %d sub-models", counts.tile, counts.Seam, counts.BrassLine, counts.Collar, counts.Spill, lights,
	counts.other, chunks))
check(counts.tile == #SC.RECTS, string.format("tiles %d = the plan's rectangles %d", counts.tile, #SC.RECTS))
check(counts.Seam == #SC.SEAMS, string.format("seams %d = the plan's seam rows %d", counts.Seam, #SC.SEAMS))
check(counts.Collar == #Plan.COLS, string.format("collars %d = the columns %d", counts.Collar, #Plan.COLS))
check(counts.Spill == #SC.SPILL and lights == #SC.SPILL,
	string.format("spill carriers %d and lights %d = the plan's points %d", counts.Spill, lights, #SC.SPILL))
check(counts.other == 0, "no part outside the tiles, seams, frame, collars and spill")
check(topBad == 0, string.format("every tile's top face at SkyGardenPlan.CEIL %g (%d off)", SG.CEIL, topBad))
check(thickBad == 0, string.format("every tile Kit.Detail.SKY_TILE_T %g thick (%d off)", D.SKY_TILE_T, thickBad))
check(matBad == 0, string.format("every tile and seam built in Kit.SkyArt.DayMaterial (%d not)", matBad))
check(cutBad == 0,
	string.format("no tile overlaps a cut-out (the core, or a column within %g) (%d do)", colCut, cutBad))
check(overlapBad == 0, string.format("no two tiles overlap (%d cells twice)", overlapBad))
check(plateBad == 0, string.format("every tile on the plate (%d off)", plateBad))
check(chunkBad == 0 and atomicBad == 0, string.format("%d sub-models, each at most SkyGardenPlan.CHUNK %d parts "
	.. "(%d over) and Atomic (%d not)", chunks, SG.CHUNK, chunkBad, atomicBad))
check(glow ~= nil and glow.ClassName == "Script" and glow.Enabled == true,
	"the SkyCeilingGlow client script, enabled, in the model")
check(queue ~= nil and queue.ClassName == "ModuleScript",
	"the glow's recolour queue (Kit.SkyArt.QueueModule), a ModuleScript, in the model beside it")
check(ceiling:GetAttribute("NightGain") == KitM.SkyArt.NightGain and ceiling:GetAttribute("Tag") == KitM.SkyArt.Tag
	and ceiling:GetAttribute("NightScale") == KitM.SkyArt.NightScale
	and ceiling:GetAttribute("HaloScale") == KitM.SkyArt.HaloScale
	and ceiling:GetAttribute("NightNeon") == table.concat(KitM.SkyArt.NightNeon, KitM.SkyArt.ListSeparator)
	and ceiling:GetAttribute("GardenLights") == table.concat(KitM.SkyArt.GardenLights, KitM.SkyArt.ListSeparator)
	and ceiling:GetAttribute("QueueModule") == KitM.SkyArt.QueueModule,
	"Kit.SkyArt's values on the model as attributes")
if #failures > 0 then
	error("skyceiling_test: " .. #failures .. " failure(s)")
end
print("ALL PASS")
