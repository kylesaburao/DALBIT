--!strict
-- Edit-only construction under an isolated staging root. The caller places
-- that root with Build.onFrame once the whole residence is assembled.
local Kit = require("../Kit")
local Frame = require("./ResidenceFrame")
local Core = require("./ResidenceCore")
local Steps = require("./ResidenceSteps")

local function build(parent: Instance): Folder
	local residence = Instance.new("Folder")
	residence.Name = "Residence"
	Frame.build(Kit.folder(residence, "Frame"))
	Core.build(Kit.folder(residence, "Core"))
	Steps.build(Kit.folder(residence, "Steps"))
	residence.Parent = parent
	return residence
end

return table.freeze({ build = build })
