--!strict
-- The hall DJ's DECKS on each client (6c-design.md decision 12): the DECKS panel for a DJ on shift, and on every client
-- the pads' sounds (DecksFx).
-- The panel. Shown while the player's State carries a deck (WorkView's rules.deck: zone, track, title, start, length,
-- paused, list, titles, next, pads, hypeAt). One glass plate in the Panel plate role, DeckWidth wide, ScreenMargin in
-- from the screen's left edge and centred on its height (clear of the right-edge discs and the ON SHIFT pill at top
-- centre), its body scrolling when the screen cuts it short. From the top: DECKS (the chip's verb word; a tap folds the
-- panel to that line and back); NOW PLAYING over the track's title (its own case, HudText.Keep.Track) and its time,
-- "M:SS / M:SS" (DeckRules.time: the server clock since the track's start, or the place a staff pause holds, Secondary
-- while paused); NEXT, a chip with the queued title or NONE (lit while one is queued) that opens the picker: a chip per
-- track of the zone's list, the queued one lit, a tap queueing it (the queued one again unqueues it) and closing the
-- picker; SKIP; the pads (Client.Pads), each lit while it plays (the deck's pads, until their end times); HYPE, dimmed
-- until the deck's hypeAt; the CROSSFADE slider (a deck with one: the view's fade, FadeLeast to FadeMost seconds); then one row for the server's word on a refused press (the deck's line), shown while it has one; last, a slot named WorkClientNames.Gui.MixSlot for the MIX minigame's client (it grows to its content, takes no room and hides its section while empty, and the plate refits as it resizes).
-- Every press goes to the server as (WorkNames.Request.Deck, a DeckVerb, its value), queued
-- one each RequestGap (WorkState.send); the server's answer is the next State. The time reads again only when its
-- second changes, on a Heartbeat connected only while the panel shows.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.DecksHud. Mirror of
-- studio/player/client/DecksHud.client.luau in the project folder.
local RunService = game:GetService("RunService")

local DeckRules = require("../DalbitWork/DeckRules")
local WorkNames = require("../DalbitWork/WorkNames")
local Scope = require("../DalbitShared/Scope")
local DecksCheer = require("./DecksCheer")
local DecksFx = require("./DecksFx")
local HudInputs = require("./HudInputs")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")
local WorkView = require("./WorkView")

local state = WorkState.get()
local T, rules = state.T, state.rules
local scope = Scope.new()
local ui = WorkUi.new(T, scope)
local look = ui.look
local gui = ui.gui(WorkClientNames.Gui.Decks)
local ROLE, STATE, DECK, DECK_VERB = HudText.Role, HudNames.State, WorkClientNames.Deck, WorkNames.DeckVerb
local PREFIX = WorkNames.Prefix
local chipH: number = T.ChipHeight
local LEFT = Enum.TextXAlignment.Left

DecksFx.new(state, scope)
DecksCheer.new(state, scope)

local function deckWord(name: string): string
	return T[PREFIX.Deck .. name]
end

local panel = ui.panel(gui, WorkClientNames.Panel.Decks, WorkClientNames.Side.Left)
panel.setWidth(T.DeckWidth)
local titleRow = look.row(panel.header, look.labelH)
local title =
	HudText.new("TextButton", titleRow, { text = T[PREFIX.Verb .. WorkNames.Verb.Decks], size = HudText.Size.Label })
title.BackgroundTransparency = 1
title.Size = UDim2.fromScale(1, 1)
title.TextXAlignment = LEFT
local body = look.box(panel.body, look.sectionGap)

-- a flush chip across the body, its words cut short at the end: a memo of its state keeps a repeat from repainting
type Held = { button: TextButton, ring: UIStroke, now: HudNames.State? }
local function chip(parent: Instance, text: string, keep: string?): Held
	local b, ring = look.chip(nil, text, 0, keep)
	b.Size = UDim2.new(1, 0, 0, chipH)
	b.TextTruncate = Enum.TextTruncate.AtEnd
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, T.ChipPaddingX), UDim.new(0, T.ChipPaddingX)
	pad.Parent = b
	look.place(b, parent)
	local held: Held = { button = b, ring = ring, now = nil }
	ui.chipState(b, ring, STATE.Rest)
	held.now = STATE.Rest
	return held
