--!strict
-- The STAFF panel's LASERS section (README section 15; brief 51 items 53 and 82): one row of three card-footer actions,
-- FAN, GROUP and VENUE (ReplicatedStorage.DalbitClub's ClubLightsNames.Laser: LEVELS in order, each showing its Label),
-- in equal cells across the content width (ui.strip). A press asks for ("Lasers", its level); the server hands it to
-- the club's ClubLights.laser with the venue the player stands in, which stamps LaserLevel and LaserAt on that venue's
-- Configuration, and the laser engine (LaserForce) forces a shape at that level from the next downbeat. The actions stay
-- at rest and the heading shows no state: when a force starts and ends is the song's beat, which the panel doesn't read.
-- A press's outline pends (ui.pending, one for the row; brief 49) until LaserAt changes on the Configuration of the venue
-- the press acts on (PanelVenues' waitOn, the server's rule); every press stamps it again, so every press pends.
--   PanelLasers.labels(club) -> { string }   the actions' labels, in Laser.LEVELS' order
--   PanelLasers.new(ui, parent, club, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; club: PanelLights.club's; changed: the panel's refresh, called when
--     each Configuration arrives and when its LaserAt changes (PanelVenues' connections in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLasers. Mirror of studio/sky/client/PanelLasers.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLights = require("./PanelLights")
local PanelVenues = require("./PanelVenues")

local PanelLasers = {}

function PanelLasers.labels(club: PanelLights.Club): { string }
	local laser = club.names.Laser
	local labels: { string } = {}
	for _, level in laser.LEVELS do
		table.insert(labels, laser.Label[level])
	end
	return labels
end

function PanelLasers.new(ui: PanelUi.Ui, parent: Instance, club: PanelLights.Club, changed: () -> ()): PanelUi.Section
	local laser, AT = club.names.Laser, club.names.Attr.LaserAt
	local box = ui.section(parent)
	ui.row(box, PanelUi.WORDS.Lasers)
	local venues = PanelVenues.new(ui, club, string.upper(PanelUi.WORDS.Lasers))
	local chips: { PanelUi.Chip }
	chips = ui.strip(box, PanelLasers.labels(club), function(index: number)
		local wait = venues.waitOn(AT)
		if wait ~= nil then
			ui.pending.chip(box, chips[index], wait)
		end
		ui.ask(N.Request.Lasers, laser.LEVELS[index])
	end)
	venues.watch({ AT }, changed)
	-- nothing to show: the pending outline is the panel's sweep, which runs before every section's refresh
	return { refresh = function() end }
end

return table.freeze(PanelLasers)
