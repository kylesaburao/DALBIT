--!strict
-- The EMOTE disc and chooser. Seated poses replace the standing pages.
-- The current character's animation tracks, replies and remotes stay here.
local Fusion = require("../Packages/Fusion")
local MoonEdge = require("./MoonEdge")
local Sheet = require("./MoonSheet")
local EmoteSheet = require("./EmoteSheet")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

local player = Players.LocalPlayer
local folder = script.Parent
local LatestReply = require("../DalbitShared/LatestReply")
local PlayerNames = require("./PlayerNames")
local N = require("./EmoteNames")
local ROBLOX, GUI, SHARED = PlayerNames.Roblox, N.Gui, PlayerNames.Shared
local DanceClient = require("./DanceClient")
local dance = DanceClient.open(folder)
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local EdgeSlot = require("./EdgeSlot")
local EdgeDisc = require("./EdgeDisc")
local EmotePages = require("./EmotePages")
local ProfileState = require("./ProfileState")
local DancePlay = require("./DancePlay")
local SeatPosePlayer = require("./SeatPosePlayer")
local E = Kit.Emotes
-- a warning naming the module, once per reason
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn("EmoteWheel: " .. reason)
	end
end

local function cfg(name: string): any
	return dance.config:GetAttribute(name)
end
-- the script's own connections (the GUI's, the inputs', the profile's, the character events'): they last as long as the
-- LocalPlayer does, and the script's Destroying disconnects them (below)
local scriptConnections: { RBXScriptConnection } = {}
local function keep(connection: RBXScriptConnection)
	table.insert(scriptConnections, connection)
end

-- ---------------------------------------------------------------- the pages
-- a slice and a page as EmotePages splits the published List (EmoteList's slices)
type Slice = { [string]: any }
-- one page per group that has slices, in the Groups' order (the DANCE panel's tabs are not pages: EmotePages)
local pages: { EmotePages.Page } = {}
local published = EmotePages.split(dance.list, dance.groups)
for _, page in published do
	if #page.slices > 0 then
		table.insert(pages, page)
	end
end
if #pages == 0 then
	warnOnce("no page of the published emotes has a slice, so no wheel")
	return
end

local ICONS: { [string]: string } = E.Icons
local SHORT_NAMES: { [string]: string } = E.ShortNames
local PAGE_BACK, PAGE_NEXT = Enum.KeyCode:FromName(E.PageBackKey), Enum.KeyCode:FromName(E.PageNextKey)
local scope = Fusion.scoped(Fusion)
local SELF: string = cfg(N.Attr.EdgeSelf)
local TITLE: string = cfg(N.Attr.ButtonLabel)
local gui = scope:New("ScreenGui")({
	Name = GUI.Screen,
	ScreenInsets = Enum.ScreenInsets.None,
	ResetOnSpawn = false,
	DisplayOrder = cfg(N.Attr.DisplayOrder),
	Parent = player:WaitForChild(ROBLOX.PlayerGui),
}) :: ScreenGui
local edge: EdgeSlot.Panel
local opened = false
local chosen = scope:Value(Sheet.page(TITLE, nil, nil))
local edgeDisc = EdgeDisc.new(gui, {
	name = SELF,
	icon = E.ButtonIcon,
	label = TITLE,
	onActivated = function()
		edge.toggle()
	end,
})
local SPACING: EdgeSlot.Spacing = table.freeze({
	ScreenMargin = cfg(N.Attr.ScreenMargin),
	ButtonSize = cfg(N.Attr.ButtonSize),
	ButtonGap = cfg(N.Attr.ButtonGap),
	RowGap = cfg(N.Attr.RowGap),
	TargetSpacing = cfg(N.Attr.TargetSpacing),
})
local function enumItem(enum: Enum, name: string): EnumItem
	local item = enum:FromName(name)
	assert(item ~= nil, "EmoteWheel: Kit.Emotes names no " .. tostring(enum) .. " " .. name)
	return item
