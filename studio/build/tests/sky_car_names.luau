--!strict
-- The template's runtime names and rigs, a chunk studio/build/tests/sky_car_harness.luau runs on its mock once it has
-- built the template (not a suite: studio/build/tests/sky_car.luau runs it, and passes this file in its command). It
-- gets the harness's context in one table and checks, each through the harness's check:
-- (d) every runtime name in SkyCarNames.Part resolves once in the template, in its class and its home: Root (the
--     PrimaryPart, invisible, at Root's frame's origin unturned, which is the recipes' ground under the centre by
--     SkyCarModel.fromRecipe), ThrustAt and each door's RideAt Attachments in Root (the RideAt on the recipes' point,
--     facing its `faces`), each seat a solid invisible Seat facing the car's centre holding its Belt, Buckle and Shell,
--     each door, pod and leg a Model holding its pieces, the cruise thrusters' pieces in the car; every name in the
--     template is unique;
-- (e) each rig's attributes are the recipe's through SkyCarModel's map and SkyCarNames' sign rule, written out here
--     (not read from SkyCarModel.turnFromRecipe, so a flipped rule fails): RigAxis axisFromRecipe(axis), RigPoint
--     fromRecipe(point), RigOpenDeg -openDeg, RigRangeDeg -rangeDeg, RigTravel +travel;
-- (f) SkyCar.frame() puts every recipe point where SkyCarModel.fromRecipe does.
-- Errors on the first failure.
local h = ...
local check = h.check
local byName = h.byName
local one = h.one
local nearV = h.nearV
local point = h.point
local dir = h.dir
local template = h.template
local R = h.R
local P = h.P
local CLASS = h.CLASS
local MOVING = h.MOVING
local ATTR = h.ATTR
local SkyCar = h.SkyCar
local Vector3 = h.Vector3

local dupes = {}
for name, list in byName do
	if #list > 1 then
		table.insert(dupes, name)
	end
end
check(#dupes == 0, "(d) every name in the template is unique (twice: " .. table.concat(dupes, ", ") .. ")")

local root = one(P.Root)
check(
	root ~= nil
		and template.PrimaryPart == root
		and root.Transparency == 1
		and nearV(root.CFrame.Position, 0, 0, 0)
		and nearV(root.CFrame.RightVector, 1, 0, 0)
		and nearV(root.CFrame.UpVector, 0, 1, 0),
	"(d) Root is the PrimaryPart, invisible, at Root's frame unturned"
)
local ground = point({ 0, R.ground, 0 })
check(
	nearV(root.CFrame.Position, ground.x, ground.y, ground.z),
	"(d) Root's frame is fromRecipe's: the recipes' ground"
)

local thrust = one(P.ThrustAt)
check(thrust ~= nil and thrust.ClassName == CLASS.Attachment and thrust.__props.Parent == root, "(d) ThrustAt in Root")

local function inside(name: string, parentName: string, class: string?)
	local x = one(name)
	return x ~= nil
		and x.__props.Parent ~= nil
		and x.__props.Parent.Name == parentName
		and (class == nil or x.ClassName == class)
end
local okDoors = true
for _, d in P.Doors do
	local pt = nil
	for _, q in R.points do
		if q.name == d.RideAt then
			pt = q
		end
	end
	local a = one(d.RideAt)
	local p, f = point(pt.pos), dir(pt.faces)
	okDoors = okDoors
		and inside(d.name, template.Name, CLASS.Model)
		and inside(d.RideAt, P.Root, CLASS.Attachment)
		and nearV(a.CFrame.Position, p.x, p.y, p.z)
		and nearV(a.CFrame.LookVector, f.x, f.y, f.z)
end
check(okDoors, "(d) Door1 and Door2 are Models; their RideAts in Root on the recipes' points, facing their faces")

local okSeats = true
for _, s in P.Seats do
	local seat = one(s.name)
	local toCentre = if seat ~= nil then -math.sign(seat.CFrame.Position.Z) else 0
	okSeats = okSeats
		and inside(s.name, template.Name, CLASS.Seat)
		and seat.Transparency == 1
		and seat.CanCollide == true
		and nearV(seat.CFrame.LookVector, 0, 0, toCentre)
		and inside(s.Belt, s.name)
		and inside(s.Buckle, s.name)
		and inside(s.Shell, s.name)
end
check(okSeats, "(d) six solid invisible Seats facing the centre, each holding its Belt, Buckle and Shell")

local okRigs = true
for _, t in P.Pods do
	okRigs = okRigs and inside(t.name, template.Name, CLASS.Model)
	for _, piece in { t.Nozzle, t.Glow, t.Line } do
		okRigs = okRigs and inside(piece, t.name)
	end
end
for _, l in P.Legs do
	okRigs = okRigs and inside(l.name, template.Name, CLASS.Model) and inside(l.Pad, l.name) and inside(l.Strut, l.name)
end
for _, c in P.Cruise do
	for _, piece in { c.Nozzle, c.Glow, c.Line } do
		okRigs = okRigs and inside(piece, template.Name)
	end
end
check(okRigs, "(d) the pods and legs are Models holding their pieces; the cruise thrusters' pieces in the car")

-- ---------------------------------------------------------------- (e) and (f)
local rigs, okAttrs = 0, true
for key, r in R.rigs do
	if MOVING[r.kind] then
		rigs += 1
		local holder = nil
		for _, list in { R.unions, R.parts } do
			for _, e in list do
				if e.rig == key then
					holder = string.match(e.name, "^(%w+)%.")
				end
			end
		end
		local model = one(holder)
		local attr = if model ~= nil then model.__attr else {}
		local ax = dir(r.axis)
		okAttrs = okAttrs and model ~= nil and nearV(attr[ATTR.RigAxis], ax.x, ax.y, ax.z)
		if r.point ~= nil then
			local p = point(r.point)
			okAttrs = okAttrs and nearV(attr[ATTR.RigPoint], p.x, p.y, p.z)
		end
		if r.kind == "hinge" then
			okAttrs = okAttrs and attr[ATTR.RigOpenDeg] == -r.openDeg
		elseif r.kind == "swivel" then
			okAttrs = okAttrs and attr[ATTR.RigRangeDeg] == -r.rangeDeg
		else
			okAttrs = okAttrs and attr[ATTR.RigTravel] == r.travel
		end
	end
end
check(rigs == 10 and okAttrs, "(e) the 10 rigs' attributes: the recipe's through SkyCarModel and the sign rule")

local frame, okFrame = SkyCar.frame(), true
for _, u in R.unions do
	for _, p in u.prims do
		local want, got = point(p.pos), frame * Vector3.new(p.pos[1], p.pos[2], p.pos[3])
		okFrame = okFrame and nearV(got, want.x, want.y, want.z)
	end
end
check(okFrame, "(f) SkyCar.frame() maps every primitive's point as SkyCarModel.fromRecipe does")
