--!strict
-- The STAFF panel's LIGHTS section (README section 15; b4 features design section 1; brief 36 answer 12: the spec
-- doesn't draw it, so it is drawn with the spec's components): ECLIPSE's LIGHTS cues, a card-footer action per kind of
-- ReplicatedStorage.DalbitClub's ClubLightsNames (KINDS, in its order, each showing its Label: BLACKOUT DROP, STROBE
-- BURST, LASER SWEEP, FOG BLAST, AUTO, CONFETTI), two to a row in an equal grid (ui.actions, as TELEPORT: the longer
-- labels don't fit a third of the row). An action asks for ("Lights", its kind); the server hands it to the club's
-- ClubLights.request. It works on event nights too (no lock). The cue running (ReplicatedStorage.ClubLife's Kind and
-- Until, ClubLightsNames.Attr; LightsRow.lit) is lit, else AUTO, and the heading names it on the right; CONFETTI, a
-- burst, is never lit. It follows the state, never the tap.
--   PanelLights.club(folder) -> Club   the club's names this row reads, required from ReplicatedStorage.DalbitClub
--     (ClubLightsNames and ClubClientNames, found by SkyNames.Other's names and typed from their fixed places)
--   PanelLights.labels(club) -> { string }   the actions' labels, in KINDS' order
--   PanelLights.new(ui, parent, club, changed) -> PanelUi.Section
--     ui: PanelUi's kit; parent: the panel's list; club: PanelLights.club's; changed: the panel's refresh, called when
--     ClubLife arrives, when its Kind or Until changes and at the running cue's end (its connections and its wake in
--     ui.scope).
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLights. Mirror of studio/sky/client/PanelLights.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local LightsRow = require("./LightsRow")

type ClubLightsNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubClientNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubClientNames))

export type Club = { names: ClubLightsNamesApi, life: string }

local PanelLights = {}

function PanelLights.club(folder: Instance): Club
	local names = require(folder:WaitForChild(N.Other.ClubLightsNames)) :: ClubLightsNamesApi
	local client = require(folder:WaitForChild(N.Other.ClubClientNames)) :: ClubClientNamesApi
	return { names = names, life = client.Inst.ClubLife }
end

function PanelLights.labels(club: Club): { string }
	local labels: { string } = {}
	for _, kind in club.names.KINDS do
		table.insert(labels, club.names.Label[kind])
	end
	return labels
end

function PanelLights.new(ui: PanelUi.Ui, parent: Instance, club: Club, changed: () -> ()): PanelUi.Section
	local names = club.names
	local A, AUTO = names.Attr, names.Kind.Auto
	local box = ui.section(parent)
	local now = ui.row(box, PanelUi.WORDS.Lights)
	local chips = ui.actions(box, PanelLights.labels(club), function(index: number)
		ui.ask(N.Request.Lights, names.KINDS[index])
	end)

	local life: Instance? = nil -- ReplicatedStorage.ClubLife, once it is here
	local wake: thread? = nil -- the refresh at the running cue's end
	local function stopWake()
		if wake ~= nil then
			task.cancel(wake)
			wake = nil
		end
	end
	local function read(): (string, number?)
		local kind = if life ~= nil then life:GetAttribute(A.Kind) else nil
		local untilAt = if life ~= nil then life:GetAttribute(A.Until) else nil
		return LightsRow.lit(kind, untilAt, workspace:GetServerTimeNow(), AUTO)
	end
	local function cueChanged()
		stopWake()
		local _, left = read()
		if left ~= nil then
			wake = task.delay(left, function()
				wake = nil
				changed()
			end)
		end
		changed()
	end
	ui.scope:add(stopWake)
	local finder = task.spawn(function()
		local found = ReplicatedStorage:WaitForChild(club.life)
		life = found
		ui.scope:add(found:GetAttributeChangedSignal(A.Kind):Connect(cueChanged))
		ui.scope:add(found:GetAttributeChangedSignal(A.Until):Connect(cueChanged))
		cueChanged()
	end)
	ui.scope:add(function() -- a wait for ClubLife still under way ends with the panel (a finished one: no-op)
		task.cancel(finder)
	end)

	local function refresh()
		local lit = read()
		local State = ui.names.State
		for i, kind in names.KINDS do
			ui.hudChips.state(chips[i], if kind == lit then State.Lit else State.Rest, ui.fade)
		end
		local label: string? = names.Label[lit]
		ui.state(now, if label ~= nil then label else "", false)
	end
	return { refresh = refresh }
end

return table.freeze(PanelLights)