end
local PRIORITY = enumItem(Enum.AnimationPriority, cfg(N.Attr.Priority)) :: Enum.AnimationPriority
local FADE = cfg(N.Attr.FadeTime)
local STOP_SPEED = cfg(N.Attr.StopSpeed)
local LOAD_WAIT = cfg(N.Attr.LoadWait)
local STOP_STATES: { [EnumItem]: boolean } = {}
for _, name in string.split(cfg(N.Attr.StopStates), ",") do
	STOP_STATES[enumItem(Enum.HumanoidStateType, name)] = true
end

local pageIndex = 1
local playing: Slice? = nil -- the slice playing, or nil
local current: AnimationTrack? = nil -- its track
local humanoid: Humanoid? = nil
local animator: Animator? = nil
local root: BasePart? = nil
local tracks: { [string]: AnimationTrack } = {} -- the emotes loaded on this character, by AnimationId
local connections: { RBXScriptConnection } = {} -- the bound character's

-- the seated poses (SeatPosePlayer): their page replaces the emote pages while the character sits
local poses = SeatPosePlayer.new(PRIORITY)

-- a slice the player may play: a pose ready to play, a free emote, or a shop emote they may use (ProfileState)
local function playable(slice: Slice): boolean
	if slice.pose ~= nil then
		return poses.ready(slice.pose)
	end
	return ProfileState.playable(slice)
end

-- the server's Emote and Cheers remotes (Kit.Emotes.RemoteEmote, RemoteCheers) and CHEERS TO ALL's key (CheersEmote)
local remotes = dance.remotes()
local CHEERS_EMOTE = dance.protocol.cheersEmote
local reported: string? = nil -- the emote last reported playing, nil when none

-- tells the server (Emote) the emote now playing, its anim key or default emote, or nil when none, on each change: it
-- puts food away while one plays
local function report(key: string?)
	if key ~= reported then
		reported = key
		remotes.emote:FireServer(key)
	end
end

local showPage: () -> ()
local function refresh()
	if opened then
		showPage()
	end
end
-- stops the emote's track without telling the server: a new pick reports what follows it, so food stays put away
-- from one emote to the next
local function stopTrack()
	local track = current
	current, playing = nil, nil
	if track ~= nil then
		track:Stop(FADE)
	end
end

-- ends the emote
local function stopEmote()
	stopTrack()
	report(nil)
	refresh()
end

