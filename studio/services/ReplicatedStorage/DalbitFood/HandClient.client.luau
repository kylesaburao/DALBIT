--!strict
-- The hand on each client (phase 6b3-A, sub-tasks A1 to A4; brief 22 item 43's hand round; contract
-- docs/detail-notes/6b/interfaces.md "6b3" C1 to C3). Thin wiring over the pure helpers: HandAim (where the hand is),
-- HandTarget (what it would take or touch), HandGlow (what glows), HandIntent (the act a click or tap makes), HandTap
-- (the phone), HandInterp (others' hands), HandArm (which arm, the lean, a pause), and the glue modules HandScene (the
-- table read from the place), HandRig (the IK arm) and HandOutline (the glows and the ghost). Every value is
-- Kit.Food.Hand's; every name Hand's, Spots' or Kit's.
--   On while the character's Hand.ATTR.HandOn is true (the server sets it from the seat at any table, spots or none, or
-- on foot from an item you may pick in reach or something held), on the table Hand.ATTR.HandKey names (started again
-- when it changes). With HandOn and no HandKey you are on foot (HandStand; the user, 2026-11-01): the scene is every
-- table in reach (HandScene's standing scene), the hover is the cursor's ray alone (the item it hits, or holding, a glass
-- to pour into or the listed spot nearest its hit point), a right click puts the held item on the free spot nearest you
-- (else Return; the water bottle always Returns; a refused Place is followed by the Return, HandStand.retry), and the arm
-- keeps the walk's swing, reaching only on a click (out and back over StandReachTime) and carrying a held item at chest
-- height (Kit.Food.Hand.Carry). Its aim goes out as the reach point with the reach's share as the lean, and others'
-- standing arms play it from their own chest (HandStand.otherPulse). It may take any item HandScene lets it
-- (HandRules.mayPick: everything but another table group's, within reach). Then:
-- the cursor decides what is hovered and clicked: the item its ray is on (HandTarget.under: the ray's hit, else the
-- topmost footprint at its point on the table, else nothing), or holding something (HandTarget.heldUnder) the glass
-- under it while the held kind pours (outlined, and a click pours into it), else the spot under its point; your head is
-- no target (brief 37 answer 8: a bite or sip is a tool's). Over UI nothing is targeted;
-- in photo mode (Kit.PhotoMode.Attribute on the LocalPlayer; InputGate) nothing is targeted, nothing glows, no ghost shows
-- and no press, tap or right click acts, as over UI; so too while a work tool is out (WorkStandDown: a Tool whose
-- Kit.Food.Tools.GearAttribute is ToolNames.GEAR.Work; the work client has the press);
-- the mouse icon always stays shown. An IKControl on the right arm (LEFT-HANDED in SETTINGS: the left) rests low over
-- your plate while the cursor is on nothing usable, and eases toward what it is on while that is usable and in reach
-- (an item to take, or holding something a spot that takes it), inside the shoulder's cone (HandSeatArm,
-- HandArmRules); the hand hovers over what is under it and freezes over UI. While Hand.ATTR.HandPause (a server time) is ahead, an animation has the arm: the IK lets go and the target
-- holds, then eases back in over PauseEase. Clicks and taps send Remotes.Hand (seq, act, ...);
-- Remotes.HandResult (seq, ok, reason) answers, Missed with the chopsticks' snap and its click, Spot with the soft tick,
-- except a drink's: a held glass or bottle clicked onto a full spot does nothing (brief 37 answer 138), so a spot the
-- client knows is full sends nothing (HandIntent, hit.full) and a drink's clicked Place refused Spot plays nothing.
-- The held water bottle clicked on your grill or your stew pot sends Douse or StewWater (HandTarget.splashAt; the server
-- judges whether a flare burns or the pot takes water). A click on nothing sends nothing and plays nothing (a soju or beer bottle's swig is its tool's, brief 37 answer 148).
-- Holding the water bottle or with a bottle tool out, another diner's held-out glass tool it pours into glows
-- (HandTools.pourGlow, answer 55). The toast key is FoodClient's alone (one sender).
--   With a food or drink tool out (brief 37), HandTools has the press first (ToolIntent: a bite or sip, a put back, a
-- fold, a mix, the grill, the scrap dish; the water bottle's pick and a pour come back as the hand's act),
-- the hover (the tabletop ring and the ghost of the Tool's model) and a bite's or sip's gesture, while which the IK lets
-- go; on foot a tool out carries nothing and the arm plays only a click's reach (the server's hold pose has the arm);
-- seated, with a tool out or not, the arm rests and reaches on hover (HandSeatArm), and others' arms play it so too.
-- With the seated CHOPSTICKS or SCISSORS out (HandTools.seated, brief 74 item 35) the hand is the empty hand:
-- HandIntent loads food or cuts.
-- The smoothed target goes out on the unreliable Remotes.HandAim at SendRate, only when moved; others' hands come
-- back on it (character, target, lean) and play Delay behind on their own local IK arm.
--   The server side of these remotes is 6b3-B's: until it exists each remote's absence warns once and nothing errors.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.HandClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

-- the modules beside this script, in ReplicatedStorage.DalbitFood with it, and the clients' copy of Kit
-- (ReplicatedStorage.DalbitShared.Kit; the names are PlaceNames' Shared and Kit)
local folder = script.Parent
local Hand = require("./Hand")
local Spots = require("./Spots")
local HandRules = require("./HandRules")
local HandAim = require("./HandAim")
local HandTarget = require("./HandTarget")
local HandGlow = require("./HandGlow")
local HandIntent = require("./HandIntent")
local HandTap = require("./HandTap")
local HandInterp = require("./HandInterp")
local HandArm = require("./HandArm")
local HandScene = require("./HandScene")
local HandStand = require("./HandStand")
local HandRig = require("./HandRig")
local HandSeatArm = require("./HandSeatArm")
local HandOutline = require("./HandOutline")
local HandTools = require("./HandTools")
local ToolIntent = require("./ToolIntent")
local Interact = require("./Interact")
local Scope = require("./Scope")
local InputGate = require("./InputGate")
local WorkStandDown = require("./WorkStandDown")
local SHARED = table.freeze({ Folder = "DalbitShared", Kit = "Kit" })
type Kit = typeof(require(ReplicatedStorage.DalbitShared.Kit)) -- a type only, never run
local Kit = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.Kit)) :: Kit

local T = Kit.Food.Hand
local E = Kit.Food.Eat
local ATTR, ACT, REASON = Hand.ATTR, Hand.ACT, Hand.REASON
local PHOTO = Kit.PhotoMode.Attribute
local player = Players.LocalPlayer

local HUMANOID, SEAT_PART = "Humanoid", "SeatPart" -- the class and the property the hand's table follows
local REMOTE_EVENT, UNRELIABLE = "RemoteEvent", "UnreliableRemoteEvent"

-- ---------------------------------------------------------------- remotes, guarded until 6b3-B's server lands

local session = Scope.new() -- the script's own lifetime
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, why: string)
	if warned[key] ~= true then
		warned[key] = true
		warn("HandClient: " .. why)
	end
