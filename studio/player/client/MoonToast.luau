--!strict
-- The points toast (README section 30; brief 36 panel 16): each Toast (the profile server's words, "+20 MOON MEAL", in
-- their own case: Kit's capitals, a player's name as typed) shows as a pill with its glyph (MoonToastRules: a MOON
-- change the crescent, a gift the gift glyph, other words none), ScreenMargin under the top bar, centred on the screen
-- or, while the MOON panel is open, in the strip left of it (MoonRules.toastX), fading in and out over ToastFade and
-- shown ToastSeconds; one at a time in order, and none while the staff's banner holds the top of the screen
-- (MoonRules.push, by SkySync's banner attribute, Kit.MoonPanel.BannerAttribute). Words that aren't text are dropped
-- with a warning, once per type.
-- The pill is drawn through one seam, a Pills table (`pill(parent, { text, icon?, keep? }) -> { root }`, the shape of
-- the shared HudChips.pill at PillSize Large): MoonToast.standIn is today's glass pill (the Panel plate role, fully
-- round, its words ToastPaddingX from its ends, MoonRules.toastWidth), which draws no glyph and warns once when one is
-- asked for. The pill sets its own Size in px; the toast wraps it in a CanvasGroup inset by the ring's width, so it
-- fades whole without clipping the ring.
--   MoonToast.new(gui, look, state, V, sync, panelLeft) -> Toast
--       gui the panel's ScreenGui, look MoonLook's, state MoonHudState's (its HUD scale), V Kit.MoonPanel by name, sync
--       ReplicatedStorage.SkySync, panelLeft() the open panel's left edge in screen px (nil while closed: MoonPanel.left)
--   toast.show(words)   queues the server's words (the Toast RemoteEvent's argument)
--   toast.place()       the toast on screen placed anew (on a rescale, the panel's opening and closing)
--   MoonToast.standIn(look, V) -> Pills   the seam's stand-in pill (V Kit.MoonPanel by name)
-- Kit.Profile's toast formats (PointsToast, DebitToast, GiftToast) are read from the shared Kit (DalbitShared).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonToast. Mirror of studio/player/client/MoonToast.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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
	place: () -> (),
}

-- the seam: one pill, its words, its glyph (a MoonToastRules.Icon) and the case its words keep
export type PillOpts = { text: string, icon: string?, keep: string? }
export type Pill = { root: GuiObject }
export type Pills = { pill: (parent: Instance, opts: PillOpts) -> Pill }

-- today's glass pill: the Panel plate, fully round, its words ToastPaddingX from its ends; no glyph yet
function MoonToast.standIn(look: MoonLook.Look, V: any): Pills
	local warned = false
	local pills = {} :: Pills
	function pills.pill(parent: Instance, opts: PillOpts): Pill
		local icon = opts.icon
		if icon ~= nil and not warned then
			warned = true
			warn(MODULE .. ": the toast's " .. icon .. " glyph waits for the shared pill (HudChips); shown without it")
		end
		local keep = opts.keep
		local w = MoonRules.toastWidth(HudText.width(opts.text, HudText.Size.Chip, keep), V)
		local sheet = Instance.new("Frame")
		sheet.Size = UDim2.fromOffset(w, look.chipH)
		HudText.plate(sheet, HudText.PlateRole.Panel)
		look.corner(sheet, look.round)
		local word =
			HudText.new("TextLabel", sheet, { text = opts.text, role = HudText.Role.Primary, keep = keep }) :: TextLabel
		word.Size = UDim2.fromScale(1, 1)
		sheet.Parent = parent
		return { root = sheet }
	end
	return pills
end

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

-- the pill in a transparent CanvasGroup inset by the ring's width (it clips), so it fades whole
local function wrap(look: MoonLook.Look, pills: Pills, opts: PillOpts, s: number): CanvasGroup
	local rim = look.ringWidth
	local p = Instance.new("CanvasGroup")
	p.Name = MoonNames.Gui.Toast
	p.AnchorPoint = Vector2.new(0.5, 0)
	p.BackgroundTransparency = 1
	p.GroupTransparency = 1
	look.padAll(p, rim)
	local scale = Instance.new("UIScale")
	scale.Scale = s
	scale.Parent = p
	local root = pills.pill(p, opts).root
	p.Size = UDim2.fromOffset(root.Size.X.Offset + 2 * rim, root.Size.Y.Offset + 2 * rim)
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
	local pills = MoonToast.standIn(look, V)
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
		local opts = { text = t.words, icon = MoonToastRules.iconFor(t.words, patterns), keep = HudText.Keep.Typed }
		local p = wrap(look, pills, opts, state.hudScale)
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
				warn(MODULE .. ": dropped a toast whose words are a " .. kind .. ", not text")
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
