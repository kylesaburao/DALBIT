--!strict
-- Simulate GeometryService for the residence bundles. Run via residence93_form.
-- Union bounds include every operand in the first frame. Subtract keeps the
-- envelope of the stock (recesses and holes). This fixture records operands
-- to test footprints and openings, and cannot assert Studio triangulation.
local Mock = require("../../context/tests/seoul_mock")
local types = Mock.load("return { cf=CFrame, v=Vector3 }", "geometry", {})
type Native = typeof(require("../Build/ResidenceNative"))
type Form = typeof(require("../Build/Residence93Form"))
export type Operation = { stock: BasePart, others: { BasePart }, subtract: boolean, output: BasePart }

local function solid(cf: CFrame, size: Vector3)
	local result = Mock.new("UnionOperation")
	result.CFrame, result.Size = cf, size
	-- Raw operation bounds only. Later CFrame and Size assignments do not move these mock extents.
	result.ExtentsCFrame, result.ExtentsSize = cf, size
	result.Clone = function()
		return solid(result.CFrame, result.Size)
	end
	return result
end

local function merge(first: BasePart, others: { BasePart }): BasePart
	local lo, hi = first.Size * -0.5, first.Size / 2
	for _, other in others do
		local rel = first.CFrame:ToObjectSpace(other.CFrame)
		local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
		local d = other.Size / 2
		local extent = types.v.new(
			math.abs(r.X) * d.X + math.abs(u.X) * d.Y + math.abs(l.X) * d.Z,
			math.abs(r.Y) * d.X + math.abs(u.Y) * d.Y + math.abs(l.Y) * d.Z,
			math.abs(r.Z) * d.X + math.abs(u.Z) * d.Y + math.abs(l.Z) * d.Z
		)
		local a, b = rel.Position - extent, rel.Position + extent
		lo = types.v.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z))
		hi = types.v.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z))
	end
	-- Studio can carry a decorative blank's collision flag into the union.
	local result = solid(first.CFrame * types.cf.new((lo + hi) / 2), hi - lo)
	result.CanCollide = first.CanCollide
	return result
end

local function load(src: string, native: Native): (Form, { Operation }, typeof(Mock.new("GeometryService")))
	local history: { Operation } = {}
	local server = Mock.new("GeometryService")
	local function step(first: BasePart, others: { BasePart }, subtract: boolean): { BasePart }
		assert(not first:IsDescendantOf(Mock.game), "live blank")
		for _, other in others do
			assert(not other:IsDescendantOf(Mock.game), "live tool")
		end
		local result = if subtract then solid(first.CFrame, first.Size) else merge(first, others)
		table.insert(history, { stock = first, others = others, subtract = subtract, output = result })
		return { result }
	end
	server.UnionAsync = function(_, first, others, options)
		assert(options.SplitApart == false, "stock split")
		return step(first, others, false)
	end
	rawset(server, "SubtractAsync", function(_, first, others, options)
		assert(options.SplitApart == false, "cut split")
		return step(first, others, true)
	end)
	server.Parent = Mock.game
	local form = Mock.load(src, "Residence93Form", { ResidenceNative = native })
	server.Parent = nil
	return form, history, server
end
return table.freeze({ load = load })
