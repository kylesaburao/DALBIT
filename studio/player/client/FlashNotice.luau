--!strict
-- The flashing-lights notice on each client (brief 46 item 61; README section 30; Kit.Settings.FlashNotice), thin glue
-- over FlashNoticeRules: on each change of the LocalPlayer's venue (DanceHudNames.Attr.VenueHere, venue-to-venue changes
-- included) it asks the rule and sends the notice to the MOON toast, which reports once whether it counted as seen
-- (toast.notice). Counted, it marks the venue's hidden flag through the settings' remote, there and then; a notice still
-- queued has marked nothing. Not counted, it warns once per venue, the venue stays unmarked and it asks again at once.
-- While a notice is out (queued or on screen, in view or hidden) its venue gets no second one. Before the player's
-- settings have loaded it watches them and asks once when they have. While no form fits the available space, it holds
-- unmarked and retries on the next HUD solve.
--   FlashNotice.new(deps) -> Notice
--       deps { player; folder (ReplicatedStorage.DalbitPlayer, the remote's parent); notice (Kit.Settings.FlashNotice);
--       remote, prefix (Kit.Settings.Client's Remote and Prefix); reduceMotion (Kit.House.ReduceMotion); show, fits
--       (MoonToast's toast.notice and toast.fits) }
--   notice.check()     asks the rule again; yields the first time the words are measured
--   notice.destroy()   ends its connections and its interest in a notice still out (MoonHud's, with the HUD's GUI)
-- A remote not there when a venue is marked warns: the mark holds this session and the notice may show again in a later
-- one, as after a failed save.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.FlashNotice. Mirror of studio/player/client/FlashNotice.luau in the
-- project folder.
local FlashNoticeRules = require("./FlashNoticeRules")
local DanceHudNames = require("../DalbitClub/DanceHudNames")
local Host = require("./HudHost")
local Scope = require("../DalbitShared/Scope")

local MODULE = "FlashNotice"
local REMOTE_EVENT = "RemoteEvent"

export type Values = {
	Words: string,
	TightWords: string,
	Seconds: number,
	Seen: { [string]: string },
}
export type Deps = {
	player: Player,
	folder: Instance,
	notice: Values,
	remote: string,
	prefix: string,
	reduceMotion: string,
	show: (forms: FlashNoticeRules.Forms, seconds: number, done: (counted: boolean) -> ()) -> (),
	fits: (forms: FlashNoticeRules.Forms) -> boolean,
}
export type Notice = { check: () -> (), destroy: () -> () }

local FlashNotice = {}

function FlashNotice.new(deps: Deps): Notice
	local player = deps.player
	local values = deps.notice
	local names: FlashNoticeRules.Names = { seen = values.Seen, prefix = deps.prefix, reduce = deps.reduceMotion }
	local forms: FlashNoticeRules.Forms = table.freeze({ full = values.Words, tight = values.TightWords })
	local session: { [string]: boolean } = {} -- the venues seen or with a notice out: no repeat, whatever the save does
	local held: { [string]: boolean } = {} -- the venues whose hold has warned
	local missed: { [string]: boolean } = {} -- the venues whose uncounted notice has warned
	local ended = false -- destroyed: a notice still out settles nothing
	local measuring = false -- a fits still measuring: it reads the venue anew when done, so no second ask is needed
	local scope = Scope.new()
	local loading = Scope.new() -- the watches on the settings, until they have loaded

	local function get(attribute: string): any
		return player:GetAttribute(attribute)
	end

	local function mark(venue: string)
		local remote = deps.folder:FindFirstChild(deps.remote)
		if remote == nil or not remote:IsA(REMOTE_EVENT) then
			warn(
				MODULE
					.. ": no "
					.. deps.remote
					.. " to mark "
					.. venue
					.. ": the notice may show there again next time"
			)
			return
		end
		(remote :: RemoteEvent):FireServer(values.Seen[venue], true)
	end

	-- the venue an entry would show the notice for now; nil for none
	local function due(): string?
		local here = get(DanceHudNames.Attr.VenueHere)
		local venue: string? = if type(here) == "string" then here else nil
		local r = FlashNoticeRules.read(names, get, session)
		return if FlashNoticeRules.shouldShow(venue, r.seen, r.reduceMotion, r.loaded) then venue else nil
	end

	local check: () -> ()
	local waiting = false

	-- the toast's report on a notice sent for venue
	local function settled(venue: string, counted: boolean)
		if ended then
			return
		end
		if FlashNoticeRules.settle(session, venue, counted) then
			mark(venue)
			return
		end
		if not missed[venue] then
			missed[venue] = true
			warn(MODULE .. ": unseen in " .. venue .. ": not in view long enough to count, so it shows again")
		end
		check()
	end

	function check()
		if ended or measuring then
			return
		end
		waiting = false
		if due() == nil then
			return
		end
		measuring = true
		local fits = deps.fits(forms)
		measuring = false
		local venue = due()
		if venue == nil then
			return
		end
		if not fits then
			waiting = true
			if not held[venue] then
				held[venue] = true
				warn(MODULE .. ": held for " .. venue .. ": no visible space for its words")
			end
			return
		end
		FlashNoticeRules.sent(session, venue)
		deps.show(forms, values.Seconds, function(counted: boolean)
			settled(venue, counted)
		end)
	end

	local function settingArrived()
		if FlashNoticeRules.read(names, get, session).loaded then
			loading:clean()
			check()
		end
	end

	scope:add(player:GetAttributeChangedSignal(DanceHudNames.Attr.VenueHere):Connect(check))
	if not FlashNoticeRules.read(names, get, session).loaded then
		loading:add(player:GetAttributeChangedSignal(names.reduce):Connect(settingArrived))
		for _, flag in names.seen do
			loading:add(player:GetAttributeChangedSignal(names.prefix .. flag):Connect(settingArrived))
		end
	end
	scope:add(Host.watch(function()
		if waiting then
			check()
		end
	end))
	task.spawn(check) -- a venue entered before this script ran

	return table.freeze({
		check = check,
		destroy = function()
			ended = true
			loading:clean()
			scope:clean()
		end,
	})
end

return table.freeze(FlashNotice)
