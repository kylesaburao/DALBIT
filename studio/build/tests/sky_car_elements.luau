--!strict
-- The template's elements, a chunk studio/build/tests/sky_car_harness.luau runs on its mock once it has built the
-- template (not a suite: studio/build/tests/sky_car.luau runs it, and passes this file in its command). It gets the
-- harness's context in one table and checks, each through the harness's check:
-- (a) every recipe element is built once, stamped with its fingerprint: the 36 unions and 73 parts, 109, and every
--     SkyCarAdditions entry (the trim: the plates, end lamps and landing light), each union and part checked as a
--     recipe's is in (b) and (c);
-- (b) each union's primitives, read back through the recorded CSG calls, are its recipe's 199 in all, each of its
--     shape, size, place and turn (the turn checked through SkyCarVec.rotate, apart from the build's own Euler
--     composition): a Part where it can take the size, else a one-part union of a Part at its largest axis resized to
--     the size; each in its stage: the adds joined, the negates cut from them, and the cavity tool (the tool-adds,
--     less the tool-negates) cut from that once, so BellyShell's floor stays (its tool-negate sits two cuts deep);
--     each added union is one solid (its first primitive, the only add) less its cuts, so a recipe primitive taken as
--     a cutter never adds to the car;
-- (c) each part at its size, place and turn; each gas strut on its a-to-b span at the recipe's diameter with StrutFrom
--     and StrutTo; every element in its recipe material, coloured by its palette name (Kit.Palette, else Kit.Finish),
--     neither colliding, touched nor queried.
-- Errors on the first failure.
local h = ...
local check = h.check
local descendants = h.descendants
local ALL_UNIONS = h.ALL_UNIONS
local ALL_PARTS = h.ALL_PARTS
local ADD = h.ADD
local R = h.R
local STAGES = h.STAGES
local DEPTH = h.DEPTH
local PRIMS = h.PRIMS
local leaves = h.leaves
local primitiveOk = h.primitiveOk
local point = h.point
local nearV = h.nearV
local one = h.one
local P = h.P
local ATTR = h.ATTR
local SkyCar = h.SkyCar
local SkyCarVec = h.SkyCarVec
local Enum = h.Enum
local swatch = h.swatch

local function finished(e, entry)
	local sw = swatch(entry.palette)
	return sw ~= nil
		and e.Material == Enum.Material:FromName(entry.material)
		and e.Color == sw[2]
		and e.CanCollide == false
		and e.CanTouch == false
		and e.CanQuery == false
end
local function element(entry)
	local seat = nil
	for _, s in P.Seats do
		if s.name == entry.name then
			seat = s
		end
	end
	return one(if seat ~= nil then seat.Shell else entry.name)
end

local stamped = 0
for _, d in descendants do
	if d.__attr[ATTR.Fingerprint] ~= nil then
		stamped += 1
	end
end
check(
	stamped == #ALL_UNIONS + #ALL_PARTS,
	string.format(
		"(a) %d elements stamped with a fingerprint: 109 recipes' and %d unions and %d parts added (%d)",
		#ALL_UNIONS + #ALL_PARTS,
		#ADD.unions,
		#ADD.parts,
		stamped
	)
)

local prims, bad = 0, {}
for _, u in ALL_UNIONS do
	local e = element(u)
	local expected = {}
	for _, stage in STAGES do
		for _, p in u.prims do
			if p.op == stage then
				table.insert(expected, p)
			end
		end
	end
	local got = if e ~= nil then leaves(e, 0, {}) else {}
	if table.find(R.unions, u) ~= nil then
		prims += #got
	end
	local ok = e ~= nil and #got == #u.prims and e.__attr[ATTR.Fingerprint] == SkyCar.fingerprint(u) and finished(e, u)
	for k, p in expected do
		ok = ok and got[k] ~= nil and got[k].depth == DEPTH[p.op] and primitiveOk(got[k].part, p)
	end
	if not ok then
		table.insert(bad, u.name)
	end
end
check(
	#bad == 0,
	"(a, b) the 36 unions and the added, each primitive as its entry (bad: " .. table.concat(bad, ", ") .. ")"
)
check(prims == PRIMS, "(b) 199 primitives in the unions (" .. prims .. ")")

-- each added union is its own piece less its cutters: one solid at no depth, every other primitive a cut
do
	local wrong = {}
	for _, u in ADD.unions do
		local e, solids = element(u), 0
		for _, l in (if e ~= nil then leaves(e, 0, {}) else {}) do
			if l.depth == 0 then
				solids += 1
			end
		end
		if solids ~= 1 then
			table.insert(wrong, u.name)
		end
		for k, pr in u.prims do
			if (k == 1) ~= (pr.op == "add") then
				table.insert(wrong, u.name .. "'s " .. k)
			end
		end
	end
	check(#wrong == 0, "(b) each added union is one solid less its cuts (bad: " .. table.concat(wrong, ", ") .. ")")
end

local belly = element(R.unions[1])
local deepest = 0
for _, l in leaves(belly, 0, {}) do
	deepest = math.max(deepest, l.depth)
end
check(R.unions[1].name == "BellyShell" and deepest == DEPTH["tool-negate"], "(b) BellyShell's cavity is two cuts deep")

bad = {}
for _, p in ALL_PARTS do
	local e = element(p)
	local ok = e ~= nil and e.__attr[ATTR.Fingerprint] == SkyCar.fingerprint(p) and finished(e, p)
	if ok and p.strut ~= nil then
		local a, b = point(p.strut.a), point(p.strut.b)
		local mid = SkyCarVec.scale(SkyCarVec.add(a, b), 0.5)
		local span = SkyCarVec.unit(SkyCarVec.sub(b, a))
		local from, to = e.__attr[ATTR.StrutFrom], e.__attr[ATTR.StrutTo]
		ok = nearV(e.CFrame.Position, mid.x, mid.y, mid.z)
			and nearV(e.CFrame.RightVector, span.x, span.y, span.z)
			and nearV(e.Size, SkyCarVec.len(SkyCarVec.sub(b, a)), p.size[2], p.size[3])
			and nearV(from, a.x, a.y, a.z)
			and nearV(to, b.x, b.y, b.z)
	elseif ok then
		ok = primitiveOk(e, p)
	end
	if not ok then
		table.insert(bad, p.name)
	end
end
check(
	#bad == 0,
	"(c) the 73 parts and the added as their entries, the struts on their spans (bad: "
		.. table.concat(bad, ", ")
		.. ")"
)