end

local function remote(name: string, class: string): Instance?
	local remotes = folder:FindFirstChild(E.RemotesName)
	local r = if remotes ~= nil then remotes:FindFirstChild(name) else nil
	if r == nil or not r:IsA(class) then
		warnOnce(name, "no Remotes." .. name .. " (" .. class .. ") yet: the hand's server side is 6b3-B's")
		return nil
	end
	return r
end

-- a remote's OnClientEvent: a RemoteEvent's or an UnreliableRemoteEvent's
local function clientEvent(r: Instance): RBXScriptSignal?
	if r:IsA(REMOTE_EVENT) then
		return (r :: RemoteEvent).OnClientEvent
	elseif r:IsA(UNRELIABLE) then
		return (r :: UnreliableRemoteEvent).OnClientEvent
	end
	return nil
end

-- connects fn to the remote's OnClientEvent once the remote is there (now, or when the server makes it)
local function listen(name: string, class: string, fn: (...any) -> ())
	local function try(): boolean
		local remotes = folder:FindFirstChild(E.RemotesName)
		local r = if remotes ~= nil then remotes:FindFirstChild(name) else nil
		local event = if r ~= nil and r:IsA(class) then clientEvent(r) else nil
		if event ~= nil then
			session:add(event:Connect(fn))
			return true
		end
		return false
	end
	if try() then
		return
	end
	warnOnce(name, "no Remotes." .. name .. " (" .. class .. ") yet: listening for it")
	local watch: RBXScriptConnection? = nil
	watch = session:add(folder.DescendantAdded:Connect(function(d)
		if d.Name == name and try() and watch ~= nil then
			watch:Disconnect()
		end
	end))
end

-- ---------------------------------------------------------------- sounds (named Kit.Sound.Assets entries)

local sounds: { [string]: Sound } = {}
-- the key's Sound, made once under SoundService; nil (warned once) while Kit names no asset for it
local function soundFor(key: string): Sound?
	local existing: Sound? = sounds[key]
	if existing ~= nil then
		return existing
	end
	local asset = Kit.Sound.Assets[key]
	if asset == nil then
		warnOnce(key, "no Kit.Sound.Assets." .. key .. ": silent")
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. asset.id
	s.Volume = asset.volume
	if asset.speed ~= nil then
		s.PlaybackSpeed = asset.speed
	end
	s.Parent = SoundService
	sounds[key] = s
	session:add(s)
	return s
end

local function play(key: string)
	local s = soundFor(key)
	if s ~= nil then
		SoundService:PlayLocalSound(s)
	end
end

-- the food and drink tools' presses, hover and gestures (brief 37)
local tools = HandTools.new({ Kit = Kit, play = play, remote = remote, listen = listen, session = session })

-- ---------------------------------------------------------------- the own hand

