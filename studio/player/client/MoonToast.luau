--!strict
-- The points toast (README section 30): each Toast (the profile server's words, "+20 MOON MEAL", in their own case:
-- Kit's capitals, a player's name as typed) shows as a small black-glass pill (the Panel plate role, fully round), its
-- words ToastPaddingX (the staff banner's PaddingX) from its ends (MoonRules.toastWidth), ScreenMargin under the top
-- bar, centred on the screen or, while the MOON panel is open, in the strip left of it (MoonRules.toastX), fading in and
-- out over ToastFade and shown ToastSeconds; one at a time in order, and none while the staff's banner holds the top of
-- the screen (MoonRules.push, by SkySync's banner attribute, Kit.MoonPanel.BannerAttribute). Words that aren't text are
-- dropped with a warning, once per type.
--   MoonToast.new(gui, look, state, V, sync, panelLeft) -> Toast
--       gui the panel's ScreenGui, look MoonLook's, state MoonHudState's (its HUD scale), V Kit.MoonPanel by name, sync
--       ReplicatedStorage.SkySync, panelLeft() the open panel's left edge in screen px (nil while closed: MoonPanel.left)
--   toast.show(words)   queues the server's words (the Toast RemoteEvent's argument)
--   toast.place()       the toast on screen placed anew (on a rescale, the panel's opening and closing)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonToast. Mirror of studio/player/client/MoonToast.luau in the
-- project folder.
local TweenService = game:GetService("TweenService")

local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")

local MoonToast = {}

export type Toast = {
	show: (words: any) -> (),
	place: () -> (),
}

-- the pill, transparent, `w` px of words wide: a CanvasGroup, so it fades whole, holding the glass inset by the edge
-- line's width (it clips)
local function pill(look: MoonLook.Look, words: string, w: number, s: number): CanvasGroup
	local rim = look.ringWidth
	local p = Instance.new("CanvasGroup")
	p.Name = MoonNames.Gui.Toast
	p.AnchorPoint = Vector2.new(0.5, 0)
	p.Size = UDim2.fromOffset(w + 2 * rim, look.chipH + 2 * rim)
	p.BackgroundTransparency = 1
	p.GroupTransparency = 1
	look.padAll(p, rim)
	local scale = Instance.new("UIScale")
	scale.Scale = s
	scale.Parent = p
	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 1)
	HudText.plate(sheet, "Panel")
	look.corner(sheet, look.round)
	sheet.Parent = p
	-- the server's words, a player's name among them in its own case
	local word =
		HudText.new("TextLabel", sheet, { text = words, role = "Primary", keep = HudText.Keep.Typed }) :: TextLabel
	word.Size = UDim2.fromScale(1, 1)
	return p
end

function MoonToast.new(
	gui: ScreenGui,
	look: MoonLook.Look,
	state: MoonHudState.State,
	V: any,
	sync: Instance,
	panelLeft: () -> number?
): Toast
	local queue = MoonRules.queue()
	local fade = TweenInfo.new(V.ToastFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local shown: CanvasGroup? = nil -- the toast on screen
	local warned: { [string]: boolean } = {}

	local toast = {} :: Toast
	-- ScreenMargin under the top bar, centred on the screen, or in the strip left of the open panel (MoonRules.toastX)
	function toast.place()
		local p = shown
		if p == nil then
			return
		end
		local s = state.hudScale
		local w = p.Size.X.Offset * s
		p.Position = UDim2.fromOffset(MoonRules.toastX(gui.AbsoluteSize.X, w, panelLeft(), s, V), V.ScreenMargin * s)
	end

	local function play(t: MoonRules.Toast, now: number)
		task.wait(math.max(0, t.start - now))
		local w = MoonRules.toastWidth(HudText.width(t.words, "Chip", HudText.Keep.Typed), V)
		local p = pill(look, t.words, w, state.hudScale)
		p.Parent = gui
		shown = p
		toast.place()
		TweenService:Create(p, fade, { GroupTransparency = 0 }):Play()
		task.wait(math.max(0, t.hide - workspace:GetServerTimeNow()))
		TweenService:Create(p, fade, { GroupTransparency = 1 }):Play()
		task.wait(math.max(0, t.gone - workspace:GetServerTimeNow()))
		if shown == p then
			shown = nil
		end
		p:Destroy()
	end

	function toast.show(words: any)
		if type(words) ~= "string" then
			local kind = type(words)
			if not warned[kind] then
				warned[kind] = true
				warn("MoonToast: dropped a toast whose words are a " .. kind .. ", not text")
			end
			return
		end
		local now = workspace:GetServerTimeNow()
		local t = MoonRules.push(queue, words, now, MoonRules.bannerUntil(sync:GetAttribute(V.BannerAttribute), V), V)
		task.spawn(play, t, now)
	end
	return toast
end

return table.freeze(MoonToast)
