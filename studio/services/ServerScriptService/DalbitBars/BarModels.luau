-- The champagne tower's models (phase 6b2, decisions 34, 40, 73; Kit.Bars.Coupe and Kit.Bars.Tower): the coupe, in the
-- tower and in the hand, and the tower of coupes on its tray. Server parts, anchored, no collisions (decor), no shadow.
--
--   BarModels.coupe(parent, name, x, y, z) -> Model   a coupe standing on construction point (x, y, z) (Kit.world's; the
--                                                     tower carries its own onto the frame, a held one is pivoted to
--                                                     the hand): a round foot, a slim stem, the
--                                                     wide shallow bowl of house glass, the champagne in it (opaque, a
--                                                     wall in from the glass, from the bowl's floor to Fill of its depth);
--                                                     its PrimaryPart the stem, its WorldPivot the foot's centre
--   BarModels.height() -> number                      a coupe's height
--   BarModels.tower(parent, x, y, z) -> Model         the tower on plate (x, y, z) (a table's top) on the Building: built
--                                                     in construction space and set on the building frame
--                                                     (BuildingFrame.setModel in Kit.Building): the black club tray with
--                                                     its brass rim, and on it BarRules.tower's coupes, Coupe_1 the top
--                                                     one, in that order (a pour takes them from the top), and in the
--                                                     tray the POUR prompt's Attachment (Kit.Bars.Tower.Prompt's
--                                                     PointName) its Height over the top coupe's rim
-- ModuleScript at ServerScriptService.DalbitBars.BarModels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local BuildingFrame = require(ReplicatedStorage.DalbitShared.BuildingFrame)
local FoodModels = require(ReplicatedStorage:WaitForChild("DalbitFood"):WaitForChild("FoodModels"))
local BarRules = require(script.Parent:WaitForChild("BarRules"))

local BarModels = {}

local C, TW = Kit.Bars.Coupe, Kit.Bars.Tower
local PROP = { decor = true, CastShadow = false }

local function finish(name: string)
	return FoodModels.resolve(C.Finish[name])
end

function BarModels.height(): number
	return C.FootH + C.StemH + C.BowlH
end

function BarModels.coupe(parent: Instance, name: string, x: number, y: number, z: number): Model
	local m = Instance.new("Model")
	m.Name = name
	local glass = finish("Glass")
	local zs, zb = z + C.FootH, z + C.FootH + C.StemH
	Kit.cylinder(m, "CoupeFoot", x, y, z, zs, C.FootR, glass, PROP)
	local stem = Kit.cylinder(m, "CoupeStem", x, y, zs, zb, C.StemR, glass, PROP)
	Kit.cylinder(m, "CoupeBowl", x, y, zb, zb + C.BowlH, C.BowlR, glass, PROP)
	-- the champagne: off the bowl's floor and in from its wall by Wall, so no face is the glass's
	Kit.cylinder(m, "Champagne", x, y, zb + C.Wall, zb + C.BowlH * C.Fill, C.BowlR - C.Wall, finish("Champagne"), PROP)
	m.PrimaryPart = stem
	m.WorldPivot = CFrame.new(Kit.world(x, y, z))
	m.Parent = parent
	return m
end

function BarModels.tower(parent: Instance, x: number, y: number, z: number): Model
	local m = Instance.new("Model")
	m.Name = "ChampagneTower"
	local L = BarRules.tower(C, TW.Tiers, TW.Gap)
	local t = TW.Tray
	local r = L.trayR + t.Margin
	-- the rim under the black top, a rim wider and a little lower, so their faces never meet
	Kit.cylinder(m, "TrayRim", x, y, z, z + t.T, r + t.Rim, finish("Rim"), PROP)
	local top = Kit.cylinder(m, "Tray", x, y, z + t.Rim, z + t.T + t.Rim, r, finish("Tray"), PROP)
	local zc = z + t.T + t.Rim
	for i, c in L.coupes do
		BarModels.coupe(m, "Coupe_" .. i, x + c.x, y + c.y, zc + c.z)
	end
	local point = Instance.new("Attachment")
	point.Name = TW.Prompt.PointName
	point.Parent = top
	point.WorldCFrame = CFrame.new(Kit.world(x, y, zc + L.height + TW.Prompt.Height))
	m.PrimaryPart = top
	m.WorldPivot = CFrame.new(Kit.world(x, y, z))
	BuildingFrame.setModel(Kit.Building, Kit.Y0, m)
	m.Parent = parent
	return m
end

return BarModels