type Life = {
	scope: Scope.Scope,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	scene: HandScene.Scene,
	rig: HandRig.Rig,
	arm: HandSeatArm.Arm, -- seated: rest, or reach toward what is usable
	outline: HandOutline.Outline,
	aim: HandAim.State,
	input: HandAim.Input,
	sender: HandInterp.Sender,
	levels: HandGlow.Levels, -- the spots' levels to fade toward
	shown: HandGlow.Levels, -- the spots' levels shown now
	pick: HandTarget.Pickable?,
	pickShown: number,
	hovered: Spots.Spot?,
	landing: Spots.Point?,
	pouring: boolean,
	scanDue: number,
	rightAt: number,
	rightFrom: Vector2,
	ray: Ray?, -- the cursor's (a phone's: the last tap's) camera ray, in world space
	rayPick: HandTarget.Pickable?, -- the pickable that ray hits first, and where (rayPoint)
	rayPoint: Vector3?,
	rayHit: Instance?, -- the part that ray hits first
	pourTo: Instance?, -- holding a bottle: the held-out glass it would pour into (HandTools.pourGlow)
	standing: boolean, -- on foot: the scene has no table (HandStand)
	torso: BasePart?, -- the chest a held item rides at on foot
	side: number, -- HandStand.carrySide's
	reachLeft: number, -- on foot: the click's reach's seconds to go
	reachTo: Vector3, -- and where it reaches
	putBackSeq: number?, -- on foot: the seq of the right click's Place waiting on its HandResult (HandStand.retry)
	placeSeq: number?, -- the seq of the last click's Place of a drink: refused Spot, it plays no tick (answer 138)
	uiUnder: boolean, -- the mouse's last move was over UI (input.overUi adds photo mode to it)
	still: boolean, -- photo mode or a work tool out stands the hand down (reaches): no target, no glow, no ghost
}

local life: Life? = nil
local seq = 0
local limiter = Interact.limiter(T.Gaps)
local touchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

-- whether an input reaches the table: no UI took it, photo mode is off (InputGate) and no work tool is out
local function reaches(processed: boolean): boolean
	return InputGate.reaches(processed, player:GetAttribute(PHOTO))
		and not WorkStandDown.out(player.Character, Kit.Food.Tools.GearAttribute)
end

local function heldState(l: Life): HandIntent.HeldState
	local kind = l.character:GetAttribute(ATTR.HeldKind)
	return { kind = if type(kind) == "string" then kind else nil, tool = tools.seated(l.character) }
end

local function part(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p ~= nil and p:IsA("BasePart") then p else nil
end

-- whether a character's hand holds something of its own (HandRules.holdsFood: a hand item, not a photocard)
local function holds(character: Model): boolean
	local kind = character:GetAttribute(ATTR.HeldKind)
	return HandRules.holdsFood(if type(kind) == "string" then kind else nil)
end

-- on foot: where a held item rides, at the chest on the hand's side (Kit.Food.Hand.Carry)
local function carryPoint(torso: BasePart, side: number): Vector3
	local c = T.Carry
	return torso.CFrame:PointToWorldSpace(Vector3.new(side * c.Side, c.Up, -c.Ahead))
end

local raycast = RaycastParams.new()
raycast.FilterType = Enum.RaycastFilterType.Exclude

-- an input's position as a viewport point, the one space every ray here starts from (Camera:ViewportPointToRay and
-- GetMouseLocation). InputObject.Position and TouchTap positions are screen points, without the GUI inset (the top bar)
-- that a viewport point counts, so a point from either is shifted by the inset once, here.
local function viewportPoint(position: Vector2 | Vector3): Vector2
	local inset = GuiService:GetGuiInset()
	return Vector2.new(position.X + inset.X, position.Y + inset.Y)
end

-- the cursor's ray at a viewport point (l.ray) and its point on the table top (input.hit, x, z), in the table's frame
local function aimAt(l: Life, at: Vector2)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	l.ray = ray
	local ox, oy, oz = l.scene:toLocal(ray.Origin)
	local d = l.scene.frame:VectorToObjectSpace(ray.Direction)
	local hit, x, z = HandAim.planeHit(ox, oy, oz, d.X, d.Y, d.Z)
	l.input.hit, l.input.x, l.input.z = hit, x, z
end

-- the top of what is under the hand's target (over the table top, 0 for the bare top)
local function probe(l: Life): number
	raycast.FilterDescendantsInstances = { l.character, l.outline.folder }
	local from = l.scene:toWorld(l.aim.tx, T.ProbeHeight, l.aim.tz)
	local result = workspace:Raycast(from, l.scene.frame.UpVector * -(T.ProbeHeight + T.MaxLift), raycast)
	if result == nil then
		return 0
	end
	local _, y = l.scene:toLocal(result.Position)
	return y
end

-- the pickable the cursor's ray hits first, and where (l.rayPick, l.rayPoint)
local function cursorHit(l: Life): RaycastResult?
	local ray = l.ray
	if ray == nil then
		return nil
	end
	raycast.FilterDescendantsInstances = { l.character, l.outline.folder }
	return workspace:Raycast(ray.Origin, ray.Direction * E.ClickRange, raycast)
end

local function castCursor(l: Life)
	local result = cursorHit(l)
	if result ~= nil then
		l.rayPick, l.rayPoint, l.rayHit = l.scene:pickableOf(result.Instance), result.Position, result.Instance
	end
end

