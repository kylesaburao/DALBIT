--!strict
-- Edit-only construction under an isolated staging root. The caller places
-- that root with Build.onFrame once the whole residence is assembled.
local Kit = require("../Kit")
local Frame = require("./ResidenceFrame")
local Core = require("./ResidenceCore")
local Steps = require("./ResidenceSteps")
local Shell = require("./ResidenceShell")
local Skin = require("./ResidenceShellSkin")
local Art = require("./ResidenceArt")
local Services = require("./ResidenceServices")
local Utility = require("./ResidenceUtility")
local Ceilings = require("./ResidenceCeilings")
local Lights = require("./ResidenceLights")
local Gallery = require("./ResidenceGallery")
local Print = require("./ResidenceGalleryPlan")
local Facade = require("./ResidenceFacade")
local Survey = require("./Residence93FitoutSurvey")
local Fitout = require("./Residence93Fitout")
local NAME = Survey.names

local function build(parent: Instance): Folder
	local residence = Instance.new("Folder")
	residence.Name = Kit.Residence.Root
	Frame.build93(Kit.folder(residence, NAME.frame))
	Core.build(Kit.folder(residence, NAME.core))
	Steps.build(Kit.folder(residence, NAME.steps))
	local shell = Kit.folder(residence, NAME.shell)
	Skin.build93(shell)
	Shell.facade(shell)
	Art.hall(Kit.folder(residence, NAME.art))
	Services.hoist(Kit.folder(residence, NAME.services))
	local detail = Kit.folder(residence, NAME.detail)
	Utility.hoist(Kit.folder(detail, NAME.services))
	Ceilings.hall(Kit.folder(detail, NAME.ceilings))
	Lights.hall(Kit.folder(detail, NAME.lighting))
	local gallery = Kit.folder(detail, NAME.gallery)
	for _, bay in Print.bays do
		if Survey.prints[bay.name] then
			Gallery.single(gallery, bay)
		end
	end
	Facade.build(Kit.folder(residence, NAME.facade))
	Fitout.build(residence)
	require("./Residence93Exhibition").build(residence)
	require("./Residence93HallArt").fit(residence)
	require("./Residence93ShoeBench").build(residence)
	require("./Residence93Receiving").build(residence)
	require("./Residence93Craft").build(residence)
	require("./Residence93SeatKeys").build(residence)
	require("./Residence93DoorMarkers").build(residence)
	require("./Residence93NightLights").build(residence)
	require("./Residence93Service").build(residence)
	residence.Parent = parent
	return residence
end

return table.freeze({ build = build })
