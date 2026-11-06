--!strict
-- The flashing-lights notice on each client (brief 46 item 61; README section 30; Kit.Settings.FlashNotice), thin glue
-- over FlashNoticeRules: on each change of the LocalPlayer's venue (DanceHudNames.Attr.VenueHere, venue-to-venue changes
-- included) it asks the rule, shows the notice through the MOON toast and marks the venue's hidden flag through the
-- settings' remote. Before the player's settings have loaded it watches them and asks once when they have. While neither
-- form of its words fits beside the open MOON panel it holds, warning once per venue: the venue stays unmarked and the
-- next ask (MoonHud's as the panel closes, or a later entry) shows it.
--   FlashNotice.new(deps) -> Notice
--       deps { player; folder (ReplicatedStorage.DalbitPlayer, the remote's parent); notice (Kit.Settings.FlashNotice);
--       remote, prefix (Kit.Settings.Client's Remote and Prefix); reduceMotion (Kit.House.ReduceMotion); show, fits
--       (MoonToast's toast.notice and toast.fits) }
--   notice.check()     asks the rule again; yields the first time the words are measured
--   notice.destroy()   ends its connections (MoonHud's, with the HUD's GUI)
-- A remote not there when a venue is marked warns: the mark holds this session and the notice may show again in a later
-- one, as after a failed save.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.FlashNotice. Mirror of studio/player/client/FlashNotice.luau in the
-- project folder.
local FlashNoticeRules = require("./FlashNoticeRules")
local DanceHudNames = require("../DalbitClub/DanceHudNames")
local Scope = require("../DalbitShared/Scope")

local MODULE = "FlashNotice"
local REMOTE_EVENT = "RemoteEvent"

export type Values = { Words: string, ShortWords: string, Seconds: number, Seen: { [string]: string } }
export type Deps = {
	player: Player,
	folder: Instance,
	notice: Values,
	remote: string,
	prefix: string,
	reduceMotion: string,
	show: (forms: FlashNoticeRules.Forms, seconds: number) -> (),
	fits: (forms: FlashNoticeRules.Forms) -> boolean,
}
export type Notice = { check: () -> (), destroy: () -> () }

local FlashNotice = {}

function FlashNotice.new(deps: Deps): Notice
	local player = deps.player
	local values = deps.notice
	local names: FlashNoticeRules.Names = { seen = values.Seen, prefix = deps.prefix, reduce = deps.reduceMotion }
	local forms: FlashNoticeRules.Forms = table.freeze({ full = values.Words, short = values.ShortWords })
	local session: { [string]: boolean } = {} -- the venues shown this session: no repeat, whatever the save does
	local held: { [string]: boolean } = {} -- the venues whose hold has warned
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

	local function check()
		if measuring or due() == nil then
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
			if not held[venue] then
				held[venue] = true
				warn(MODULE .. ": held for " .. venue .. ": its words don't fit beside the open panel")
			end
			return
		end
		session[venue] = true
		deps.show(forms, values.Seconds)
		mark(venue)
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
	task.spawn(check) -- a venue entered before this script ran

	return table.freeze({
		check = check,
		destroy = function()
			loading:clean()
			scope:clean()
		end,
	})
end

return table.freeze(FlashNotice)