-- holding kind: the glass under the cursor (a pourer's), or the spot under its point (the mouth is no target: brief 37
-- answer 8, a bite is a tool's)
local function targetHeld(l: Life, kind: string, x: number, z: number, inside: boolean)
	if HandTarget.POURS[kind] == true then
		castCursor(l)
	end
	local s = l.scene
	l.pick, l.hovered, l.landing =
		HandTarget.heldUnder(s.pickables, l.rayPick, x, z, inside, s.spots, s.standing, kind, T.SpotRadius)
end

-- what the cursor is on: the pick empty-handed; holding something, targetHeld's
local function targetCursor(l: Life, kind: string?)
	l.pick, l.hovered, l.landing = nil, nil, nil
	l.rayPick, l.rayPoint, l.rayHit = nil, nil, nil
	if l.input.overUi then
		return -- over UI nothing is targeted
	end
	local x, z = l.input.x, l.input.z
	local inside = false
	if l.input.hit then
		local _, _, isIn = HandAim.clamp(l.scene.rect, x, z)
		inside = isIn
	end
	if kind == nil then
		castCursor(l)
		l.pick = HandTarget.under(l.scene.pickables, l.rayPick, x, z, inside)
		return
	end
	targetHeld(l, kind, x, z, inside)
end

-- on foot: the cursor's ray alone (HandStand.target)
local function targetStanding(l: Life, kind: string?)
	l.pick, l.hovered, l.landing = nil, nil, nil
	l.rayPick, l.rayPoint, l.rayHit = nil, nil, nil
	if l.input.overUi or l.ray == nil then
		return -- over UI nothing is targeted
	end
	castCursor(l)
	local point = l.rayPoint
	local at: Spots.Point? = if point ~= nil then { x = point.X, z = point.Z } else nil
	local s = l.scene
	l.pick, l.hovered, l.landing = HandStand.target(kind, l.rayPick, at, s.spots, s.standing, T.SpotRadius)
end

-- your place's table (Setting's Dine folder, Kit.Food.Place.KeyAttribute), or nil with no place
local function placeKey(): string?
	local dine = player:FindFirstChild(Kit.Food.Place.DineFolder)
	local key = if dine ~= nil then dine:GetAttribute(Kit.Food.Place.KeyAttribute) else nil
	return if type(key) == "string" then key else nil
end

-- what the hand would take or touch now, and the glows' levels for it
local function scan(l: Life)
	local seat = l.humanoid.SeatPart
	local place = placeKey()
	l.scene:refresh(l.character, seat, place)
	l.still = not reaches(false)
	l.input.overUi = l.uiUnder or l.still
	if not touchOnly then
		aimAt(l, UserInputService:GetMouseLocation()) -- a phone keeps its last tap's ray
	end
	-- with a tool out the hand targets as empty-handed, and HandTools gives the hover, the glows' kind and the ghost
	local tool = tools.out(l.character)
	local kind = if tool ~= nil then nil else heldState(l).kind
	if l.standing then
		targetStanding(l, kind)
	else
		l.input.under = probe(l)
		local sx, _, sz = l.scene:toLocal(l.root.Position)
		l.input.sx, l.input.sz = sx, sz
		targetCursor(l, kind)
	end
	l.pourTo = if l.pick == nil then tools.pourGlow(l.character, l.rayHit) else nil
	local glowKind, heldModel = tools.hover(l, kind, l.character:FindFirstChild(E.HeldName))
	local reachTo = HandSeatArm.targetOf(l.scene, l.pick, l.hovered, l.landing)
	l.arm:aim(reachTo, reachTo ~= nil and not l.still)
	local dark = touchOnly or l.still -- a phone shows no hover; photo mode shows nothing
	HandGlow.spots(l.levels, if dark then nil else glowKind, l.scene.spots, l.hovered, l.scene.standing, T)
	local landing, hovered = l.landing, l.hovered
	local preview = l.outline:ghost(
		if heldModel ~= nil and heldModel:IsA("Model") and not dark then heldModel else nil,
		if landing ~= nil and hovered ~= nil then CFrame.new(l.scene:landingWorld(hovered, landing)) else nil
	)
	local show = not dark and not l.input.overUi and HandGlow.ring(if tool ~= nil then tool.kind else kind, preview)
	local hit = if show and not l.standing and kind ~= nil and not HandTarget.POURS[kind] then cursorHit(l) else nil
	tools.ring(l, place, if hit ~= nil then hit.Position elseif show then l.rayPoint else nil)
end

-- photo mode: every glow off at once, none fading in the shot
local function clearGlows(l: Life)
	l.pickShown = 0
	l.outline:pick(nil, 0)
	for id in l.shown do
		l.shown[id] = 0
		l.outline:spot(id, l.scene.spotConfig[id], 0)
	end
end

-- the glows' fades, each frame (no allocation: the levels' tables are reused)
local function fadeGlows(l: Life, dt: number)
	if l.still then
		clearGlows(l)
		return
	end
	local kind = l.character:GetAttribute(ATTR.HeldKind)
	local p = l.pick
	local glowing = if p ~= nil then l.scene.shownOf[p] else l.pourTo -- a near grill piece's meat, not its hidden slab
	local pickTarget =
		HandGlow.pickLevel(if type(kind) == "string" then kind else nil, glowing ~= nil and not touchOnly, T)
	l.pickShown = HandGlow.fade(l.pickShown, pickTarget, dt, T)
	l.outline:pick(glowing, l.pickShown)
	for id, shown in l.shown do
		local v = HandGlow.fade(shown, l.levels[id] or 0, dt, T)
		l.shown[id] = v
		l.outline:spot(id, l.scene.spotConfig[id], v)
	end
	for id, level in l.levels do
		if l.shown[id] == nil then
			l.shown[id] = 0
			l.outline:spot(id, l.scene.spotConfig[id], HandGlow.fade(0, level, dt, T))
		end
	end