-- the Animation a slice plays: a custom emote's (a Kit.Npc.Anim id), or a default emote's, one of the Animation
-- children of the StringValue named for it in the character's Animate script (none, or no Animate script: nil)
local function animationOf(slice: Slice, character: Instance): Animation?
	if slice.id ~= nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. slice.id
		return animation
	end
	local animate = character:FindFirstChild(ROBLOX.Animate)
	local entry = if animate ~= nil then animate:FindFirstChild(slice.emote) else nil
	local options: { Animation } = {}
	if entry ~= nil then
		for _, child in entry:GetChildren() do
			if child:IsA("Animation") then
				table.insert(options, child)
			end
		end
	end
	if #options == 0 then
		warnOnce("the character's Animate script has no " .. tostring(slice.emote) .. " animation, so it doesn't play")
		return nil
	end
	return options[math.random(#options)]
end

-- the track a slice plays on, loaded on first use (once per animation id) and looped as the List says
local function trackOf(slice: Slice, character: Instance, loader: Animator): AnimationTrack?
	local animation = animationOf(slice, character)
	if animation == nil then
		return nil
	end
	local loaded: AnimationTrack? = tracks[animation.AnimationId]
	local track: AnimationTrack
	if loaded ~= nil then
		track = loaded
	else
		track = loader:LoadAnimation(animation)
		track.Priority = PRIORITY
		tracks[animation.AnimationId] = track
	end
	track.Looped = slice.loop == true
	return track
end

local latest: {}? = nil -- the newest play call's token: an older call that yielded (LoadAnimation, the load's wait) in
-- between gives up
local asked: LatestReply.Stream<Slice> = LatestReply.new() -- CHEERS TO ALL waiting on the server's Cheers reply; a newer pick or a respawn clears it

-- plays a slice; the one before it stops. One that doesn't play (warned) reports no emote; one a newer pick or a
-- respawn took over reports nothing, as the newer one does
local function play(slice: Slice)
	LatestReply.clear(asked)
	stopTrack()
	refresh()
	local who, loader = humanoid, animator
	local character = if who ~= nil then who.Parent else nil
	if who == nil or loader == nil or character == nil then
		warnOnce("an emote picked with no character bound doesn't play")
		report(nil)
		return
	end
	-- no emote while seated, jumping, falling or dead: the states that end one
	if STOP_STATES[who:GetState()] == true then
		warnOnce("an emote picked while seated, jumping, falling or dead doesn't play")
		report(nil)
		return
	end
	local token = {}
	latest = token
	local track = trackOf(slice, character, loader)
	-- a newer pick or a respawn while it loaded takes over: this one is no longer wanted
	if latest ~= token or humanoid ~= who then
		return
	elseif track == nil then
		report(nil) -- no animation for it (animationOf warned)
		return
	end
	if not DancePlay.loaded(track, LOAD_WAIT) then
		warnOnce("an emote's animation did not load within LoadWait, so it plays as it loads")
	end
	if latest ~= token or humanoid ~= who then
		return
	end
	if STOP_STATES[who:GetState()] == true then
		warnOnce("an emote whose character sat, jumped, fell or died while it loaded doesn't play")
		report(nil)
		return
	end
	track:Play(FADE)
	current, playing = track, slice
	report(if slice.key ~= nil then slice.key else slice.emote)
	-- fires once, when this track stops (stopEmote, its end or the character's Animator going)
	track.Stopped:Once(function()
		if current == track then
			stopEmote()
		end
	end)
	refresh()
end

local function unbind()
	latest = nil
	LatestReply.clear(asked)
	stopEmote()
	poses.unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(tracks)
	humanoid, animator, root = nil, nil, nil
end

local function bind(character: Model)
	unbind()
	local who = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	local loader = who:WaitForChild(ROBLOX.Animator) :: Animator
	animator = loader
	root = character:WaitForChild(ROBLOX.HumanoidRootPart) :: BasePart
	humanoid = who
	poses.bind(character, who, loader)
	table.insert(
		connections,
		who.StateChanged:Connect(function(_, state)
			if STOP_STATES[state] == true then
				stopEmote()
			end
		end)
	)
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function()
			local part = root
			if current ~= nil and part ~= nil then
				local v = part.AssemblyLinearVelocity
				if math.sqrt(v.X * v.X + v.Z * v.Z) > STOP_SPEED then -- the flat speed, with no Vector2 made per frame
					stopEmote()
				end
			end
		end)
	)
end

-- CHEERS TO ALL asks the server first (Cheers): with a drink out the real glass is raised through the food's toast
-- (reply Glass: nothing plays here, the toast plays the raise), else the emote plays as it is (Empty), the empty-hand
-- version. Only the newest ask's reply plays
local function askCheers(slice: Slice)
	latest = nil
	stopTrack()
	refresh()
	remotes.cheers:FireServer(LatestReply.send(asked, slice))
end
keep(remotes.cheers.OnClientEvent:Connect(function(reply: unknown, id: unknown)
	local slice = LatestReply.take(asked, id)
	if slice == nil then
		return -- a newer pick or a respawn took over since the ask: nothing of this one is wanted
	elseif reply == N.Cheers.Empty then
		task.spawn(play, slice)
		return
	elseif reply ~= N.Cheers.Glass then
		warnOnce("a Cheers reply that is neither Glass nor Empty plays nothing")
	end
	report(nil) -- the toast raises the glass, no emote: a drink stays in hand anyway
end))

local function iconOf(slice: Slice, locked: boolean): string?
	if locked then
		return E.LockIcon
	elseif slice.pose ~= nil then
		return E.PoseIcon
	end
	local key = if slice.key ~= nil then slice.key else slice.emote
	local glyph = if key ~= nil then ICONS[key] else nil
	if glyph == nil then
		warnOnce("Kit.Emotes.Icons names no icon for " .. tostring(key) .. ", so its chip shows its name alone")
	end
	return glyph
