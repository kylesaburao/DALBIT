--!strict
-- The sky car's mass maths (brief 69 item 92's note; docs/detail-notes/68/runtime.md "The cars"): the one density that
-- gives the collision hull a whole mass, which SkyCarBuild.assemble writes to every hull part. Pure Luau with no Roblox
-- API: the volumes come in as numbers.
--   SkyCarMass.density(mass, volumes) -> (number, boolean)
--       mass / the volumes' sum (studs cubed), and whether that density lies in the engine's range for a
--       PhysicalProperties density (Range.Min to Range.Max); errors when the sum is not positive or mass is not
--   SkyCarMass.Range   { Min, Max }: the engine's density limits, which it clamps any density to
-- Test: tests/skycar_mass.luau. ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarMass. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarMass.luau.
local MODULE = "SkyCarMass"

local SkyCarMass = {}
-- the engine's limits on PhysicalProperties' density (Roblox's own, not a game value)
SkyCarMass.Range = table.freeze({ Min = 0.0001, Max = 100 })

function SkyCarMass.density(mass: number, volumes: { number }): (number, boolean)
	local sum = 0
	for _, v in volumes do
		sum += v
	end
	if not (sum > 0) or not (mass > 0) then
		error(MODULE .. ": no density for mass " .. tostring(mass) .. " over volume " .. tostring(sum))
	end
	local d = mass / sum
	return d, d >= SkyCarMass.Range.Min and d <= SkyCarMass.Range.Max
end

return table.freeze(SkyCarMass)