end

local function sendAim(world: Vector3, lean: number)
	local r = remote(Hand.REMOTE.HandAim, UNRELIABLE)
	if r ~= nil then
		(r :: UnreliableRemoteEvent):FireServer(world, lean)
	end
end

-- on foot: the arm keeps the walk's swing until a click reaches, and carries a held item at the chest (HandStand.arm);
-- the reach point goes out with the reach's share as the lean
local function frameStanding(l: Life, dt: number, pause: number)
	l.reachLeft = math.max(0, l.reachLeft - dt)
	local pulse = HandStand.pulse(l.reachLeft, T)
	-- a tool out carries nothing: the server's hold pose has the arm (the click's reach still plays)
	local weight, toward = HandStand.arm(holds(l.character) and not tools.holdsTool(l.character), pulse)
	l.rig:weight(weight * pause)
	local to, torso = l.reachTo, l.torso
	local carry = if torso ~= nil then carryPoint(torso, l.side) else to
	l.rig:set(carry:Lerp(to, toward), 0)
	if HandInterp.shouldSend(l.sender, os.clock(), to.X, to.Y, to.Z, pulse, T.SendRate, T.MinMove) then
		sendAim(to, pulse)
	end
end

local function frame(l: Life, dt: number)
	local now = workspace:GetServerTimeNow()
	local w = HandArm.pauseWeight(now, l.character:GetAttribute(ATTR.HandPause), T.PauseEase)
	w = math.min(w, HandArm.pauseWeight(now, tools.pausedUntil(), T.PauseEase)) -- a tool's bite or sip has the arm
	if l.standing then
		frameStanding(l, dt, w)
		fadeGlows(l, dt)
		return
	end
	l.rig:weight(w)
	if w >= 1 then
		HandAim.step(l.aim, l.input, l.scene.rect, dt, T)
	end
	local world, lean = l.arm:step(l.aim, dt)
	l.rig:set(world, lean)
	fadeGlows(l, dt)
	if HandInterp.shouldSend(l.sender, os.clock(), world.X, world.Y, world.Z, lean, T.SendRate, T.MinMove) then
		sendAim(world, lean)
	end
end

-- ---------------------------------------------------------------- acts

-- sends an intent's act on Remotes.Hand: the seq it went with, or nil when nothing went
local function send(l: Life, intent: HandIntent.Intent): number?
	local act = intent.act
	if act == nil then
		if intent.tick then
			play(T.Sounds.Spot)
		end
		return nil
	end
	-- the act's gap (Kit.Food.Hand.Gaps): a double click never sends twice; the server holds the same gaps
	if not limiter.allow(player, act, os.clock()) then
		return nil
	end
	local r = remote(Hand.REMOTE.Hand, REMOTE_EVENT)
	if r == nil then
		return nil
	end
	seq += 1
	local ev = r :: RemoteEvent
	if act == ACT.Pick then
		ev:FireServer(seq, act, intent.key, intent.id, intent.pieceId)
	elseif act == ACT.Place then
		local at = intent.at
		ev:FireServer(seq, act, intent.key, intent.id, if at ~= nil then l.scene:toWorld(at.x, 0, at.z) else nil)
	elseif act == ACT.Feed then
		ev:FireServer(seq, act, intent.diner)
	elseif act == ACT.Cut then
		ev:FireServer(seq, act, intent.key, intent.pieceId, intent.cut)
	elseif act == ACT.PourBegin or act == ACT.Dip or act == ACT.Wrap or act == ACT.Douse or act == ACT.StewWater then
		ev:FireServer(seq, act, intent.key, intent.id)
	else
		ev:FireServer(seq, act)
	end
	if act == ACT.Pick or act == ACT.Place then
		HandAim.dip(l.aim, T)
	end
	l.pouring = intent.pour or (l.pouring and act ~= ACT.PourEnd)
	return seq
end

-- another diner under a viewport point: their character, name, and whether they hold a glass
local function dinerAt(l: Life, at: Vector2, hit: HandIntent.Hit)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	raycast.FilterDescendantsInstances = { l.character, l.outline.folder }
	local result = workspace:Raycast(ray.Origin, ray.Direction * E.ClickRange, raycast)
	local model = tools.dinerOf(if result ~= nil then result.Instance else nil)
	if model == nil then
		return
	end
	local kind = model:GetAttribute(ATTR.HeldKind)
	hit.diner, hit.dinerName = model, model.Name
	hit.dinerGlass = type(kind) == "string" and HandTarget.GLASSES[kind] == true
end

-- the act the held water bottle makes where the cursor is (HandTarget.splashAt): its ray's pick, its point on the table
local function splashHere(l: Life): Hand.Act?
	local kind = heldState(l).kind
	if kind == nil or HandTarget.POURS[kind] ~= true then
		return nil
	end
	local x, z = l.input.x, l.input.z
	local _, _, inside = HandAim.clamp(l.scene.rect, x, z)
	return HandTarget.splashAt(l.scene.key, l.rayPick, l.scene.spots, x, z, l.input.hit and inside)
end