end
local function choose(slice: Slice)
	if slice ~= nil then
		LatestReply.clear(asked)
	end
	-- a pose: played, swapped or stopped (closing the wheel), or refused with a warning (the wheel stays open)
	if slice ~= nil and slice.pose ~= nil then
		if poses.pick(slice.pose) then
			edge.close()
		end
		return
	end
	edge.close()
	if slice ~= nil then
		if not playable(slice) then
			ProfileState.openShop(slice.item)
		elseif slice == playing then
			stopEmote()
		elseif slice.key == CHEERS_EMOTE then
			askCheers(slice)
		else
			task.spawn(play, slice)
		end
	end
end
local function turn(by: number)
	if not poses.seated() then
		pageIndex = EmotePages.step(pageIndex, #pages, by)
	end
	showPage()
end
function showPage()
	local seated: EmotePages.Page? = nil
	if poses.seated() then
		local src = poses.page()
		local slices: { EmotePages.Slice } = {}
		for _, s in src.slices do
			table.insert(slices, { group = src.group.key, pose = s.pose, name = s.name, short = s.short, id = s.id })
		end
		seated = { group = src.group, slices = slices }
	end
	local keys = seated == nil and UserInputService.KeyboardEnabled and #pages > 1
	chosen:set(EmoteSheet.wheel({
		title = TITLE,
		tag = if keys then E.PageBackKey .. " / " .. E.PageNextKey else nil,
		pages = pages,
		index = pageIndex,
		seated = seated,
		short = SHORT_NAMES,
		icon = function(slice)
			return iconOf(slice, false)
		end,
		active = function(slice)
			return slice == playing or (slice.pose ~= nil and slice.pose == poses.playing())
		end,
		playable = playable,
		choose = choose,
		turn = turn,
	}))
end
-- the page keys, bound while the wheel is open one step over Roblox's High actions, and sunk: while it is open, Q and E
-- turn its page, ahead of any action bound to them at a lower priority
local PAGE_PRIORITY = Enum.ContextActionPriority.High.Value + 1
local function shortcut(): boolean
	return Sheet.shortcut(GuiService.MenuIsOpen, UserInputService:GetFocusedTextBox() ~= nil)
end
local function pageKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not shortcut() then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		turn(if input.KeyCode == PAGE_BACK then -1 else 1)
	end
	return Enum.ContextActionResult.Sink
end

local function setOpen(open: boolean)
	opened = open
	EdgeDisc.lit(edgeDisc, open)
	if open then
		showPage()
	end
	if open and PAGE_BACK ~= nil and PAGE_NEXT ~= nil then
		ContextActionService:BindActionAtPriority(N.Action.Page, pageKey, false, PAGE_PRIORITY, PAGE_BACK, PAGE_NEXT)
	else
		ContextActionService:UnbindAction(N.Action.Page)
	end
end
edge = MoonEdge.mount(scope, {
	player = player,
	gui = gui,
	name = SELF,
	disc = edgeDisc.root,
	page = chosen,
	spacing = SPACING,
	onOpen = setOpen,
	art = function() end,
})
local KEY = enumItem(Enum.KeyCode, cfg(N.Attr.Key))
keep(UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == KEY and shortcut() then
		edge.toggle()
	end
end))

-- each State: an emote the player can no longer use stops; the open wheel redraws its page
keep(ProfileState.changed:Connect(function()
	if playing ~= nil and not playable(playing) then
		stopEmote()
	end
	if opened then
		showPage()
	end
end))

-- the character sat, stood or picked something up, or a pose started or ended: the open wheel redraws its page
keep(poses.changed:Connect(function()
	if opened then
		showPage()
	else
		refresh()
	end
end))

keep(player.CharacterAdded:Connect(bind))
keep(player.CharacterRemoving:Connect(function()
	unbind()
	edge.close()
end))
keep(script.Destroying:Connect(function()
	for _, c in scriptConnections do
		c:Disconnect()
	end
	table.clear(scriptConnections)
	ContextActionService:UnbindAction(N.Action.Page)
	edge.close()
	EdgeDisc.destroy(edgeDisc)
	Fusion.doCleanup(scope)
	unbind()
	poses.destroy()
end))
if player.Character ~= nil then
	task.spawn(bind, player.Character)
end
