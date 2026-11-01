--!strict
-- The STAFF panel's BANNER section (README section 15; the HUD spec's 04 Staff): a full-width text field
-- (HudInputs.field, the staff's own words kept in their case: HudText.Keep.Typed) for at most the Panel's BannerMax
-- characters (Kit.Atmosphere.Banner), then SEND as a card-footer action across the row. SEND or Enter asks for
-- ("Banner", the text); the server filters it and shows it to everyone, and answers ("BannerAnswer", Taken or Refused):
-- the field clears on Taken if it still holds the text sent (PanelLayout.bannerClears), and keeps it otherwise, so a
-- refused banner can be sent again. The heading shows SHOWING
-- on its right while a banner is up (SkySync's BannerAt, over the Panel's BannerFade, BannerHold and BannerFade:
-- Kit.Atmosphere.Banner's; PanelLayout.bannerLeft), with a wake at its end.
--   PanelBanner.new(ui, parent, sync, changed) -> Banner
--     ui: PanelUi's kit; parent: the panel's list; sync: ReplicatedStorage.SkySync; changed: the panel's refresh, called
--     when BannerAt changes and at the banner's end. Its connections and its wake are in ui.scope.
--   banner.refresh()               the heading's SHOWING
--   banner.answer(verdict)         the server's BannerAnswer (SkyNames.BannerAnswer): clears the field on Taken
-- Types: Banner.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelBanner. Mirror of studio/sky/client/PanelBanner.luau in the project
-- folder.
local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")

local PanelBanner = {}

export type Banner = { refresh: () -> (), answer: (verdict: string) -> () }

local TEXT = "Text" -- the TextBox property the length cap follows

function PanelBanner.new(ui: PanelUi.Ui, parent: Instance, sync: Instance, changed: () -> ()): Banner
	local v, hud, W = ui.values, ui.hud, PanelUi.WORDS
	local max = v.BannerMax
	local section = ui.section(parent)
	local now = ui.row(section, W.Banner)
	local send: () -> () = function() end -- set once the field is made
	local sent: string? = nil -- the text the server's answer is for
	local field = ui.hudInputs.field(section, {
		placeholder = W.BannerHint,
		keep = hud.Keep.Typed,
		onSubmit = function()
			send()
		end,
	})
	ui.place(field.root)
	local box: TextBox = field.box
	send = function()
		if string.match(box.Text, "%S") ~= nil then
			sent = box.Text
			ui.ask(N.Request.Banner, box.Text)
		end
	end
	ui.scope:add(box:GetPropertyChangedSignal(TEXT):Connect(function()
		local n = utf8.len(box.Text)
		if n ~= nil and n > max then
			hud.text(box, string.sub(box.Text, 1, (utf8.offset(box.Text, max + 1) :: number) - 1))
		end
	end))
	local sendChip = ui.hudChips.chip(section, {
		text = W.Send,
		kind = ui.names.ChipKind.Footer,
		onActivated = function()
			send()
		end,
	})
	ui.place(sendChip.root)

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
		refresh = function()
			ui.state(now, if left() ~= nil then W.Showing else "", false)
		end,
		answer = function(verdict: string)
			if PanelLayout.bannerClears(box.Text, sent, verdict, N.BannerAnswer.Taken) then
				hud.text(box, "")
			end
			sent = nil
		end,
	}
end

return table.freeze(PanelBanner)
