-- The DJ's DECKS on each client (phase 6c2; docs/detail-notes/6c/6c2-plan.md "DECKS"; 6c-design.md decision 12):
-- the DECKS panel for a DJ on shift, and on every client the pads' sounds and HYPE's camera shake.
-- The panel. Shown while the player's State (ReplicatedStorage.DalbitWork.State, JSON, the server's Work) carries a
-- deck (Decks.view: zone, track, title, start, length, paused, list, titles, next, crossfade, pads, hypeAt). One
-- glass plate in the Panel plate role, DeckWidth wide, ScreenMargin in from the screen's left edge and centred on its
-- height (clear of the right-edge discs and the ON SHIFT pill at top centre), its list scrolling when the screen cuts
-- it short. From the top: DECKS (the chip's verb word; a tap folds the panel to that line and back); NOW PLAYING over
-- the track's title (its own case, HudText.Keep.Track) and its time, "M:SS / M:SS" (DeckRules.time: the server clock
-- since TrackStart, or the place a staff pause holds, Secondary while paused); NEXT, a chip with the queued title or
-- NONE (lit while one is queued) that opens the picker: a chip per track of the zone's list, the queued one lit, a tap
-- queueing it (the queued one again unqueues it) and closing the picker; SKIP; CROSSFADE with its seconds over a
-- slider (drag or tap along it, snapping to its step: DeckRules.slide); the pads FILTER, ECHO and RISER, each lit
-- while it plays (the view's pads, until their end times); HYPE, Disabled until the view's hypeAt. Every press goes to
-- the server as ("Deck", verb, value) on ReplicatedStorage.DalbitWork.Request, at most one each RequestGap per verb,
-- a drag's last value always sent; the server's answer is the next State.
-- The pads' sounds, on every client. When ReplicatedStorage.SoundSync's PadAttribute .. zone .. "_" .. pad changes
-- to a server time inside PadSeconds (DeckRules.fired), FILTER sweeps a low-pass down and back (DeckRules.sweep,
-- FilterHigh to FilterLow) and ECHO adds its repeats (EchoDelay, EchoFeedback, EchoWet) on this client's copy of the
-- zone's music for PadSeconds. They sit on an AudioFilter and an AudioEcho made here (bypassed between pads) between
-- the zone's player (the AudioPlayer tagged with SoundSync's Tag named Player_<zone>) and the rest of its chain: the
-- chunk's Wires from the player are re-pointed from the echo, which a local Wire feeds from the filter and that from
-- the player. The player itself is untouched, so ClubRig's analyzer reads the music as it plays; the Mixer's group
-- faders sit at the chain's end, after these. A change to a replicated Wire stays on this client; a chunk that
-- streams out and in is taken again at the next pad. RISER has no sound yet (no riser in Kit.Sound.Assets).
-- HYPE's shake, on every client. When SoundSync's HypeAttribute .. ClubZone changes to a server time inside
-- ShakeSeconds, a player in ECLIPSE (the LocalPlayer attribute InClubAttribute, DanceHud's) with reduce motion off
-- (the player attribute ReduceMotion names, Kit.Settings') takes a jolt: the camera shifted up to ShakeAmplitude
-- studs along a wandering direction (noise at ShakeFreq), easing out over ShakeSeconds (DeckRules.shake). As
-- ClubShake's, the offset is taken back off before the camera's update and laid on after it, under its own render
-- step names, so the two shakes add and neither accumulates.
-- Values: ReplicatedStorage.DalbitWork.Config (Kit.Work.Client); the look: ReplicatedStorage.DalbitDisplay
-- (Kit.Display). Every text through ReplicatedStorage.DalbitPlayer.HudText. Sizes are px at ReferenceHeight under a
-- UIScale of the HUD scale (SettingsRules.scale).
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.DecksHud. Mirror of
-- studio/player/client/DecksHud.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent
local HudText = require(folder:WaitForChild("HudText"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
-- Kit.Work.Client's Folder and Config: the names that lead to the rest of the values
local work = ReplicatedStorage:WaitForChild("DalbitWork")
local DeckRules = require(work:WaitForChild("DeckRules"))
local config = work:WaitForChild("Config")
-- the values arrive with Work's publish: the verb word last read here stands for them all
while config:GetAttribute("Verb_Decks") == nil do
	config.AttributeChanged:Wait()
end
local function cfg(name: string): any
	return config:GetAttribute(name)
end
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function kit(name: string): any
	return look:GetAttribute(name)
end
local P = setmetatable({}, { -- the sizes, read by name for SettingsRules.scale
	__index = function(_, name)
		return cfg(name)
	end,
})
local sync = ReplicatedStorage:WaitForChild("SoundSync") -- the zone playlists' Configuration (Playlists)

-- DeckRules' values, as Kit.Work.Decks' shape
local D = {
	Crossfade = { min = cfg("CrossfadeMin"), max = cfg("CrossfadeMax"), step = cfg("CrossfadeStep") },
}
local PADS = string.split(cfg("Pads"), ",")
local PAD_SECONDS: number = cfg("PadSeconds")
local SHAKE_SECONDS: number = cfg("ShakeSeconds")
local PAD_ATTR: string, HYPE_ATTR: string, CLUB: string = cfg("PadAttribute"), cfg("HypeAttribute"), cfg("ClubZone")
local GAP: number = cfg("RequestGap")
local request = work:WaitForChild(cfg("Request")) :: RemoteEvent
local stateEvent = work:WaitForChild(cfg("State")) :: RemoteEvent

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- ================================================================ the pads' sounds (every client)
local fx = {} -- zone -> { player, filter, echo, filterAt, echoAt }

-- the zone's music player on this client, or nil (streamed out)
local function musicPlayer(zone: string): AudioPlayer?
	local name = cfg("Player_" .. zone)
	if not name then
		return nil
	end
	for _, p in CollectionService:GetTagged(sync:GetAttribute("Tag")) do
		if p.Name == name and p:IsA("AudioPlayer") and p.Parent then
			return p
		end
	end
	return nil
end

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = to
end

-- the zone's filter and echo laid between its player and its chain (made once per player, re-pointing the chunk's
-- Wires from the player each time, for a chunk streamed back in)
local function insert(zone: string)
	local p = musicPlayer(zone)
	if not p then
		return nil
	end
	local f = fx[zone]
	if not (f and f.player == p and f.filter.Parent == p.Parent and f.echo.Parent == p.Parent) then
		if f then
			f.filter:Destroy()
			f.echo:Destroy()
		end
		local filter = Instance.new("AudioFilter")
		filter.Name = "DeckFilter"
		filter.FilterType = Enum.AudioFilterType[cfg("Fx_FilterType")]
		filter.Frequency = cfg("Fx_FilterHigh")
		filter.Bypass = true
		filter.Parent = p.Parent
		local echo = Instance.new("AudioEcho")
		echo.Name = "DeckEcho"
		echo.DelayTime = cfg("Fx_EchoDelay")
		echo.Feedback = cfg("Fx_EchoFeedback")
		echo.WetLevel = cfg("Fx_EchoWet")
		echo.Bypass = true
		echo.Parent = p.Parent
		wire(p, filter)
		wire(filter, echo)
		f = { player = p, filter = filter, echo = echo, filterAt = nil, echoAt = nil }
		fx[zone] = f
	end
	for _, w in p.Parent:GetChildren() do
		if w:IsA("Wire") and w.SourceInstance == p then
			w.SourceInstance = f.echo
		end
	end
	return f
end

local function pad(zone: string, name: string, at: number)
	if name ~= "Filter" and name ~= "Echo" then
		return -- RISER: no sound yet
	end
	local f = insert(zone)
	if not f then
		return
	end
	if name == "Filter" then
		f.filterAt = at
		f.filter.Bypass = false
	else
		f.echoAt = at
		f.echo.Bypass = false
	end
end

-- the running pads, each frame: FILTER's sweep, and each pad bypassed again at its end
RunService.Heartbeat:Connect(function()
	local now = serverNow()
	for _, f in fx do
		if f.filterAt then
			local age = DeckRules.fired(f.filterAt, now, PAD_SECONDS)
			if age then
				f.filter.Frequency = DeckRules.sweep(age, PAD_SECONDS, cfg("Fx_FilterHigh"), cfg("Fx_FilterLow"))
			else
				f.filterAt = nil
				f.filter.Frequency = cfg("Fx_FilterHigh")
				f.filter.Bypass = true
			end
		end
		if f.echoAt and not DeckRules.fired(f.echoAt, now, PAD_SECONDS) then
			f.echoAt = nil
			f.echo.Bypass = true
		end
	end
end)

-- ================================================================ HYPE's shake (every client)
local shakeAt: number? = nil -- the server time of the HYPE shaking now
local applied = CFrame.identity
local shakeStart = os.clock()

local function hype(at: number)
	if player:GetAttribute(cfg("InClubAttribute")) ~= true or player:GetAttribute(cfg("ReduceMotion")) == true then
		return
	end
	shakeAt = at
end

RunService:BindToRenderStep("DecksShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = workspace.CurrentCamera
	if camera and applied ~= CFrame.identity then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
end)

RunService:BindToRenderStep("DecksShake", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if not (camera and shakeAt) then
		return
	end
	local age = DeckRules.fired(shakeAt, serverNow(), SHAKE_SECONDS)
	if not age or player:GetAttribute(cfg("ReduceMotion")) == true then
		shakeAt = nil
		return
	end
	local move = cfg("ShakeAmplitude") * DeckRules.shake(age, SHAKE_SECONDS)
	local t = (os.clock() - shakeStart) * cfg("ShakeFreq")
	-- each axis its own noise track (off the lattice, where math.noise is 0; it runs about -0.5..0.5)
	applied = CFrame.new(math.noise(t, 11.5) * move, math.noise(t, 23.5) * move, 0)
	camera.CFrame *= applied
end)

-- the SoundSync firings: a pad on any deck zone, HYPE on the club's
local function fired(name: string)
	local at = sync:GetAttribute(name)
	if not DeckRules.fired(at, serverNow(), math.max(PAD_SECONDS, SHAKE_SECONDS)) then
		return
	end
	if name == HYPE_ATTR .. CLUB then
		if DeckRules.fired(at, serverNow(), SHAKE_SECONDS) then
			hype(at)
		end
	elseif string.sub(name, 1, #PAD_ATTR) == PAD_ATTR then
		local rest = string.sub(name, #PAD_ATTR + 1)
		for _, p in PADS do
			local zone = string.match(rest, "^(.+)_" .. p .. "$")
			if zone and DeckRules.fired(at, serverNow(), PAD_SECONDS) then
				pad(zone, p, at)
			end
		end
	end
end
sync.AttributeChanged:Connect(fired)

-- ================================================================ the panel (the DJ's)
local glass, glassAlpha = kit("Glass"), kit("GlassTransparency")
local buttonColor, buttonAlpha = kit("Button"), kit("ButtonTransparency")
local ROUND = UDim.new(0.5, 0) -- a full round: chips and rails
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number, chipH: number, chipPadX: number = cfg("LabelHeight"), cfg("ChipHeight"), cfg("ChipPaddingX")
local hitH: number, railH: number = cfg("SliderHitHeight"), cfg("RailHeight")

local gui = Instance.new("ScreenGui")
gui.Name = "DalbitDecks"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(cfg("DeckWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, cfg("CornerRadius")))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 0 -- place() shows it when the panel is cut short
list.ScrollBarImageColor3 = kit("Ring")
list.ScrollBarImageTransparency = kit("RingTransparency")
list.Parent = panel
do
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, panelPad)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = list
end
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, sectionGap)
layout.Parent = list

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- a section: rows RowGap apart
local function section(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = f
	f.Parent = parent
	return f
end

local function label(parent: Instance, text: string, role: string, keep: string?): TextLabel
	local l = HudText.new("TextLabel", parent, { text = text, size = "Label", role = role, keep = keep })
	l.Size = UDim2.new(1, 0, 0, labelH)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

-- a flush pill chip with a ring; lit (ring Lit, text Primary), at rest (Rest, Secondary) or Disabled
local function chip(parent: Instance, text: string, keep: string?): (TextButton, (string) -> ())
	local b = HudText.new("TextButton", nil, { text = text, role = "Secondary", keep = keep }) :: TextButton
	b.Size = UDim2.new(1, 0, 0, chipH)
	b.BackgroundColor3 = buttonColor
	b.BackgroundTransparency = buttonAlpha
	b.BorderSizePixel = 0
	b.TextTruncate = Enum.TextTruncate.AtEnd
	corner(b, ROUND)
	local cpad = Instance.new("UIPadding")
	cpad.PaddingLeft, cpad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	cpad.Parent = b
	local ring = HudText.ring(b, "Rest")
	b.Parent = parent
	local now: string? = nil
	local function state(s: string)
		if s == now then
			return
		end
		now = s
		HudText.ringRole(ring, if s == "Lit" then "Lit" elseif s == "Disabled" then "Disabled" else "Rest")
		HudText.role(b, if s == "Lit" then "Primary" elseif s == "Disabled" then "Disabled" else "Secondary")
	end
	state("Rest")
	return b, state
end

-- ---------------------------------------------------------------- the controls
local view = nil -- State.deck, or nil
local folded, picking = false, false
local body = {} -- the sections folded away under the title

-- the sends: at most one each GAP per verb (per pad for "Pad", so two pads tapped together both go), a held one
-- going out at the gap's end with its latest value
local sentAt, held, heldValue = {}, {}, {}
local function send(verb: string, value: any)
	local k = if verb == "Pad" then verb .. tostring(value) else verb
	heldValue[k] = value
	if held[k] then
		return
	end
	local due = SettingsRules.wait(sentAt[k] or -math.huge, os.clock(), GAP)
	if due == 0 then
		sentAt[k] = os.clock()
		request:FireServer("Deck", verb, value)
		return
	end
	held[k] = true
	task.delay(due, function()
		held[k] = false
		send(verb, heldValue[k])
	end)
end

local title = HudText.new("TextButton", list, { text = cfg("Verb_Decks"), size = "Label" }) :: TextButton
title.BackgroundTransparency = 1
title.Size = UDim2.new(1, 0, 0, labelH)
title.TextXAlignment = Enum.TextXAlignment.Left
title.LayoutOrder = nextOrder()

-- NOW PLAYING
local playing = section(list)
table.insert(body, playing)
label(playing, cfg("Deck_NowPlaying"), "Secondary")
local trackLine = label(playing, "", "Primary", HudText.Keep.Track) -- a track's title, its own case
local timeLine = label(playing, "", "Primary")
local timeLineRole = "Primary" -- Secondary while the staff hold the track

-- NEXT and its picker
local nextBox = section(list)
table.insert(body, nextBox)
label(nextBox, cfg("Deck_Next"), "Secondary")
local nextChip, nextState = chip(nextBox, cfg("Deck_None"), HudText.Keep.Track) -- the queued title, its own case
local picker = section(nextBox)
picker.Visible = false
local pickChips = {} -- key -> { button, state }
local pickKeys = "" -- the list the picker was built for

local function buildPicker(keys: { string }, titles)
	local joined = table.concat(keys, ",")
	if joined == pickKeys then
		return
	end
	pickKeys = joined
	for _, c in pickChips do
		c.button:Destroy()
	end
	table.clear(pickChips)
	for i, key in keys do
		local b, st = chip(picker, titles[key] or key, HudText.Keep.Track) -- a track's title, its own case
		b.LayoutOrder = i
		b.Activated:Connect(function()
			picking = false
			picker.Visible = false
			send("Next", key)
		end)
		pickChips[key] = { button = b, state = st }
	end
end

nextChip.Activated:Connect(function()
	picking = not picking
	picker.Visible = picking
end)

-- SKIP
local skipBox = section(list)
table.insert(body, skipBox)
local skipChip = chip(skipBox, cfg("Deck_Skip"))
skipChip.Activated:Connect(function()
	send("Skip")
end)

-- CROSSFADE: its seconds over a slider
local fadeBox = section(list)
table.insert(body, fadeBox)
local fadeRow = Instance.new("Frame")
fadeRow.BackgroundTransparency = 1
fadeRow.Size = UDim2.new(1, 0, 0, labelH)
fadeRow.Parent = fadeBox
local fadeLabel = label(fadeRow, cfg("Deck_Crossfade"), "Secondary")
fadeLabel.Size = UDim2.fromScale(1, 1)
local fadeReadout = label(fadeRow, "", "Primary")
fadeReadout.Size = UDim2.fromScale(1, 1)
fadeReadout.TextXAlignment = Enum.TextXAlignment.Right
local track = HudText.new("TextButton", nil) :: TextButton
track.BackgroundTransparency = 1
track.Size = UDim2.new(1, 0, 0, hitH)
track.LayoutOrder = 1
track.Parent = fadeBox
local rail = Instance.new("Frame")
rail.AnchorPoint = Vector2.new(0, 0.5)
rail.Position = UDim2.fromScale(0, 0.5)
rail.Size = UDim2.new(1, 0, 0, railH)
rail.BackgroundColor3 = buttonColor
rail.BackgroundTransparency = buttonAlpha
rail.BorderSizePixel = 0
corner(rail, ROUND)
HudText.ring(rail, "Rest")
rail.Parent = track
local fill = Instance.new("Frame")
fill.BackgroundColor3 = kit("Led")
fill.BorderSizePixel = 0
corner(fill, ROUND)
fill.Parent = rail

local fade: number = cfg("CrossfadeStart") -- the slider's value here: the panel's while dragging, else the view's
local dragging: InputObject? = nil
local function showFade(v: number)
	fill.Size = UDim2.fromScale(DeckRules.share(v, D), 1)
	HudText.text(fadeReadout, tostring(v) .. " " .. cfg("Deck_Seconds"))
end
local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
local function dragTo(x: number)
	local w = rail.AbsoluteSize.X
	local v = DeckRules.slide(if w > 0 then (x - rail.AbsolutePosition.X) / w else 0, D)
	if v ~= fade then
		fade = v
		showFade(v)
		send("Crossfade", v)
	end
end
track.InputBegan:Connect(function(input)
	if isPointer(input) then
		dragging = input
		dragTo(input.Position.X)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	if input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement) then
		dragTo(input.Position.X)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragging or (dragging and input.UserInputType == dragging.UserInputType
		and input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging = nil
	end
end)
showFade(fade)

-- the pads, side by side
local padBox = section(list)
table.insert(body, padBox)
local padRow = Instance.new("Frame")
padRow.BackgroundTransparency = 1
padRow.Size = UDim2.new(1, 0, 0, chipH)
padRow.Parent = padBox
do
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = padRow
end
local padStates = {} -- name -> state
for i, name in PADS do
	local b, st = chip(padRow, cfg("Pad_" .. name))
	-- an equal share of the row, less the gaps between
	b.Size = UDim2.new(1 / #PADS, -rowGap * (#PADS - 1) / #PADS, 1, 0)
	b.LayoutOrder = i
	b.Activated:Connect(function()
		send("Pad", name)
	end)
	padStates[name] = st
end

-- HYPE
local hypeBox = section(list)
table.insert(body, hypeBox)
local hypeChip, hypeState = chip(hypeBox, cfg("Deck_Hype"))
hypeChip.Activated:Connect(function()
	send("Hype")
end)

title.Activated:Connect(function()
	folded = not folded
	for _, f in body do
		f.Visible = not folded
	end
end)

-- ---------------------------------------------------------------- the view
local function show()
	gui.Enabled = view ~= nil
	if not view then
		picking = false
		picker.Visible = false
		return
	end
	local titles = view.titles or {}
	HudText.text(trackLine, view.title or view.track or cfg("Deck_None"))
	local nextKey = view.next
	HudText.text(nextChip, if nextKey then titles[nextKey] or nextKey else cfg("Deck_None"))
	nextState(if nextKey then "Lit" else "Rest")
	buildPicker(view.list or {}, titles)
	for key, c in pickChips do
		c.state(if key == nextKey then "Lit" else "Rest")
	end
	if not dragging and type(view.crossfade) == "number" then
		fade = view.crossfade
		showFade(fade)
	end
end

-- each frame while shown: the time, the pads lit and HYPE's gap
RunService.Heartbeat:Connect(function()
	if not view then
		return
	end
	local now = serverNow()
	local length = view.length
	if view.start then
		local played = if view.paused then view.paused else now - view.start
		if length then
			played = math.min(played, length)
		end
		HudText.text(timeLine, DeckRules.time(played) .. (if length then " / " .. DeckRules.time(length) else ""))
	else
		HudText.text(timeLine, "")
	end
	local timeRole = if view.paused then "Secondary" else "Primary"
	if timeRole ~= timeLineRole then
		timeLineRole = timeRole
		HudText.role(timeLine, timeRole)
	end
	local pads = view.pads or {}
	for name, st in padStates do
		local ends = pads[name]
		st(if type(ends) == "number" and now < ends then "Lit" else "Rest")
	end
	hypeState(if type(view.hypeAt) == "number" and now < view.hypeAt then "Disabled" else "Rest")
end)

stateEvent.OnClientEvent:Connect(function(payload)
	local ok, s = pcall(function()
		return if type(payload) == "string" then HttpService:JSONDecode(payload) else payload
	end)
	if ok and type(s) == "table" then
		view = if type(s.deck) == "table" then s.deck else nil
		show()
	end
end)

-- ---------------------------------------------------------------- the layout
local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(camera and camera.ViewportSize.Y or cfg("ReferenceHeight"), P)
	local margin = cfg("ScreenMargin") * s
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local h = math.min(content, screen.Y - 2 * margin)
	panel.Position = UDim2.fromOffset(margin, (screen.Y - h) / 2)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
	list.ScrollBarThickness = if h < content then kit("RingWidth") else 0
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()
