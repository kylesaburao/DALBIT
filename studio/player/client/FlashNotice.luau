--!strict
-- The flashing-lights notice on each client (brief 46 item 61; README section 30; Kit.Settings.FlashNotice), thin glue
-- over FlashNoticeRules: on each change of the LocalPlayer's venue (DanceHudNames.Attr.VenueHere, venue-to-venue changes
-- included) it asks the rule, shows the notice through the MOON toast and marks the venue's hidden flag through the
-- settings' remote. Before the player's settings have loaded it watches them and asks once when they have.
--   FlashNotice.new(deps) -> Notice
--       deps { player; folder (ReplicatedStorage.DalbitPlayer, the remote's parent); notice (Kit.Settings.FlashNotice);
--       remote, prefix (Kit.Settings.Client's Remote and Prefix); reduceMotion (Kit.House.ReduceMotion); show
--       (MoonToast's toast.notice) }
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

export type Values = { Words: string, Seconds: number, Seen: { [string]: string } }
export type Deps = {
	player: Player,
	folder: Instance,
	notice: Values,
	remote: string,
	prefix: string,
	reduceMotion: string,
	show: (words: string, seconds: number) -> (),
}
export type Notice = { destroy: () -> () }

local FlashNotice = {}

function FlashNotice.new(deps: Deps): Notice
	local player = deps.player
	local values = deps.notice
	local names: FlashNoticeRules.Names = { seen = values.Seen, prefix = deps.prefix, reduce = deps.reduceMotion }
	local session: { [string]: boolean } = {} -- the venues shown this session: no repeat, whatever the save does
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

	local function check()
		local here = get(DanceHudNames.Attr.VenueHere)
		local venue: string? = if type(here) == "string" then here else nil
		local r = FlashNoticeRules.read(names, get, session)
		if venue == nil or not FlashNoticeRules.shouldShow(venue, r.seen, r.reduceMotion, r.loaded) then
			return
		end
		session[venue] = true
		deps.show(values.Words, values.Seconds)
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
	check() -- a venue entered before this script ran

	return table.freeze({
		destroy = function()
			loading:clean()
			scope:clean()
		end,
	})
end

return table.freeze(FlashNotice)
