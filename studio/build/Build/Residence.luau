--!strict
-- Edit-only construction under an isolated staging root. The caller places
-- that root with Build.onFrame once the whole residence is assembled.
local Kit = require("../Kit")
local Frame = require("./ResidenceFrame")
local Core = require("./ResidenceCore")
local Steps = require("./ResidenceSteps")
local Shell = require("./ResidenceShell")
local Art = require("./ResidenceArt")
local Private = require("./ResidencePrivate")
local Ensuite = require("./ResidenceEnsuite")
local Social = require("./ResidenceSocial")
local Services = require("./ResidenceServices")
local Lifts = require("./ResidenceLifts")
local Detail = require("./ResidenceDetail")
local Doors = require("./ResidenceDoors")
local Joinery = require("./ResidenceJoinery")
local Facade = require("./ResidenceFacade")

local function build(parent: Instance): Folder
	local residence = Instance.new("Folder")
	residence.Name = Kit.Residence.Root
	Frame.build(Kit.folder(residence, "Frame"))
	Core.build(Kit.folder(residence, Kit.Residence.Core))
	Steps.build(Kit.folder(residence, "Steps"))
	Shell.build(Kit.folder(residence, "Shell"))
	Art.build(Kit.folder(residence, "Art"))
	local private = Kit.folder(residence, "Private")
	Private.build(private)
	Ensuite.build(Kit.folder(private, "Ensuite"))
	Social.build(Kit.folder(residence, "Social"))
	Services.build(Kit.folder(residence, "Services"))
	Lifts.build(Kit.folder(residence, Kit.Residence.Lifts))
	Detail.build(Kit.folder(residence, "Detail"))
	Doors.build(Kit.folder(residence, "Doors"))
	Joinery.build(Kit.folder(residence, "Joinery"))
	Facade.build(Kit.folder(residence, "Facade"))
	residence.Parent = parent
	return residence
end

return table.freeze({ build = build })
