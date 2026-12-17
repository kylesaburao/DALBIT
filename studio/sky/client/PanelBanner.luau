--!strict
-- The STAFF panel's BANNER category (README section 15; brief 54 item 7): its pane holds a full-width text field
-- (HudInputs.field, the staff's own words kept in their case: HudText.Keep.Typed) for at most the Panel's BannerMax
-- characters (Kit.Atmosphere.Banner), then SEND as an action pill (PanelControls). SEND or Enter asks for
-- ("Banner", the text); the server filters it and shows it to everyone, and answers ("BannerAnswer", Taken or Refused):
-- the field clears on Taken if it still holds the text sent (PanelLayout.bannerClears), and keeps it otherwise, so a
-- refused banner can be sent again. The rail shows SHOWING
-- while a banner is up (SkySync's BannerAt, over the Panel's BannerFade, BannerHold and BannerFade:
-- Kit.Atmosphere.Banner's; PanelLayout.bannerLeft), with a wake at its end.
--   PanelBanner.new(ui, page, sync, changed) -> Banner
--     ui: PanelUi's kit; page: the category's page in the pane; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when BannerAt changes and at the banner's end. Its connections and its wake are in ui.scope.
--   banner.refresh(), banner.rail()   nothing to refresh; the rail's SHOWING
--   banner.answer(verdict, sequence)         the server's BannerAnswer (SkyNames.BannerAnswer): clears the field on Taken
-- Types: Banner.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelBanner. Mirror of studio/sky/client/PanelBanner.luau in the project
-- folder.
local LatestReply = require("../DalbitShared/LatestReply")
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")
local PanelControls = require("./PanelControls")

local PanelBanner = {}

export type Banner = {
	refresh: () -> (),
	rail: () -> string,
	opened: (() -> ())?,
	answer: (verdict: string, sequence: unknown) -> (),
}

local TEXT = "Text" -- the TextBox property the length cap follows

function PanelBanner.new(ui: PanelUi.Ui, page: Frame, sync: Instance, changed: () -> ()): Banner
	local v, hud, W = ui.values, ui.hud, PanelUi.WORDS
	local max = v.BannerMax
	local section = PanelControls.group(ui, page)
	local send: () -> () = function() end -- set once the field is made
	local sent: LatestReply.Stream<string> = LatestReply.new() -- the text the server's answer is for
	local field = ui.hudInputs.field(section, {
		placeholder = W.BannerHint,
		keep = hud.Keep.Typed,
		onSubmit = function()
			send()
		end,
	})
	field.root.LayoutOrder = ui.nextOrder()
	local box: TextBox = field.box
	send = function()
		if string.match(box.Text, "%S") ~= nil then
			ui.ask(N.Request.Banner, box.Text, LatestReply.send(sent, box.Text))
		end
	end
	ui.scope:add(box:GetPropertyChangedSignal(TEXT):Connect(function()
		local n = utf8.len(box.Text)
		if n ~= nil and n > max then
			hud.text(box, string.sub(box.Text, 1, (utf8.offset(box.Text, max + 1) :: number) - 1))
		end
	end))
	PanelControls.chips(ui, section, { W.Send }, PanelControls.Kind.Action, function()
		send()
	end)

	local wake: thread? = nil -- the refresh at the shown banner's end
	local function stopWake()
		if wake ~= nil then
			task.cancel(wake)
			wake = nil
		end
	end
	local function left(): number?
		return PanelLayout.bannerLeft(
			sync:GetAttribute(N.Attr.BannerAt),
			workspace:GetServerTimeNow(),
			v.BannerHold,
			v.BannerFade
		)
	end
	local function bannerChanged()
		stopWake()
		local secs = left()
		if secs ~= nil then
			wake = task.delay(secs, function()
				wake = nil
				changed()
			end)
		end
		changed()
	end
	ui.scope:add(sync:GetAttributeChangedSignal(N.Attr.BannerAt):Connect(bannerChanged))
	ui.scope:add(stopWake)
	bannerChanged()

	return {
		refresh = function() end, -- no control here follows a state
		rail = function(): string
			return if left() ~= nil then W.Showing else ""
		end,
		opened = nil,
		answer = function(verdict: string, sequence: unknown)
			if PanelLayout.bannerClears(box.Text, LatestReply.take(sent, sequence), verdict, N.BannerAnswer.Taken) then
				hud.text(box, "")
			end
		end,
	}
end

return table.freeze(PanelBanner)
