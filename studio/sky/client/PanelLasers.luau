--!strict
-- The STAFF panel's LASERS category (README section 15; brief 51 items 53 and 82; brief 54 items 2, 7, 10 and 12): its
-- pane holds the VENUE chips (PanelLights.venues: the show venues, opening on the one stood in, else the first), then
-- three action pills, FAN, GROUP and VENUE (ReplicatedStorage.DalbitClub's ClubLightsNames.Laser: LEVELS in order, each
-- showing its Label), in a flow (PanelControls). A press asks for ("Lasers", "<venue id> <level>", VenueCrowdRules.value)
-- on the chosen venue; the server hands it to the club's ClubLights.laser with that venue, which stamps LaserLevel and
-- LaserAt on its Configuration, and the laser engine (LaserForce) forces a shape at that level from the next downbeat.
-- The pills stay at rest. The rail reads the chosen venue's last forced level (LaserLevel's label) while it lasts, else
-- AUTO (ClubLightsNames.Label's): PanelLayout.laserState over the press's LaserAt. A force's end is the song's beat,
-- which the panel doesn't read, so "while it lasts" is the press's pending window (the Panel's PendingSeconds), with a
-- wake at its end. A press's outline pends (ui.pending, one for the pane; brief 49) until LaserAt changes on the chosen
-- venue's Configuration (PanelVenues' waitOn); every press stamps it again, so every press pends.
--   PanelLasers.labels(club) -> { string }   the actions' labels, in Laser.LEVELS' order
--   PanelLasers.new(ui, page, club, changed) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; club: PanelLights.club's; changed: the panel's refresh,
--     called when each Configuration arrives, when its LaserAt changes and when the forced level's window ends
--     (PanelVenues' connections and the wake in ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLasers. Mirror of studio/sky/client/PanelLasers.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")
local PanelLights = require("./PanelLights")
local VenueCrowdRules = require("./VenueCrowdRules")

local PanelLasers = {}

function PanelLasers.labels(club: PanelLights.Club): { string }
	local laser = club.names.Laser
	local labels: { string } = {}
	for _, level in laser.LEVELS do
		table.insert(labels, laser.Label[level])
	end
	return labels
end

function PanelLasers.new(ui: PanelUi.Ui, page: Frame, club: PanelLights.Club, changed: () -> ()): PanelUi.Section
	local names = club.names
	local laser, AT, LEVEL = names.Laser, names.Attr.LaserAt, names.Attr.LaserLevel
	local auto = names.Label[names.Kind.Auto]
	local window = ui.values.PendingSeconds
	local venues, opened = PanelLights.venues(ui, page, club, PanelUi.WORDS.Lasers, changed)
	local box = PanelControls.group(ui, page)
	local chips: { PanelUi.Chip }
	chips = PanelControls.chips(ui, box, PanelLasers.labels(club), PanelControls.Kind.Action, function(index: number)
		local wait = venues.waitOn(AT)
		if wait ~= nil then
			ui.pending.chip(box, chips[index], wait)
		end
		ui.ask(N.Request.Lasers, VenueCrowdRules.value(venues.chosen(), laser.LEVELS[index]))
	end)

	local wake: thread? = nil -- the refresh when a press's window ends
	local function stopWake()
		if wake ~= nil then
			task.cancel(wake)
			wake = nil
		end
	end
	local function pressed()
		stopWake()
		wake = task.delay(window, function()
			wake = nil
			changed()
		end)
		changed()
	end
	ui.scope:add(stopWake)
	venues.watch({ AT }, pressed)

	local function railState(): string
		return PanelLayout.laserState(
			venues.attr(LEVEL),
			venues.attr(AT),
			workspace:GetServerTimeNow(),
			window,
			laser.Label,
			auto
		)
	end
	-- nothing to refresh: the pending outline is the panel's sweep, which runs before every category's refresh
	return {
		refresh = function() end,
		rail = railState,
		opened = opened,
	}
end

return table.freeze(PanelLasers)
