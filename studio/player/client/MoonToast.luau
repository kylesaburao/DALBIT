--!strict
-- The points toast (README section 30; brief 36 panel 16): each Toast (the profile server's words, "+20 MOON MEAL", in
-- their own case: Kit's capitals, a player's name as typed) shows as a pill with its glyph (MoonToastRules: a MOON
-- change the crescent, a gift the gift glyph, other words none), ScreenMargin under the top bar, centred on the screen
-- or, while the MOON panel is open, in the strip left of it (MoonRules.toastX), fading in and out over ToastFade and
-- shown ToastSeconds; one at a time in order, and none while the staff's banner holds the top of the screen
-- (MoonRules.push, by SkySync's banner attribute, Kit.MoonPanel.BannerAttribute). Words that aren't text are dropped
-- with a warning, once per type.
-- The pill is the shared HudChips.pill at PillSize Large, its glyph HudIcons' crescent or gift. It sizes itself to its
-- words (AutomaticSize X); the toast wraps it in a CanvasGroup as wide as it, inset by the ring's width, so it fades
-- whole without clipping the ring, and places itself anew whenever that width settles.
--   MoonToast.new(gui, look, state, V, sync, panelLeft) -> Toast
--       gui the panel's ScreenGui, look MoonLook's, state MoonHudState's (its HUD scale), V Kit.MoonPanel by name, sync
--       ReplicatedStorage.SkySync, panelLeft() the open panel's left edge in screen px (nil while closed: MoonPanel.left)
--   toast.show(words)   queues the server's words (the Toast RemoteEvent's argument)
--   toast.notice(words, seconds)   queues a client's own words, shown `seconds` instead of ToastSeconds (FlashNotice)
--   toast.place()       the toast on screen placed anew (on a rescale, the panel's opening and closing)
-- Kit.Profile's toast formats (PointsToast, DebitToast, GiftToast) are read from the shared Kit (DalbitShared).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonToast. Mirror of studio/player/client/MoonToast.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local MoonToastRules = require("./MoonToastRules")
local PlayerNames = require("./PlayerNames")

-- the shared modules' types from their static paths; the runtime requires wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local MODULE = "MoonToast"

local MoonToast = {}

export type Toast = {
	show: (words: any) -> (),
	notice: (words: string, seconds: number) -> (),
	place: () -> (),
}

-- MoonToastRules' glyphs as the drawn icon set's names
local ICON_NAME: { [string]: string } = table.freeze({
	[MoonToastRules.Icon.Moon] = HudIcons.Name.moon,
	[MoonToastRules.Icon.Gift] = HudIcons.Name.gift,
})

-- Kit.Profile's toast formats as MoonToastRules' patterns, from the shared Kit
local function toastPatterns(): MoonToastRules.Patterns
	local SHARED = PlayerNames.Shared
	local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
	local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
	local F = Kit.Profile
	return MoonToastRules.patterns({
		PointsToast = F.PointsToast,
		DebitToast = F.DebitToast,
		GiftToast = F.GiftToast,
	})
end

-- the pill for `words` in a transparent CanvasGroup as wide as it, inset by the ring's width (it clips), so it fades
-- whole
local function wrap(look: MoonLook.Look, words: string, icon: string?, s: number): CanvasGroup
	local rim = look.ringWidth
	local p = Instance.new("CanvasGroup")
	p.Name = MoonNames.Gui.Toast
	p.AnchorPoint = Vector2.new(0.5, 0)
	p.BackgroundTransparency = 1
	p.GroupTransparency = 1
	p.Size = UDim2.fromOffset(0, 0)
	p.AutomaticSize = Enum.AutomaticSize.XY
	look.padAll(p, rim)
	local scale = Instance.new("UIScale")
	scale.Scale = s
	scale.Parent = p
	HudChips.pill(p, {
		text = words,
		size = HudNames.PillSize.Large,
		icon = if icon ~= nil then ICON_NAME[icon] else nil,
		keep = HudText.Keep.Typed,
	})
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
	local patterns = toastPatterns()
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
		local w = p.AbsoluteSize.X -- the wrapper's width on screen, its UIScale applied
		p.Position = UDim2.fromOffset(MoonRules.toastX(gui.AbsoluteSize.X, w, panelLeft(), s, V), V.ScreenMargin * s)
	end

	local function play(t: MoonRules.Toast, now: number)
		task.wait(math.max(0, t.start - now))
		local p = wrap(look, t.words, MoonToastRules.iconFor(t.words, patterns), state.hudScale)
		-- the pill's width settles with its layout: placed anew as it does
		local resized = p:GetPropertyChangedSignal("AbsoluteSize"):Connect(toast.place)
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
		resized:Disconnect()
		p:Destroy()
	end

	local function enqueue(words: string, seconds: number?)
		local now = workspace:GetServerTimeNow()
		local busy = MoonRules.bannerUntil(sync:GetAttribute(V.BannerAttribute), V)
		task.spawn(play, MoonRules.push(queue, words, now, busy, V, seconds), now)
	end

	function toast.show(words: any)
		if type(words) ~= "string" then
			local kind = type(words)
			if not warned[kind] then
				warned[kind] = true
				warn(MODULE .. ": dropped a toast whose words are a " .. kind .. ", not text")
			end
			return
		end
		enqueue(words, nil)
	end

	function toast.notice(words: string, seconds: number)
		enqueue(words, seconds)
	end
	return toast
end

return table.freeze(MoonToast)