end
local function setState(held: Held, s: HudNames.State)
	if held.now ~= s then
		held.now = s
		ui.chipState(held.button, held.ring, s)
	end
end
local function section(): Frame
	return look.box(body, look.rowGap)
end
local function line(parent: Instance, text: string, role: string, keep: string?): TextLabel
	local l = look.label(look.row(parent, look.labelH), LEFT, role, text, 0, keep)
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end
local function press(verb: string, value: string | number | nil)
	state.send(WorkNames.Request.Deck, verb, value)
end

-- NOW PLAYING
local playing = section()
line(playing, deckWord(DECK.NowPlaying), ROLE.Secondary)
local trackLine = line(playing, "", ROLE.Primary, HudText.Keep.Track) -- a track's title, its own case
local timeLine = line(playing, "", ROLE.Primary)
timeLine.TextXAlignment = LEFT

-- NEXT and its picker
local nextBox = section()
line(nextBox, deckWord(DECK.Next), ROLE.Secondary)
local nextChip = chip(nextBox, deckWord(DECK.None), HudText.Keep.Track) -- the queued title, its own case
local picker = look.box(nextBox, look.rowGap)
picker.Visible = false
local pickChips: { [string]: Held } = {}
local pickKeys = "" -- the list the picker was built for
local picking = false

local function buildPicker(keys: { string }, titles: { [string]: string })
	local joined = table.concat(keys, ",")
	if joined == pickKeys then
		return
	end
	pickKeys = joined
	look.clear(picker)
	table.clear(pickChips)
	for _, key in keys do
		local held = chip(picker, titles[key] or key, HudText.Keep.Track) -- a track's title, its own case
		look.connect(
			picker,
			held.button.Activated:Connect(function()
				picking = false
				picker.Visible = false
				press(DECK_VERB.Next, key)
			end)
		)
		pickChips[key] = held
	end
end
scope:add(nextChip.button.Activated:Connect(function()
	picking = not picking
	picker.Visible = picking
end))

-- SKIP
local skipChip = chip(section(), deckWord(DECK.Skip))
scope:add(skipChip.button.Activated:Connect(function()
	press(DECK_VERB.Skip, nil)
end))

