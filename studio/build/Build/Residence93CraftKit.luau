--!strict
-- Edit-only fittings on retained hosts. Read positions through hosts.cf so
-- fresh and installed parts both supply construction coordinates. Dimensions
-- and local X/Y/Z offsets are metres. Stock uses Form's width/depth/height
-- order and cannot intercept the player's movement, actions or light.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local Survey = require("./Residence93FitoutSurvey")
local M = N.MetresPerStud
local DECOR: N.Options = table.freeze({ decor = true, CastShadow = false })

export type Hosts = {
	root: Instance,
	fitout: Instance,
	cf: (BasePart) -> CFrame,
}

local function hosts(root: Instance, frame: CFrame?): Hosts
	local function cf(part: BasePart): CFrame
		assert(part:IsDescendantOf(root), "Residence93Craft: foreign host " .. part.Name)
		return if frame ~= nil then frame:ToObjectSpace(part.CFrame) else part.CFrame
	end
	return table.freeze({ root = root, fitout = Survey.one(root, Survey.names.group), cf = cf })
end

local function part(parent: Instance, name: string): BasePart
	local host = Survey.one(parent, name)
	assert(host:IsA("BasePart"), "Residence93Craft: expected part " .. name)
	return host
end

local function parts(parent: Instance, name: string): { BasePart }
	local found: { BasePart } = {}
	for _, child in parent:GetChildren() do
		if child.Name == name then
			assert(child:IsA("BasePart"), "Residence93Craft: expected part " .. name)
			table.insert(found, child)
		end
	end
	assert(#found > 0, "Residence93Craft: missing " .. parent.Name .. "." .. name)
	return found
end

local function offset(cf: CFrame, x: number, y: number, z: number): CFrame
	return cf * CFrame.new(x / M, y / M, z / M)
end

-- A cut profile keeps the local origin it had when the solid was made.
local function stamp(parent: Instance, die: BasePart, frame: CFrame, finish: N.Finish): BasePart
	assert(die:IsA("UnionOperation"), "Residence93Craft: missing die " .. die.Name)
	local piece = die:Clone()
	piece.Name = die.Name
	piece.CFrame = frame * die.CFrame
	N.Kit.finish(piece, finish, DECOR)
	piece.UsePartColor = true
	piece.CanQuery = false
	piece.Parent = parent
	return piece
end

local function solid(
	parent: Instance,
	name: string,
	cf: CFrame,
	width: number,
	depth: number,
	height: number,
	radius: number,
	finish: N.Finish
): BasePart
	local stock = Form.place(parent, name, cf, width, depth, height, radius, finish, DECOR)
	stock.CanQuery = false
	return stock
end

local function rim(
	parent: Instance,
	name: string,
	cf: CFrame,
	width: number,
	depth: number,
	height: number,
	radius: number,
	wall: number,
	finish: N.Finish
): BasePart
	local stock = Form.rimAt(parent, name, cf, width, depth, height, radius, wall, finish, DECOR)
	stock.CanQuery = false
	return stock
end

return table.freeze({
	DECOR = DECOR,
	hosts = hosts,
	one = Survey.one,
	part = part,
	parts = parts,
	offset = offset,
	stamp = stamp,
	solid = solid,
	rim = rim,
})