-- the hit for what the cursor is on now (after a fresh scan)
local function hitHere(l: Life, at: Vector2): HandIntent.Hit
	scan(l)
	local hit = HandIntent.emptyHit()
	hit.key, hit.item, hit.spot, hit.at = l.scene.key, l.pick, l.hovered, l.landing
	hit.splash = splashHere(l)
	local item = l.pick
	if item ~= nil then
		local kind = item.kind
		hit.glass = kind ~= nil and HandTarget.GLASSES[kind] == true
		local slab: Instance? = l.scene.modelOf[item]
		if item.pieceId ~= nil and slab ~= nil and slab:IsA("BasePart") then
			-- where the cursor is on the strip (its ray's hit, else its point on the table top), along the slab's
			-- longer side, X or Z
			local point = l.rayPoint
			local on = if l.rayPick == item and point ~= nil then point else l.scene:toWorld(l.input.x, 0, l.input.z)
			local rel = slab.CFrame:PointToObjectSpace(on)
			local alongX = slab.Size.X >= slab.Size.Z
			hit.cut = HandTarget.along(if alongX then rel.X else rel.Z, if alongX then slab.Size.X else slab.Size.Z)
		end
	end
	if hit.spot == nil and hit.item == nil then
		dinerAt(l, at, hit)
	end
	local spot = hit.spot
	hit.full = spot ~= nil and Spots.room(spot, l.scene.standing) <= 0
	if l.standing and spot ~= nil then
		-- on foot a spot is listed by Hand.ref(key, spotId): the act names its table and its own id
		local own = table.clone(spot)
		own.id = l.scene.spotId[spot.id] or spot.id
		hit.key, hit.spot = l.scene.spotKey[spot.id], own
	end
	return hit
end

-- on foot: the click's reach starts, out to `point` and back (HandStand.pulse)
local function reach(l: Life, point: Vector3?)
	if point ~= nil then
		l.reachTo, l.reachLeft = point, T.StandReachTime
	end
end

-- on foot: what a click reaches for (after hitHere's scan): the item, the spot's landing, else the ray's point
local function reachPoint(l: Life): Vector3?
	local pick, spot, landing = l.pick, l.hovered, l.landing
	local model = if pick ~= nil then l.scene.modelOf[pick] else nil
	if model ~= nil and model:IsA("PVInstance") then
		return (model :: PVInstance):GetPivot().Position
	end
	if spot ~= nil and landing ~= nil then
		return l.scene:landingWorld(spot, landing)
	end
	return l.rayPoint
end

-- a press: the tool out's (HandTools), else the hand's
local function press(l: Life, at: Vector2, input: ToolIntent.Input)
	local hit = hitHere(l, at)
	local handled, toolIntent = tools.press(l, hit.diner, input)
	local intent = if handled then toolIntent else HandIntent.press(heldState(l), hit)
	if intent == nil then
		return
	end
	local sent = send(l, intent)
	if intent.act == ACT.Place then
		local kind = heldState(l).kind
		l.placeSeq = if kind ~= nil and Hand.isDrink(kind :: Hand.ItemKind) then sent else nil
	end
	if l.standing and intent.act ~= nil then
		reach(l, reachPoint(l))
	end
end

-- a right click: the held item back; on foot onto the free spot nearest you that takes it, else back where it came from
-- (the water bottle always back where it came from); a Place sent on foot waits on its answer (HandStand.retry)
local function back(l: Life)
	local held = heldState(l)
	l.putBackSeq = nil
	if not l.standing then
		send(l, HandIntent.back(held))
		return
	end
	scan(l)
	local s, at = l.scene, l.root.Position
	local intent = HandStand.putBack(held, s.spots, s.standing, { x = at.X, z = at.Z }, s.spotKey, s.spotId)
	local sent = send(l, intent)
	if intent.act == ACT.Place then
		l.putBackSeq = sent
	end
end

-- a phone tap at a viewport point: the hand jumps to the tapped point and acts there
local function tap(l: Life, at: Vector2)
	if l.pouring then
		send(l, HandIntent.release(true))
		return
	end
	aimAt(l, at)
	l.arm:tapped(os.clock()) -- a tap has no hover: the arm reaches for TapHold, then rests
	if l.input.hit and not l.standing then
		local x, z = HandAim.clamp(l.scene.rect, l.input.x, l.input.z)
		HandTap.land(l.aim, x, z, l.input.under, T)
	end
	press(l, at, ToolIntent.INPUT.Tap)
end

-- ---------------------------------------------------------------- input

local function onInput(l: Life)
	l.scope:add(UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			l.uiUnder = processed
			l.input.overUi = not reaches(processed)
			if not l.input.overUi then
				aimAt(l, viewportPoint(input.Position))
			end
		end
	end))
	l.scope:add(UserInputService.InputBegan:Connect(function(input, processed)
		if not reaches(processed) then
			return -- a UI or photo mode has it
		end
		local at = viewportPoint(input.Position)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(l, at, ToolIntent.INPUT.Click)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			l.rightAt, l.rightFrom = os.clock(), at
		end
	end))
	l.scope:add(UserInputService.InputEnded:Connect(function(input)
		local at = viewportPoint(input.Position)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			send(l, HandIntent.release(l.pouring))
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			local quick = os.clock() - l.rightAt <= T.ReturnClickTime
			if quick and (at - l.rightFrom).Magnitude <= T.ReturnClickMove and reaches(false) then
				back(l)
			end
		end
	end))
	l.scope:add(UserInputService.TouchTap:Connect(function(positions, processed)
		if reaches(processed) and positions[1] ~= nil then
			tap(l, viewportPoint(positions[1]))
		end
	end))
end

-- ---------------------------------------------------------------- the hand's lifetime

-- the wait for your seat (see start), or nil
local seatWait: Scope.Scope? = nil

local function stop()
	local w = seatWait
	if w ~= nil then
		seatWait = nil
		w:clean()
	end
	local l = life
	if l == nil then
		return
	end
	life = nil
	l.scope:clean()
end

local function start(character: Model)
	stop()
	local humanoid = character:FindFirstChildOfClass(HUMANOID) :: Humanoid?
	local root = part(character, T.Root)
	if humanoid == nil or root == nil then
		return
	end
	-- the table the server put the hand on (Hand.ATTR.HandKey); seated before it is set, the nearest one with spots; on
	-- foot none: the standing scene (HandStand)
	local named = character:GetAttribute(ATTR.HandKey)
	local seat = humanoid.SeatPart
	local key: string? = if type(named) == "string" then named else nil
	if key == nil and seat ~= nil then
		key = HandScene.keyFor(root, seat, T)
		if key == nil then
			warnOnce("nokey", "HandOn at a seat with no table's spots near (C1): the hand stays off")
			return
		end
	end
	if key ~= nil and seat == nil and not HandScene.hasFrame(key, T) then
		-- HandOn and HandKey can reach this client before the seat does (a tablet place's frame is your seat's): start
		-- again once it has one, warning only if it never comes within SeatWait
		local wait = Scope.new()
		seatWait = wait
		wait:add(humanoid:GetPropertyChangedSignal(SEAT_PART):Connect(function()
			if humanoid.SeatPart ~= nil then
				start(character)
			end
		end))
		local waitKey = key
		-- no handle to cancel: a wait already ended (stop, or a new start) is no longer seatWait
		task.delay(T.SeatWait, function()
			if seatWait == wait then
				warn("HandClient: HandKey " .. waitKey .. " with no seat of yours after SeatWait: the hand stays off")
			end
		end)
		return
	end
	local scene = HandScene.new(key, seat, T)
	local chain = HandArm.chain(T.Arm, player:GetAttribute(T.LeftHandedAttr))
	local rig = HandRig.new(character, chain, T)
	if scene == nil or rig == nil then
		return
	end
	local scope = Scope.new()
	scope:add(function()
		rig:destroy()
	end)
	local outline = HandOutline.new(T)
	scope:add(function()
		outline:destroy()
	end)
	local l: Life = {
		scope = scope,
		character = character,
		humanoid = humanoid,
		root = root,
		scene = scene,
		rig = rig,
		arm = HandSeatArm.new(rig, root, scene, HandArm.side(T.Arm, chain), touchOnly, T.Seated),
		outline = outline,
		aim = HandAim.new(),
		input = { hit = false, x = 0, z = 0, overUi = false, under = 0, sx = 0, sz = 0 },
		sender = HandInterp.newSender(),
		levels = {},
		shown = {},
		pick = nil,
		pickShown = 0,
		hovered = nil,
		landing = nil,
		pouring = false,
		scanDue = 0,
		rightAt = -math.huge,
		rightFrom = Vector2.zero,
		ray = nil,
		rayPick = nil,
		rayPoint = nil,
		rayHit = nil,
		pourTo = nil,
		standing = key == nil,
		torso = part(character, T.UpperTorso),
		side = HandStand.carrySide(player:GetAttribute(T.LeftHandedAttr)),
		reachLeft = 0,
		reachTo = root.Position,
		uiUnder = false,
		still = false,
	}
	life = l
	scan(l)
	onInput(l)
	scope:add(RunService.RenderStepped:Connect(function(dt)
		frame(l, dt)
	end))
	scope:add(RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= l.scanDue then
			l.scanDue = now + 1 / T.ScanRate
			scan(l)
		end
	end))
	-- photo mode on or off: the targets and glows follow at once, not at the next scan
	scope:add(player:GetAttributeChangedSignal(PHOTO):Connect(function()
		scan(l)
	end))
	-- a new seat is a new table
	scope:add(humanoid:GetPropertyChangedSignal(SEAT_PART):Connect(function()
		start(character)
	end))
