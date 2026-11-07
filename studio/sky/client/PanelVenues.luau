--!strict
-- The STAFF panel's show-venue Configurations (README section 15; brief 54 item 2), the runtime the LIGHTS and LASERS
-- categories share, and the owner of the venue their VENUE chips chose: each venue's Configuration (ClubLife and the
-- stadium's; PanelLights.Club's lives) as it arrives, the refresh when one arrives or one of the category's attributes
-- changes on it, the chosen venue (its presses act on it: the request carries its id), the venue the local player
-- stands in, found as the server finds it (the local root part's position, VenueAt.find over Kit.ShowVenues with
-- VenuePlans.find), where a pane opens, and a press's wait on the chosen venue's Configuration (LightsRow.target and
-- LightsRow.read), so another venue's change leaves it. A venue that names no Configuration waits on nothing, with a
-- warning once per venue; a venue plan that can't be read warns once and counts as not there, as on the server.
--   PanelVenues.new(ui, finder, row, first) -> Venues
--     ui: PanelUi's kit (the waits and connections in ui.scope); finder: what finds a venue (PanelLights.Club carries
--     it); row: the category's name, for the warnings; first: the venue chosen until a chip chooses another.
--   venues.watch(attrs, changed)       waits for every Configuration; calls changed when each arrives and when one of
--                                       attrs changes on it. Called once, after the category has made what changed reads
--   venues.lives: { Instance }         each Configuration once it is here, in arrival order
--   venues.here() -> string?           the show venue the local player stands in (nil outside every one)
--   venues.choose(id), venues.chosen() -> string   the chosen venue (one of Kit.ShowVenues' ids)
--   venues.attr(attr) -> unknown       attr on the chosen venue's Configuration (nil while it isn't here)
--   venues.waitOn(attr) -> (() -> string)?   a press's wait on attr (PendingRules.token of its value) on the chosen
--                                       venue's Configuration; nil, warned once, where the venue names none
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelVenues. Mirror of studio/sky/client/PanelVenues.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PanelUi = require("./PanelUi")
local LightsRow = require("./LightsRow")
local PendingRules = require("./PendingRules")
local Kit = require("../DalbitShared/Kit")

type VenueAtApi = typeof(require(ReplicatedStorage.DalbitClub.VenueAt))
type VenuePlansApi = typeof(require(ReplicatedStorage.DalbitClub.VenuePlans))

-- every venue's Configuration's name; VenueAt, VenuePlans, ClubLife's name (the Configuration with no venue) and the
-- root part's name and class
export type Finder = {
	lives: { string },
	venueAt: VenueAtApi,
	plans: VenuePlansApi,
	default: string,
	rootPart: string,
	basePart: string,
}
export type Venues = {
	watch: (attrs: { string }, changed: () -> ()) -> (),
	lives: { Instance },
	here: () -> string?,
	choose: (id: string) -> (),
	chosen: () -> string,
	attr: (attr: string) -> unknown,
	waitOn: (attr: string) -> (() -> string)?,
}

local PanelVenues = {}

local WARN_PREFIX = "PanelVenues: "

-- the show venue the local player stands in, as ClubLights.venueOf finds it on the server (nil outside every plan, or
-- with no character); a plan that can't be read warns once (`warned`, the caller's own) and counts as not there
local function venueHere(finder: Finder, player: Player, warned: { [string]: boolean }, row: string): string?
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild(finder.rootPart) else nil
	if root == nil or not root:IsA(finder.basePart) then
		return nil
	end
	local at = (root :: BasePart).Position
	return finder.venueAt.find({ X = at.X, Y = at.Y, Z = at.Z }, Kit.ShowVenues, finder.plans.find, function(id, why)
		if warned[id] == nil then
			warned[id] = true
			warn(
				WARN_PREFIX
					.. id
					.. "'s plan isn't readable ("
					.. tostring(why)
					.. "); the "
					.. row
					.. " pane counts it as outside every venue and opens on its first chip"
			)
		end
	end)
end

function PanelVenues.new(ui: PanelUi.Ui, finder: Finder, row: string, first: string): Venues
	local player = Players.LocalPlayer
	local chosen = first -- the venue the VENUE chips chose
	local lives: { Instance } = {}
	local byName: { [string]: Instance } = {} -- the same, by name
	local planWarned: { [string]: boolean } = {} -- the venues whose plan couldn't be read, warned once each
	local configWarned: { [string]: boolean } = {} -- the venues found with no Configuration, warned once each
	-- an attribute of a Configuration by name, nil while it isn't here
	local function attrOf(config: string, attr: string): unknown
		local life: Instance? = byName[config]
		return if life ~= nil then life:GetAttribute(attr) else nil
	end
	-- the chosen venue's Configuration's name; nil, warned once, where it names none
	local function target(): string?
		local name = LightsRow.target(chosen, finder.default, function(id: string): string?
			return finder.venueAt.configFor(Kit.ShowVenues, id, finder.default)
		end)
		if name == nil and configWarned[chosen] == nil then
			configWarned[chosen] = true
			warn(WARN_PREFIX .. "no show venue " .. chosen .. "; a " .. row .. " press there starts no pending outline")
		end
		return name
	end
	local function waitOn(attr: string): (() -> string)?
		local name = target()
		return if name ~= nil then LightsRow.read(name, attr, attrOf, PendingRules.token) else nil
	end
	local function watch(attrs: { string }, changed: () -> ())
		for _, name in finder.lives do
			ui.spawn(function()
				local found = ReplicatedStorage:WaitForChild(name)
				table.insert(lives, found)
				byName[name] = found
				for _, attr in attrs do
					ui.scope:add(found:GetAttributeChangedSignal(attr):Connect(changed))
				end
				changed()
			end)
		end
	end
	return {
		watch = watch,
		lives = lives,
		here = function(): string?
			return venueHere(finder, player, planWarned, row)
		end,
		choose = function(id: string)
			chosen = id
		end,
		chosen = function(): string
			return chosen
		end,
		attr = function(attr: string): unknown
			local name = target()
			return if name ~= nil then attrOf(name, attr) else nil
		end,
		waitOn = waitOn,
	}
end

return table.freeze(PanelVenues)