-- the pads, side by side
local padRow = look.row(section(), chipH)
look.list(padRow, look.rowGap, true)
local padChips: { [string]: Held } = {}
local pads = rules.list(T.Pads)
for _, name in pads do
	local held = chip(padRow, T[PREFIX.Pad .. name])
	-- an equal share of the row, less the gaps between
	held.button.Size = UDim2.new(1 / #pads, -look.rowGap * (#pads - 1) / #pads, 1, 0)
	scope:add(held.button.Activated:Connect(function()
		press(DECK_VERB.Pad, name)
	end))
	padChips[name] = held
end

-- the server's word for a refused press, one row, shown while it has one
local refusedBox = section()
local refusedLine = line(refusedBox, "", ROLE.Secondary)
refusedBox.Visible = false

-- HYPE
local hypeChip = chip(section(), deckWord(DECK.Hype))
scope:add(hypeChip.button.Activated:Connect(function()
	press(DECK_VERB.Hype, nil)
end))

-- CROSSFADE: a slider from FadeLeast to FadeMost whole seconds, shown for a deck that has one (the hall's) and sent when
-- it is let go
local fadeBox = section()
fadeBox.Visible = false
local fadeRange = { Least = T.FadeLeast :: number, Most = T.FadeMost :: number }
local fadeSlider = HudInputs.slider(fadeBox, {
	label = deckWord(DECK.Crossfade),
	value = 0,
	readout = function(share: number): string
		return DeckRules.fadeSeconds(share, fadeRange) .. " " .. deckWord(DECK.Seconds)
	end,
	snaps = DeckRules.fadeSnaps(fadeRange),
	onChange = function(share: number, final: boolean)
		if final then
			press(DECK_VERB.Fade, DeckRules.fadeSeconds(share, fadeRange))
		end
	end,
})
scope:add(function()
	HudInputs.destroy(fadeSlider)
end)

-- the MIX slot: a zero-height row under the plate's sections that grows to what the minigame's client builds into it
-- (DecksHud needs nothing of MIX); its section is hidden while the slot is empty so no gap is left, and the plate refits
-- when the slot's size changes
local mixBox = section()
local mixSlot = look.row(mixBox, 0)
mixSlot.Name = WorkClientNames.Gui.MixSlot
mixSlot.AutomaticSize = Enum.AutomaticSize.Y
local function showMixBox()
	mixBox.Visible = #mixSlot:GetChildren() > 0
end
showMixBox()
scope:add(mixSlot.ChildAdded:Connect(showMixBox))
scope:add(mixSlot.ChildRemoved:Connect(showMixBox))
scope:add(mixSlot:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	panel.fit()
end))

scope:add(title.Activated:Connect(function()
	body.Visible = not body.Visible
end))

-- ---------------------------------------------------------------- the deck
local deck: WorkView.Deck? = nil
local shownSecond: number? = nil -- the time line's second on show, so its words are made once a second
local shownPaused: boolean? = nil

-- the time line, the pads lit and HYPE's wait, against the server's clock
local function tick()
	local d = deck
	if d == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	local start = d.start
	if start ~= nil then
		local played = if d.paused ~= nil then d.paused else now - start
		if d.length ~= nil then
			played = math.min(played, d.length)
		end
		local second = math.floor(played)
		if second ~= shownSecond then
			shownSecond = second
			local words = DeckRules.time(played)
			if d.length ~= nil then
				words ..= " / " .. DeckRules.time(d.length)
			end
			HudText.text(timeLine, words)
		end
	elseif shownSecond ~= nil then
		shownSecond = nil
		HudText.text(timeLine, "")
	end
	local paused = d.paused ~= nil
	if paused ~= shownPaused then
		shownPaused = paused
		HudText.role(timeLine, if paused then ROLE.Secondary else ROLE.Primary)
	end
	for name, held in padChips do
		local ends = d.pads[name]
		setState(held, if ends ~= nil and now < ends then STATE.Lit else STATE.Rest)
	end
	local hypeAt = d.hypeAt
	setState(hypeChip, if hypeAt ~= nil and now < hypeAt then STATE.Unavailable else STATE.Rest)
end

local beat: RBXScriptConnection? = nil
local function show()
	local view = state.view()
	local d = if view ~= nil then rules.deck(view.deck) else nil
	deck = d
	panel.frame.Visible = d ~= nil
	if d == nil then
		picking = false
		picker.Visible = false
		shownSecond, shownPaused = nil, nil
		if beat ~= nil then
			beat:Disconnect()
			beat = nil
		end
		return
	end
	local queued = d.next
	HudText.text(trackLine, d.title or d.track or deckWord(DECK.None))
	HudText.text(nextChip.button, if queued ~= nil then d.titles[queued] or queued else deckWord(DECK.None))
	setState(nextChip, if queued ~= nil then STATE.Lit else STATE.Rest)
	buildPicker(d.list, d.titles)
	for key, held in pickChips do
		setState(held, if key == queued then STATE.Lit else STATE.Rest)
	end
	HudText.text(refusedLine, d.line or "")
	refusedBox.Visible = d.line ~= nil
	fadeBox.Visible = d.fade ~= nil
	if d.fade ~= nil then
		HudInputs.setValue(fadeSlider, DeckRules.fadeShare(d.fade, fadeRange))
	end
	shownSecond = nil
	tick()
	if beat == nil then
		beat = RunService.Heartbeat:Connect(tick)
	end
	panel.fit()
end
scope:add(function()
	if beat ~= nil then
		beat:Disconnect()
	end
end)

scope:add(state.changed:Connect(show))
show()