end

local function watch(character: Model)
	local charScope = Scope.new()
	local function update()
		if character:GetAttribute(ATTR.HandOn) == true then
			start(character)
		else
			stop()
		end
	end
	charScope:add(character:GetAttributeChangedSignal(ATTR.HandOn):Connect(update))
	-- another table while the hand stays on (from an Open table to a seat): the hand again on that table
	charScope:add(character:GetAttributeChangedSignal(ATTR.HandKey):Connect(update))
	-- LEFT-HANDED switched: the rig again on the other arm
	charScope:add(player:GetAttributeChangedSignal(T.LeftHandedAttr):Connect(update))
	charScope:add(character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			stop()
			charScope:clean()
		end
	end))
	update()
end

session:add(player.CharacterAdded:Connect(watch))
if player.Character ~= nil then
	task.spawn(watch, player.Character)
end

-- ---------------------------------------------------------------- results

listen(Hand.REMOTE.HandResult, REMOTE_EVENT, function(answered: any, ok: any, reason: any)
	local l = life
	-- a refused on-foot put back: the held item goes back where it came from instead, with no tick
	local retry = if l ~= nil then HandStand.retry(l.putBackSeq, answered, ok, heldState(l)) else nil
	if l ~= nil and answered == l.putBackSeq then
		l.putBackSeq = nil
	end
	if l ~= nil and retry ~= nil then
		local why = tostring(reason)
		warnOnce(
			ACT.Place .. why,
			"an on-foot put back's Place was refused (" .. why .. "): sent back where it came from"
		)
		send(l, retry)
		return
	end
	if ok == true then
		return
	end
	if reason == REASON.Missed then
		play(T.Sounds.Missed)
		if l ~= nil then
			HandAim.dip(l.aim, T) -- the chopsticks snap shut on air
		end
	elseif reason == REASON.Spot and l ~= nil and answered == l.placeSeq then
		-- a drink's clicked Place onto a spot the server found full: nothing happens (answer 138)
		warnOnce("fullSpot", "a drink's Place was refused Spot (the spot was full): no tick")
	elseif reason == REASON.Spot then
		play(T.Sounds.Spot)
	end
end)

