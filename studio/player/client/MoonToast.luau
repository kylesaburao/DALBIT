--!strict
-- The points toast (README section 30; brief 36 panel 16): each Toast (the profile server's words, "+20 MOON MEAL", in
-- their own case: Kit's capitals, a player's name as typed) shows as a pill with its glyph (MoonToastRules: a MOON
-- change none, its MOON a MOON amount with Amount's coin as the only icon (MoonToastRules.amountWords); a gift the
-- gift glyph; other words none), ScreenMargin under the top bar centred on the screen
-- or, while the MOON panel is open, centred in the topbar strip above it (MoonLayout.toastSlot), fading in and out over
-- ToastFade and
-- shown ToastSeconds; one at a time in order, and none while the staff's banner holds the top of the screen
-- (MoonRules.push, by SkySync's banner attribute, Kit.MoonPanel.BannerAttribute). Words that aren't text are dropped
-- with a warning, once per type.
-- The pill is the shared HudChips.pill at PillSize Toast (no ring), its glyph HudIcons' gift (a gift alone). It sizes itself to its
-- words (AutomaticSize X); the toast wraps it in a CanvasGroup as wide as it, inset by the ring's width, so it fades
-- whole without clipping the ring, and places itself anew whenever that width settles.
-- A notice (FlashNotice) comes in two forms and shows the one FlashNoticeRules.pick takes for its row
-- (MoonRules.toastRoom, its pill MoonRules.toastWidth over the words' HudText.width at the Chip size, and the tight
-- form's at the Label size too, Kit.Display.LabelTextSize, which it is drawn at when only that fits): picked as it
-- starts and on every placing, so a panel opening over it or a resize changes its words and size, and hides it while
-- none fits. None fitting the whole screen, even at the Label size, shows the tight form at the Label size past the
-- margins, where it spills least, with a warning of that width and the room, once. A notice reports once whether it
-- was seen: true the moment it has been in view (on the GUI, not hidden, before its fade out) for ToastSeconds in
-- all, the time a points toast gets (FlashNoticeRules.sighting); false once it has gone if its show ended short of that.
--   MoonToast.new(gui, look, state, V, sync) -> Toast
--       gui the panel's ScreenGui, look MoonLook's, state MoonHudState's (open, its HUD scale and the GUI's top inset, as
--       MoonPanel.layout wrote them), V Kit.MoonPanel by name, sync ReplicatedStorage.SkySync
--   toast.show(words)   queues the server's words (the Toast RemoteEvent's argument)
--   toast.fits(forms) -> boolean   whether a notice of forms { full, tight } would show now (FlashNoticeRules.pick, at
--                       either size); yields while measuring them
--   toast.notice(forms, seconds, done)   queues a notice after a fits on them, shown `seconds` instead of ToastSeconds;
--                       done(counted) is called once as above, and with false at once if it is dropped for want of a fits
--   toast.place()       the toast on screen placed anew (on a rescale, the panel's opening and closing)
-- Kit.Profile's toast formats (PointsToast, DebitToast, GiftToast) and Kit.Display's two text sizes are read from the
-- shared Kit (DalbitShared).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonToast. Mirror of studio/player/client/MoonToast.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Amount = require("./Amount")
local HudChips = require("./HudChips")
local FlashNoticeRules = require("./FlashNoticeRules")
local HudIcons = require("./HudIcons")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudToastStack = require("./HudToastStack")
local HudToastStackHost = require("./HudToastStackHost")
local MoonHudState = require("./MoonHudState")
local MoonLayout = require("./MoonLayout")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local MoonToastRules = require("./MoonToastRules")
local PlayerNames = require("./PlayerNames")

-- the shared modules' types from their static paths; the runtime requires wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))

local MODULE = "MoonToast"
-- a toast's words: the pill label's Chip size (its role follows the label's)
local TOAST_WORDS: Amount.TextLook = { size = HudNames.TextSizeName.Chip, role = HudNames.TextRole.Primary }

local MoonToast = {}

export type Toast = {
	show: (words: any) -> (),
	fits: (forms: FlashNoticeRules.Forms) -> boolean,
	notice: (forms: FlashNoticeRules.Forms, seconds: number, done: (counted: boolean) -> ()) -> (),
	place: () -> (),
}

-- a notice's time in view and who hears when it counts; armed while a delay will look at it again
type Sight = { watch: FlashNoticeRules.Sighting, done: (counted: boolean) -> (), armed: boolean }
-- the toast on screen: its forms, the words it shows and whether at the smaller size, for a notice; its sight until that
-- is settled or its show ends
type Shown = {
	group: CanvasGroup,
	pill: HudChips.Pill,
	forms: FlashNoticeRules.Forms?,
	words: string,
	small: boolean,
	sight: Sight?,
	fit: boolean, -- a notice's words fit the room (always, for a points toast)
	boxed: boolean, -- the stack gave it a place (always, while the panel is open: it stands in the topbar strip)
}

-- MoonToastRules' glyphs as the drawn icon set's names
local ICON_NAME: { [string]: string } = table.freeze({
	[MoonToastRules.Icon.Gift] = HudIcons.Name.gift,
})

local function sharedKit(): KitT
	local SHARED = PlayerNames.Shared
	local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
	return require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
end

-- Kit.Profile's toast formats as MoonToastRules' patterns
local function toastPatterns(Kit: KitT): MoonToastRules.Patterns
	local F = Kit.Profile
	return MoonToastRules.patterns({
		PointsToast = F.PointsToast,
		DebitToast = F.DebitToast,
		GiftToast = F.GiftToast,
	})
end

-- the pill for `words` in a transparent CanvasGroup as wide as it, inset by the ring's width (it clips), so it fades
-- whole
local function wrap(look: MoonLook.Look, words: string, icon: string?, s: number): (CanvasGroup, HudChips.Pill)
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
	local pill = HudChips.pill(p, {
		text = words,
		size = HudNames.PillSize.Toast,
		icon = if icon ~= nil then ICON_NAME[icon] else nil,
		keep = HudText.Keep.Typed,
	})
	return p, pill
end

function MoonToast.new(gui: ScreenGui, look: MoonLook.Look, state: MoonHudState.State, V: any, sync: Instance): Toast
	local queue = MoonRules.queue()
	local fade = TweenInfo.new(V.ToastFade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local Kit = sharedKit()
	local patterns = toastPatterns(Kit)
	local formats: MoonToastRules.Formats = {
		PointsToast = Kit.Profile.PointsToast,
		DebitToast = Kit.Profile.DebitToast,
		GiftToast = Kit.Profile.GiftToast,
	}
	-- HudText.scale's factor from the pill label's Chip size to the Label size
	local labelScale = Kit.Display.LabelTextSize / Kit.Display.ChipTextSize
	local shown: Shown? = nil
	local warned: { [string]: boolean } = {}
	-- a notice's words' one-row widths at each size, kept: a measure yields, a placing can't
	local atChip: { [string]: number } = {}
	local atLabel: { [string]: number } = {}
	local spilled = false

	local toast = {} :: Toast
	local stack = HudToastStack.shared().claim(HudToastStack.Name.Toast, { w = 0, h = 0 })
	HudToastStackHost.start()

	local function setVisible(now: Shown)
		now.group.Visible = now.fit and now.boxed
	end

	-- the stack's box for the toast on screen (the panel closed): its pill placed there, hidden where there is none
	local function applyBox(box: HudToastStack.Rect?)
		local now = shown
		if now == nil or state.open then
			return
		end
		now.boxed = box ~= nil
		if box ~= nil then
			now.group.Position =
				UDim2.fromOffset(box.x + box.w / 2 - gui.AbsolutePosition.X, box.y - gui.AbsolutePosition.Y)
		end
		setVisible(now)
	end
	stack.onBox(applyBox)

	-- the words' one-row width at a size, kept in that size's table; yields the first time for a text
	local function measure(kept: { [string]: number }, words: string, size: string)
		if kept[words] == nil then
			kept[words] = HudText.width(words, size, HudText.Keep.Typed)
		end
	end

	-- the form a notice shows now and whether at the Label size, its forms measured already; nil to hold it
	-- (FlashNoticeRules.pick)
	local function pick(forms: FlashNoticeRules.Forms): (string?, boolean)
		local s = state.hudScale
		local padX = HudLook.number(HudLook.Name.PillLargePaddingX)
		local fullW = MoonRules.toastWidth(atChip[forms.full], padX, look.ringWidth, s)
		-- the strip the toast stands in spans the screen, open or closed
		local room = MoonRules.toastRoom(gui.AbsoluteSize.X, nil, s, V)
		local tightW = MoonRules.toastWidth(atChip[forms.tight], padX, look.ringWidth, s)
		local tightSmallW = MoonRules.toastWidth(atLabel[forms.tight], padX, look.ringWidth, s)
		local words, small = FlashNoticeRules.pick(forms, fullW, tightW, tightSmallW, room, state.open)
		if words == forms.tight and tightSmallW > room and not spilled then
			spilled = true
			warn(string.format("%s: %s is %.0f px on %.0f px of room", MODULE, forms.tight, tightSmallW, room))
		end
		return words, small
	end

	-- a notice's time in view brought up to now, once it is on the GUI: seen if that is enough, else looked at again when
	-- it would be
	local function watchSight(record: Shown)
		local sight = record.sight
		if sight == nil or record.group.Parent == nil then
			return
		end
		local left = sight.watch.note(record.group.Visible, workspace:GetServerTimeNow())
		if left == nil then
			return
		end
		if left <= 0 then
			record.sight = nil
			sight.done(true)
		elseif not sight.armed then
			sight.armed = true
			task.delay(left, function()
				sight.armed = false
				watchSight(record)
			end)
		end
	end

	-- a notice's words and size for the room there is now: another form or size swapped in, hidden while neither fits
	local function fitNotice(now: Shown, forms: FlashNoticeRules.Forms)
		local words, small = pick(forms)
		now.fit = words ~= nil
		setVisible(now)
		if words ~= nil then
			if words ~= now.words then
				now.words = words
				HudChips.text(now.pill, words)
			end
			if small ~= now.small then
				now.small = small
				HudText.scale(now.pill.label, if small then labelScale else 1)
			end
		end
		watchSight(now)
	end

	-- the stack's box (HudToastStack: under the top bar, centred, below the pilot's pill when it shows), or centred in the
	-- topbar strip over the open panel (MoonLayout.toastSlot)
	function toast.place()
		local now = shown
		if now == nil then
			return
		end
		if now.forms ~= nil then
			fitNotice(now, now.forms)
		end
		local p = now.group
		local size = p.AbsoluteSize -- the wrapper's size on screen, its UIScale applied
		if state.open then
			-- centred in the topbar strip over the open panel (MoonLayout.toastSlot), out of the stack
			stack.hide()
			now.boxed = true
			setVisible(now)
			local x, y = MoonLayout.toastSlot(
				gui.AbsoluteSize.X,
				{ width = size.X, height = size.Y },
				true,
				state.topInset,
				state.hudScale,
				V
			)
			p.Position = UDim2.fromOffset(x, y)
		elseif now.fit then
			stack.show({ w = size.X, h = size.Y })
			applyBox(stack.box())
		else
			stack.hide()
		end
	end

	local function play(t: MoonRules.Toast, now: number, forms: FlashNoticeRules.Forms?, sight: Sight?)
		task.wait(math.max(0, t.start - now))
		local p, pill = wrap(look, t.words, MoonToastRules.iconFor(t.words, patterns), state.hudScale)
		-- a grant's or a debit's MOON as a MOON amount (the coin and its figure); a notice's words as they are
		if forms == nil then
			Amount.into(pill.label, MoonToastRules.amountWords(t.words, formats), TOAST_WORDS)
		end
		-- the pill's width settles with its layout: placed anew as it does
		local resized = p:GetPropertyChangedSignal("AbsoluteSize"):Connect(toast.place)
		local record: Shown = {
			group = p,
			pill = pill,
			forms = forms,
			words = t.words,
			small = false,
			sight = sight,
			fit = true,
			boxed = true,
		}
		shown = record
		toast.place() -- a notice's form and whether it shows, before it can be seen
		p.Parent = gui
		toast.place()
		TweenService:Create(p, fade, { GroupTransparency = 0 }):Play()
		task.wait(math.max(0, t.hide - workspace:GetServerTimeNow()))
		watchSight(record)
		local unseen = record.sight -- the show is over: only its report is left
		record.sight = nil
		TweenService:Create(p, fade, { GroupTransparency = 1 }):Play()
		task.wait(math.max(0, t.gone - workspace:GetServerTimeNow()))
		if shown == record then
			shown = nil
			stack.hide()
		end
		resized:Disconnect()
		p:Destroy()
		if unseen ~= nil then
			unseen.done(false)
		end
	end

	local function enqueue(words: string, seconds: number?, forms: FlashNoticeRules.Forms?, sight: Sight?)
		local now = workspace:GetServerTimeNow()
		local busy = MoonRules.bannerUntil(sync:GetAttribute(V.BannerAttribute), V)
		task.spawn(play, MoonRules.push(queue, words, now, busy, V, seconds), now, forms, sight)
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

	function toast.fits(forms: FlashNoticeRules.Forms): boolean
		measure(atChip, forms.full, HudText.Size.Chip)
		measure(atChip, forms.tight, HudText.Size.Chip)
		measure(atLabel, forms.tight, HudText.Size.Label)
		local words = pick(forms)
		return words ~= nil
	end

	function toast.notice(forms: FlashNoticeRules.Forms, seconds: number, done: (counted: boolean) -> ())
		if atChip[forms.full] == nil or atChip[forms.tight] == nil or atLabel[forms.tight] == nil then
			warn(MODULE .. ": a notice without a fits first: its words dropped: " .. forms.full)
			done(false)
			return
		end
		enqueue(forms.full, seconds, forms, {
			watch = FlashNoticeRules.sighting(V.ToastSeconds),
			done = done,
			armed = false,
		})
	end
	return toast
end

return table.freeze(MoonToast)
