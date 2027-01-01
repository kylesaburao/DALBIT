--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence93_water.luau kit studio/services/ReplicatedStorage/DalbitShared/Residence93Effects.luau
-- The water tag is shared by the east garden, west water feature,
-- pools and private baths. A cylinder's vertical dimension is X.
local source, effects = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Kit = Mock.kit(source)
local Names = require("../Residence93Names")
local Scope = require("../Scope")
local Effects = Mock.load(effects, "Residence93Effects", {
	Kit = Kit,
	Scope = Scope,
	Residence93Names = Names,
	Residence93Rules = require("../Residence93Rules"),
})
local axes =
	Mock.load("return {cf=CFrame.new, turn=CFrame.Angles, v=Vector3.new, cylinder=Enum.PartType.Cylinder}", "Axes", {})
local function check(class: string, round: boolean, steam: boolean)
	local surface = Mock.new(class)
	surface.CFrame = axes.cf(1.5, 4, -2) * axes.turn(0, 0, if round then math.pi / 2 else 0)
	surface.Size = if round then axes.v(0.02, 4, 4) else axes.v(20, 0.06, 6)
	if round then
		surface.Shape = axes.cylinder
	end
	surface.Reflectance = Kit.Palette.Water.Reflectance
	surface.Transparency = Kit.Palette.Glass.Transparency
	surface:SetAttribute(Names.Attr.Steam, steam)
	local frame, size, gloss, alpha = surface.CFrame, surface.Size, surface.Reflectance, surface.Transparency
	local scope = Scope.new()
	local ticks, steamers = 0, 0
	Effects.water(surface, scope, function(_, part: BasePart, near: (boolean) -> (), step: ((number) -> ())?)
		assert(part == surface, "tag owner")
		near(true)
		if step ~= nil then
			local changed = false
			for n = 0, 64 do
				step(n * Kit.Motion.RipplePeriod / 16)
				assert(part.CFrame == frame and part.Size == size and part.Transparency == alpha, "fixed water line")
				assert(math.abs(part.Reflectance - gloss) < gloss / 10, "subtle response")
				changed = changed or part.Reflectance ~= gloss
			end
			assert(changed, "light varies")
			near(false)
			assert(part.Reflectance == gloss, "sleep restores finish")
			near(true)
			step(1)
			ticks += 1
		else
			local mist = surface:GetChildren()[1]
			assert(mist:IsA("ParticleEmitter") and mist.Enabled, "steam enabled")
			assert(
				tostring(mist.EmissionDirection) == (if round then "Enum.NormalId.Right" else "Enum.NormalId.Top"),
				"steam follows surface normal"
			)
			steamers += 1
		end
	end)
	assert(ticks == 1 and steamers == (if steam then 1 else 0), "one reflection callback and optional steam")
	scope:clean()
	assert(
		surface.Reflectance == gloss and surface.CFrame == frame and #surface:GetChildren() == 0,
		"no residual motion or mist"
	)
end
check("Part", true, false)
check("Part", false, false)
check("Part", false, true)
check("UnionOperation", false, true)
check("UnionOperation", true, true)
print("PASS residence93 fixed cylinder, union and pool waterlines, restrained reflection, steam and cleanup")