-- ---------------------------------------------------------------- others' hands

-- lastAt: the server time of the newest sample (a standing reach is spent once it is stale)
type Other = { buffer: HandInterp.Buffer, arm: HandArm.Observer<HandRig.Rig>, scope: Scope.Scope, lastAt: number }
local others: { [Model]: Other } = {}

local function drop(character: Model)
	local o = others[character]
	if o ~= nil then
		others[character] = nil
		o.scope:clean()
	end
end

local function otherOf(character: Model): Other?
	local o = others[character]
	if o ~= nil then
		return o
	end
	local owner = Players:GetPlayerFromCharacter(character)
	local scope = Scope.new()
	local arm = HandArm.observe(T.Arm, function(chain: HandArm.Chain)
		return HandRig.new(character, chain, T)
	end, HandRig.destroy)
	scope:add(arm.stop)
	local function update()
		arm.update(if owner ~= nil then owner:GetAttribute(T.LeftHandedAttr) else nil)
	end
	if owner ~= nil then
		scope:add(owner:GetAttributeChangedSignal(T.LeftHandedAttr):Connect(update))
	end
	update()
	local made: Other = {
		buffer = HandInterp.newBuffer(T.Buffer),
		arm = arm,
		scope = scope,
		lastAt = -math.huge,
	}
	others[character] = made
	scope:add(character:GetAttributeChangedSignal(ATTR.HandOn):Connect(function()
		if character:GetAttribute(ATTR.HandOn) ~= true then
			drop(character)
		end
	end))
	scope:add(character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			drop(character)
		end
	end))
	return made
end

listen(Hand.REMOTE.HandAim, UNRELIABLE, function(character: any, target: any, lean: any, sentAt: any)
	if typeof(character) ~= "Instance" or not character:IsA("Model") or character == player.Character then
		return
	end
	if typeof(target) ~= "Vector3" or type(lean) ~= "number" or character:GetAttribute(ATTR.HandOn) ~= true then
		return
	end
	if type(sentAt) ~= "number" then
		return -- HandServer stamps every aim with its server time
	end
	local o = otherOf(character)
	if o ~= nil then
		-- by the server's send time (HandServer stamps it), so jitter in arrival doesn't wobble the arm
		HandInterp.push(o.buffer, sentAt, target.X, target.Y, target.Z, lean)
		o.lastAt = math.max(o.lastAt, sentAt)
	end
end)

-- another diner on foot (no HandKey): their arm from their own chest, reaching toward the sample by its lean
-- (HandStand.otherPulse, HandStand.arm)
local function otherStanding(
	character: Model,
	side: number,
	rig: HandRig.Rig,
	pause: number,
	to: Vector3,
	pulse: number
)
	local weight, toward = HandStand.arm(holds(character) and not tools.holdsTool(character), pulse)
	rig:weight(weight * pause)
	local torso = part(character, T.UpperTorso)
	local carry = if torso ~= nil then carryPoint(torso, side) else to
	rig:set(carry:Lerp(to, toward), 0)
end

session:add(RunService.RenderStepped:Connect(function()
	local serverNow = workspace:GetServerTimeNow()
	for character, o in others do
		local rig = o.arm.rig
		if rig ~= nil then
			local ok, x, y, z, lean = HandInterp.sample(o.buffer, serverNow, T.Delay)
			if ok then
				local pause = HandArm.pauseWeight(serverNow, character:GetAttribute(ATTR.HandPause), T.PauseEase)
				-- on foot: the standing arm's reach alone; seated, their arm as they send it (HandSeatArm's)
				if character:GetAttribute(ATTR.HandKey) == nil then
					local pulse = HandStand.otherPulse(lean, serverNow - o.lastAt, T)
					otherStanding(character, o.arm.side, rig, pause, Vector3.new(x, y, z), pulse)
				else
					rig:weight(pause)
					rig:set(Vector3.new(x, y, z), lean)
				end
			end
		end
	end
end))
