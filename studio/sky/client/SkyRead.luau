--!strict
-- ReplicatedStorage.SkySync as a table (phase 5d): a Configuration's attributes, and its child Configurations under
-- their names, all the way down; the inverse of how ServerScriptService.DalbitSky.Sky publishes Kit.Atmosphere and
-- the context's sky values. A list was published with its entries named by their index, so it reads back keyed
-- by those names ("1", "2", ...). Used by every sky client (SkyCycle, CityLights, Weather, DayNight).
-- ModuleScript at ReplicatedStorage.DalbitSky.SkyRead. Mirror of studio/sky/client/SkyRead.luau in the project folder.
local function read(config: Instance): { [string]: any }
	local t: { [string]: any } = config:GetAttributes()
	for _, child in config:GetChildren() do
		if child:IsA("Configuration") then
			t[child.Name] = read(child)
		end
	end
	return t
end

return read
