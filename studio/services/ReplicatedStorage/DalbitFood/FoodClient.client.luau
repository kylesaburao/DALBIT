--!strict
-- The food loop on each client (phase 6b1, decisions 2, 5, 6, 8, 9, 22, e; brief 22 A1 and A6): the meat's colour as it
-- cooks, the grill's smoke and sizzle, the player's clicks and keys, their gestures, and the toast's cue and clink.
-- Every value and name is Kit.Food.Eat's, read from the clients' Kit as the hand client does, except what
-- ServerScriptService.DalbitFood.Eat resolves and publishes on the Configuration ReplicatedStorage.DalbitFood.Eat
-- (Kit.Food.Eat.ConfigName): the gestures' ids (Anim_<act>) and Kit.Food.Grill as its GrillJson. The ramp is
-- ReplicatedStorage.DalbitFood.Tones (FoodModelKit.PART.Tones; FoodTone.fromAttributes). It makes no screen text.
-- Colour. Each grill piece is a slab Part under Workspace.DalbitFood/Grills/<GrillKey> carrying Grill.encode's
-- attributes; the server places and turns it, TableDetail (TableDetailClient) builds the meat on a near one, and this
-- colours only what TableDetail built and the slabs: each near piece's meat (TableDetail.live.pieces) has its parts
-- coloured by their FoodSide (1 or 2) and FoodRole with FoodTone.part at Grill.look's stages (the up side its top, the
-- down side its edge, on the server's clock), in the slab's meat class (MeatClassAttribute; the ramp's first class
-- where it has none); a slab with no meat on it takes its up side's tone, every frame within ColourRange of the camera
-- and every Kit.Food.Detail.ScanSeconds farther off. A slab is decoded once per attribute change, and a side's parts are
-- written only when that side's stage or fraction differs from the last it showed, or its meat model, parts or class
-- changed, or the ramp reloaded (ColourMemo): a side that is not cooking writes nothing.
-- Smoke and sizzle (client-local). For a grill with pieces near the camera, its table's Smoke ParticleEmitter (tagged
-- SmokeTag, run by the Ambient motion script, which sets its Rate only as it switches it on) runs at SmokeRate x
-- (1 + SmokeLift x Grill.smoke) and the table's sizzle fader (the AudioFader its SizzleRef ObjectValue names) at
-- SizzleSeated x (1 + SizzleLift x Grill.sizzle); when its last piece goes both are put back (the fader at SizzleSeated
-- while anyone sits at the table, SizzleRest otherwise, as SeatResponse sets it). A table with only one of the two runs
-- that one (a table built without smoke still sizzles); one with neither is warned once.
-- Clicks (Interact.click; Interact owns the intents, their names, the click targets and the limiter's keys), only while
-- the hand is off (the character's Hand.ATTR.HandOn unset: the hand client, HandClient, takes every click, tap and key
-- at a table, 6b3) and photo mode is off (InputGate, Kit.PhotoMode.Attribute on the LocalPlayer: a drag to look around
-- takes nothing): a mouse click or a tap on the world, within Reach (HandRules.reaches). A click on
-- a model TableDetail built (or a held copy) finds its TableKey and ItemId and the entry they name (TableItems.find); one
-- on a grill piece's slab or the meat on it (TableDetail.live.slabOf) finds the piece. A raw meat plate places a piece
-- (Grill ("place", key, id)), a piece on the grill flips it, or takes it to the player's plate once both sides are done
-- or it has burnt ("flip", "take"); a pick is the hand's alone (Remotes.Hand). Holding food or a glass, a click bites or
-- sips; holding a bottle, a click on another diner's glass pours. ToastModifier held, a click starts the toast with any
-- hand (brief 37 answer 32); DropKey puts the held item back. ToastKey starts the toast with any hand, the hand client
-- on or off (not in photo mode, as every key and click here): this script is its one sender. The server checks every act; the gesture (Grill, Eat,
-- Drink, Pour) plays at once on the player's own Animator, seated or not, at AnimPriority, once; never while the hand is
-- on (the IK hand is the motion, C2's keyed parts).
-- The toast. ToastCue (cueServerTime, centre, members, { anim, clink }): at the cue a player among the members raises
-- with ToastRaise (ToastRaiseL LEFT-HANDED; ToolAnim.raisesOwn, played by ToolAnimPlayer at Kit.Food.Tools.UsePriority,
-- above a tool's hold pose) for the house toast, or the cue's own gesture as sent (a visit's), and, standing still,
-- turns to face the centre (brief 37 answer 96: the raise goes toward the middle; seated, the seat keeps its facing).
-- Every client sounds the clink at the centre (an AudioPlayer wired to an AudioEmitter on a carrier part
-- of its own, rolling off as a table's sizzle, kept Clink.life seconds).
-- The pour for another: while this character's Hand.ATTR.Pouring names another diner's glass, the PourAssist loop
-- (Kit.Food.Eat.React.Clips, its Left key for LEFT-HANDED) plays; no Kit.Npc.Anim id for it means no clip.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.FoodClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ColourMemo = require("./ColourMemo")
local FoodModelKit = require("./FoodModelKit")
local FoodTone = require("./FoodTone")
local Grill = require("./Grill")
local Hand = require("./Hand")
local HandRules = require("./HandRules")
local InputGate = require("./InputGate")
local Interact = require("./Interact")
local Scope = require("./Scope")
local TableDetail = require("./TableDetail")
local TableItems = require("./TableItems")
local ToolAnim = require("./ToolAnim")
local ToolAnimPlayer = require("./ToolAnimPlayer")
-- the clients' copy of Kit (ReplicatedStorage.DalbitShared.Kit)
local SHARED = table.freeze({ Folder = "DalbitShared", Kit = "Kit" })
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit)) -- a type only, never run
local Kit = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.Kit)) :: KitT

local E, Detail = Kit.Food.Eat, Kit.Food.Detail
local PHOTO = Kit.PhotoMode.Attribute
-- Roblox's own names: the character's parts and the classes this script finds
local ROBLOX = table.freeze({
	Humanoid = "Humanoid",
	Animator = "Animator",
	RootPart = "HumanoidRootPart",
	BasePart = "BasePart",
	Model = "Model",
	Seat = "Seat",
	Emitter = "ParticleEmitter",
	ObjectValue = "ObjectValue",
	Fader = "AudioFader",
	AssetPrefix = "rbxassetid://",
})
local TARGET = Interact.TARGET
-- the part role a coloured part without one takes (FoodTone.part's base role), and the clink's carrier's name
local TONE_ROLE = "tone"
local CLINK_NAME = "ToastClink"
-- Eat's published attributes this script reads: a gesture's id is ANIM_PREFIX .. act (EatNames.CONFIG, server-side)
local ANIM_PREFIX, GRILL_JSON = "Anim_", "GrillJson"

local player = Players.LocalPlayer
local folder = script.Parent
local config = folder:WaitForChild(E.ConfigName)
local tonesConfig = folder:WaitForChild(FoodModelKit.PART.Tones)
local live = TableDetail.live
local session = Scope.new() -- the script's own lifetime

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, why: string)
	if warned[key] ~= true then
		warned[key] = true
		warn("FoodClient: " .. why)
	end
end

local remotes = folder:WaitForChild(E.RemotesName)
local actRemote = remotes:WaitForChild(E.RemoteAct) :: RemoteEvent
local grillRemote = remotes:WaitForChild(E.RemoteGrill) :: RemoteEvent
local toastCue = remotes:WaitForChild(E.RemoteToastCue) :: RemoteEvent

local grillCfg: Grill.Config = HttpService:JSONDecode(config:GetAttribute(GRILL_JSON) :: string)
-- the ramp, its first class by name (a piece without a meat class still cooks visibly) and the epoch that forgets what
-- each piece last painted (ColourMemo) when the ramp reloads
local tones = FoodTone.fromAttributes(tonesConfig:GetAttributes())
local fallbackClass: string? = nil
local toneEpoch = 0
local function loadTones()
	tones = FoodTone.fromAttributes(tonesConfig:GetAttributes())
	local names = {}
	for name in tones.Classes do
		table.insert(names, name)
	end
	table.sort(names)
	fallbackClass = names[1]
	toneEpoch += 1
end
loadTones()
session:add(tonesConfig.AttributeChanged:Connect(loadTones))

local SIDE, ROLE, MEAT_CLASS = E.SideAttribute, E.RoleAttribute, E.MeatClassAttribute
local KIND, HELD_KIND, HELD_NAME = E.KindAttribute, E.HeldKindAttribute, E.HeldName
local PIECE_ID = Grill.ATTR.Id
local REACH, CLICK_RANGE, COLOUR_RANGE = E.Reach, E.ClickRange, E.ColourRange

local function foodFolder(name: string): Instance?
	local f = workspace:FindFirstChild(E.WorkspaceFolder)
	return if f ~= nil then f:FindFirstChild(name) else nil
end

-- a string attribute's value, or nil
local function stringAttr(inst: Instance, name: string): string?
	local v = inst:GetAttribute(name)
	return if type(v) == "string" then v else nil
end

-- a gesture's id as Eat publishes it, or nil when it has none
local function animId(act: string): number?
	local v = config:GetAttribute(ANIM_PREFIX .. act)
	return if type(v) == "number" then v else nil
end

-- ---------------------------------------------------------------- colour

local materials: { [string]: Enum.Material } = {}
local function material(name: string): Enum.Material?
	local known: Enum.Material? = materials[name]
	if known ~= nil then
		return known
	end
	local m = Enum.Material:FromName(name)
	if m == nil then
		warnOnce(name, "no Enum.Material " .. name .. ": that tone keeps its part's material")
		return nil
	end
	materials[name] = m
	return m
end

-- a piece's coloured parts { part, side, role }, rebuilt when its parts change; each watched model's scope ends when it
-- leaves the place
type Coloured = { part: BasePart, side: number, role: string }
type Watch = { list: { Coloured }?, scope: Scope.Scope }
local watches: { [Instance]: Watch } = {}

local function scanColoured(model: Model): { Coloured }
	local list: { Coloured } = {}
	for _, d in model:GetDescendants() do
		local side = d:GetAttribute(SIDE)
		if d:IsA(ROBLOX.BasePart) and type(side) == "number" then
			local role = stringAttr(d, ROLE)
			table.insert(list, { part = d :: BasePart, side = side, role = if role ~= nil then role else TONE_ROLE })
		end
	end
	return list
end

local function watchOf(model: Model): Watch
	local w = watches[model]
	if w ~= nil then
		return w
	end
	local scope = Scope.new()
	local made: Watch = { list = nil, scope = scope }
	watches[model] = made
	local function stale()
		made.list = nil
	end
	scope:add(model.DescendantAdded:Connect(stale))
	scope:add(model.DescendantRemoving:Connect(stale))
	scope:add(model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			watches[model] = nil
			scope:clean()
		end
	end))
	return made
end

local function colouredParts(model: Model): { Coloured }
	if model.Parent == nil then
		return scanColoured(model) -- gone from the place: nothing to watch
	end
	local w = watchOf(model)
	local cached = w.list
	if cached ~= nil then
		return cached
	end
	local list = scanColoured(model)
	w.list = list
	return list
end

-- the meat class to colour by: the given one when the ramp has it, else the ramp's first
local function classOr(class: string?): string?
	if class ~= nil and tones.Classes[class] then
		return class
	end
	return fallbackClass
end

local function paint(part: BasePart, colour3: Color3, materialName: string?)
	part.Color = colour3
	local m = if materialName ~= nil then material(materialName) else nil
	if m ~= nil then
		part.Material = m
	end
end

-- one grill piece's slab as this client reads it: the decoded piece and its meat class (read again after any attribute
-- change on the slab) and what its parts last showed (ColourMemo)
type SlabState = {
	decoded: boolean,
	piece: Grill.Piece?,
	meatClass: string?,
	memo: ColourMemo.Memo,
	scope: Scope.Scope,
}
local slabStates: { [Instance]: SlabState } = {}

local function slabStateOf(slab: BasePart): SlabState
	local known = slabStates[slab]
	if known ~= nil then
		return known
	end
	local scope = Scope.new()
	local made: SlabState = { decoded = false, piece = nil, meatClass = nil, memo = ColourMemo.new(), scope = scope }
	slabStates[slab] = made
	scope:add(slab.AttributeChanged:Connect(function()
		made.decoded = false
		ColourMemo.reset(made.memo)
	end))
	scope:add(slab.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			slabStates[slab] = nil
			scope:clean()
		end
	end))
	return made
end

-- the slab's piece decoded from its attributes (nil when it has none), once per change
local function readSlab(state: SlabState, slab: BasePart): Grill.Piece?
	if not state.decoded then
		state.decoded = true
		state.piece = Grill.decode(slab:GetAttributes())
		state.meatClass = stringAttr(slab, MEAT_CLASS)
	end
	return state.piece
end

-- the slab's up side in its tone
local function colourSlab(slab: BasePart, state: SlabState, piece: Grill.Piece, now: number)
	local class = classOr(state.meatClass)
	if class == nil then
		return
	end
	ColourMemo.begin(state.memo, toneEpoch, nil, nil, class)
	local look = Grill.look(piece, now, grillCfg)
	if ColourMemo.changed(state.memo, 1, look.top, look.topFraction) then
		local colour3, materialName = FoodTone.part(tones, class, TONE_ROLE, look.top, look.topFraction)
		paint(slab, colour3, materialName)
	end
end

-- the up side shows the look's top, the down side its edge (a one-sided side shows its cooked face on both); a side's
-- parts are painted only when its stage or fraction has moved since they were last painted
local function colour(model: Model, state: SlabState, piece: Grill.Piece, now: number)
	local class = classOr(state.meatClass)
	if class == nil then
		return
	end
	local parts = colouredParts(model)
	ColourMemo.begin(state.memo, toneEpoch, model, parts, class)
	local look = Grill.look(piece, now, grillCfg)
	local up = 3 - piece.down
	local stage1, fraction1, stage2, fraction2 = look.edge, look.edgeFraction, look.top, look.topFraction
	if up == 1 then
		stage1, fraction1, stage2, fraction2 = look.top, look.topFraction, look.edge, look.edgeFraction
	end
	local paint1 = ColourMemo.changed(state.memo, 1, stage1, fraction1)
	local paint2 = ColourMemo.changed(state.memo, 2, stage2, fraction2)
	if not (paint1 or paint2) then
		return
	end
	for _, c in parts do
		local on = if c.side == 1 then paint1 elseif c.side == 2 then paint2 else false
		if on then
			local s, f = if c.side == 1 then stage1 else stage2, if c.side == 1 then fraction1 else fraction2
			local colour3, materialName, transparency = FoodTone.part(tones, class, c.role, s, f)
			paint(c.part, colour3, materialName)
			if transparency ~= nil then
				c.part.Transparency = transparency
			end
		end
	end
end

-- ---------------------------------------------------------------- smoke and sizzle

local SMOKE_RATE, SMOKE_LIFT, SMOKE_TAG = E.SmokeRate, E.SmokeLift, E.SmokeTag
local SIZZLE_LIFT, SIZZLE_SEATED, SIZZLE_REST = E.SizzleLift, E.SizzleSeated, E.SizzleRest
local GRILL_TAG, GRILL_KEY, SIZZLE_REF = E.GrillTag, E.GrillKeyAttribute, E.SizzleRef

-- a grill's table: its Part (tagged GrillTag), the table Model (the nearest ancestor naming a sizzle fader, else the
-- nearest Model), its smoke emitters, its fader and its seats; found again when its Part leaves (streaming)
type Fixture = {
	part: BasePart,
	emitters: { ParticleEmitter },
	fader: AudioFader?,
	seats: { Seat },
	overridden: boolean,
}
local fixtures: { [string]: Fixture } = {}

-- the table Model of a grill's Part: the nearest ancestor naming a sizzle fader, else the nearest Model
local function tableModelOf(part: Instance): Model?
	local model = part:FindFirstAncestorWhichIsA(ROBLOX.Model)
	local node = model
	while node ~= nil and node:FindFirstChild(SIZZLE_REF) == nil do
		node = node:FindFirstAncestorWhichIsA(ROBLOX.Model)
	end
	local found = if node ~= nil then node else model
	return if found ~= nil and found:IsA(ROBLOX.Model) then found :: Model else nil
end

local function fixtureFrom(part: BasePart, model: Model): Fixture
	local emitters, seats = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA(ROBLOX.Emitter) and d:HasTag(SMOKE_TAG) then
			table.insert(emitters, d :: ParticleEmitter)
		elseif d:IsA(ROBLOX.Seat) then
			table.insert(seats, d :: Seat)
		end
	end
	local ref = model:FindFirstChild(SIZZLE_REF)
	local value = if ref ~= nil and ref:IsA(ROBLOX.ObjectValue) then (ref :: ObjectValue).Value else nil
	local fader = if value ~= nil and value:IsA(ROBLOX.Fader) then value :: AudioFader else nil
	if #emitters == 0 and fader == nil then
		warnOnce(
			model:GetFullName(),
			model:GetFullName() .. " has no smoke emitter and no sizzle fader: no smoke or sizzle follows its pieces"
		)
	end
	return { part = part, emitters = emitters, fader = fader, seats = seats, overridden = false }
end

local function fixtureOf(key: string): Fixture?
	local f = fixtures[key]
	if f ~= nil and f.part.Parent ~= nil then
		return f
	end
	fixtures[key] = nil
	for _, part in CollectionService:GetTagged(GRILL_TAG) do
		if part:GetAttribute(GRILL_KEY) == key and part:IsA(ROBLOX.BasePart) then
			local model = tableModelOf(part)
			if model == nil then
				warnOnce(key, "grill " .. key .. " has no table Model: no smoke or sizzle follows its pieces")
				return nil
			end
			local made = fixtureFrom(part :: BasePart, model)
			fixtures[key] = made
			return made
		end
	end
	return nil
end

local function occupied(seats: { Seat }): boolean
	for _, s in seats do
		if s.Occupant ~= nil then
			return true
		end
	end
	return false
end

local function smokeAndSizzle(key: string, pieces: { Grill.Piece }, near: boolean, now: number)
	local f = fixtures[key]
	if near and #pieces > 0 then
		local found = fixtureOf(key)
		if found == nil then
			return
		end
		local smoke = Grill.smoke(pieces, now, grillCfg)
		local sizzle = Grill.sizzle(pieces, now, grillCfg)
		for _, e in found.emitters do
			e.Rate = SMOKE_RATE * (1 + SMOKE_LIFT * smoke)
		end
		local fader = found.fader
		if fader ~= nil then
			fader.Volume = SIZZLE_SEATED * (1 + SIZZLE_LIFT * sizzle)
		end
		found.overridden = true
	elseif f ~= nil and f.overridden then
		for _, e in f.emitters do
			e.Rate = SMOKE_RATE
		end
		local fader = f.fader
		if fader ~= nil then
			fader.Volume = if occupied(f.seats) then SIZZLE_SEATED else SIZZLE_REST
		end
		f.overridden = false
	end
end

-- one grill's pieces: the near ones are read every frame and come back (in `pieces`, which the caller clears) for its
-- smoke; the far ones are read when `far`. A piece's parts are painted as far as its sides moved (colour), its slab
-- decoded once per attribute change (readSlab)
local function colourGrill(grill: Instance, eye: Vector3, now: number, far: boolean, pieces: { Grill.Piece }): boolean
	local near = false
	for _, slab in grill:GetChildren() do
		if slab:IsA(ROBLOX.BasePart) and slab:GetAttribute(PIECE_ID) ~= nil then
			local part = slab :: BasePart
			local meat = live.pieces[part]
			local close = (part.Position - eye).Magnitude <= COLOUR_RANGE
			local state = slabStateOf(part)
			local piece = if meat ~= nil or close or far then readSlab(state, part) else nil
			if piece ~= nil then
				if close then
					table.insert(pieces, piece)
					near = true
				end
				if meat ~= nil then
					colour(meat, state, piece, now)
				else
					colourSlab(part, state, piece, now)
				end
			end
		end
	end
	return near
end

local farDue = 0 -- os.clock() when the slabs past ColourRange are coloured next
local framePieces: { Grill.Piece } = {} -- one grill's near pieces, cleared per grill
local seenGrills: { [string]: boolean } = {}
session:add(RunService.RenderStepped:Connect(function()
	local grills = foodFolder(E.GrillsFolder)
	local camera = workspace.CurrentCamera
	if grills == nil or camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local far = os.clock() >= farDue
	if far then
		farDue = os.clock() + Detail.ScanSeconds
	end
	table.clear(seenGrills)
	for _, grill in grills:GetChildren() do
		table.clear(framePieces)
		local near = colourGrill(grill, eye, now, far, framePieces)
		seenGrills[grill.Name] = true
		smokeAndSizzle(grill.Name, framePieces, near, now)
	end
	-- a grill whose folder went: back to rest
	for key, f in fixtures do
		if not seenGrills[key] and f.overridden then
			smokeAndSizzle(key, {}, false, now)
		end
	end
end))

-- ---------------------------------------------------------------- gestures

local FADE = E.AnimFade
local PRIORITY = Enum.AnimationPriority:FromName(E.AnimPriority)
if PRIORITY == nil then
	warn("FoodClient: no Enum.AnimationPriority " .. E.AnimPriority .. ": the gestures play at their own priority")
end
local tracks: { [number]: AnimationTrack } = {}
local animator: Animator? = nil

-- the gesture's track on this Animator, loaded once; nil when it doesn't load (warned) or the character changed meanwhile
local function trackFor(loader: Animator, id: number): AnimationTrack?
	local known: AnimationTrack? = tracks[id]
	if known ~= nil then
		return known
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = ROBLOX.AssetPrefix .. id
	local ok, loaded = pcall(loader.LoadAnimation, loader, animation)
	if not ok then
		warnOnce(ROBLOX.AssetPrefix .. id, "gesture " .. id .. " did not load: it doesn't play")
		return nil
	end
	if animator ~= loader then
		return nil -- a new character came while it loaded: the gesture was the old one's
	end
	if PRIORITY ~= nil then
		loaded.Priority = PRIORITY
	end
	loaded.Looped = false
	tracks[id] = loaded
	return loaded
end

local function playId(id: number?)
	local loader = animator
	if id == nil or id == 0 or loader == nil then
		return
	end
	local track = trackFor(loader, id)
	if track ~= nil then
		track:Play(FADE)
	end
end

local function playAct(act: string)
	playId(animId(act))
end

-- The pour for another (a loop, the free hand to the pouring arm): from the server's Hand.ATTR.Pouring on this character
-- (the "<table key>/<id>" ref of the glass being poured into) until it clears, when that glass is another diner's: one
-- in a hand (Detail.Attr.Held; the server refuses a pour into the pourer's own) or one at another seat (Detail.SeatRef).
-- The clip is Kit.Food.Eat.React.Clips.PourAssist (its Left key for LEFT-HANDED) as a Kit.Npc.Anim id; with no id
-- there is no clip and no warning. Its tracks loop, apart from the gestures'.
local ASSIST = E.React.Clips.PourAssist
local loops: { [number]: AnimationTrack } = {}
local assist: AnimationTrack? = nil

local function stopAssist()
	local running = assist
	assist = nil
	if running ~= nil then
		running:Stop(FADE)
	end
end

local function loopFor(loader: Animator, id: number): AnimationTrack?
	local known: AnimationTrack? = loops[id]
	if known ~= nil then
		return known
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = ROBLOX.AssetPrefix .. id
	local ok, loaded = pcall(loader.LoadAnimation, loader, animation)
	if not ok then
		warnOnce(ROBLOX.AssetPrefix .. id, "pour assist " .. id .. " did not load: it doesn't play")
		return nil
	end
	if animator ~= loader then
		return nil
	end
	if PRIORITY ~= nil then
		loaded.Priority = PRIORITY
	end
	loaded.Looped = true
	loops[id] = loaded
	return loaded
end

-- whether the glass the ref names is another diner's
local function othersGlass(ref: string): boolean
	local key, id = Hand.unref(ref)
	local entry = if key ~= nil and id ~= nil then TableItems.find(key, id) else nil
	if entry == nil then
		return false
	end
	if entry:GetAttribute(Detail.Attr.Held) == true then
		return true
	end
	local seat = entry:FindFirstChild(Detail.SeatRef)
	local humanoid = if player.Character ~= nil then player.Character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	return seat ~= nil
		and seat:IsA(ROBLOX.ObjectValue)
		and (seat :: ObjectValue).Value ~= nil
		and (humanoid == nil or (seat :: ObjectValue).Value ~= humanoid.SeatPart)
end

local function syncAssist(character: Model)
	local ref = stringAttr(character, Hand.ATTR.Pouring)
	if ref == nil or not othersGlass(ref) then
		stopAssist()
		return
	end
	local left = player:GetAttribute(Kit.Food.Hand.LeftHandedAttr) == true
	local ids: { [string]: number } = Kit.Npc.Anim
	local id = ids[if left then ASSIST.Left else ASSIST.Key]
	local loader = animator
	if id == nil or id == 0 or loader == nil then
		return
	end
	local track = loopFor(loader, id)
	if track ~= nil and assist ~= track then
		stopAssist()
		assist = track
		track:Play(FADE)
	end
end

local function bind(character: Model)
	table.clear(tracks)
	table.clear(loops)
	assist = nil
	animator = nil
	local humanoid = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	animator = humanoid:WaitForChild(ROBLOX.Animator) :: Animator
	character:GetAttributeChangedSignal(Hand.ATTR.Pouring):Connect(function()
		syncAssist(character)
	end)
end
session:add(player.CharacterAdded:Connect(bind))
session:add(player.CharacterRemoving:Connect(function()
	table.clear(tracks)
	table.clear(loops)
	assist = nil
	animator = nil
end))
if player.Character ~= nil then
	task.spawn(bind, player.Character)
end

-- ---------------------------------------------------------------- clicks and keys

local limiter = Interact.limiter(E.Gaps)

local function held(): string?
	local character = player.Character
	return if character ~= nil then stringAttr(character, HELD_KIND) else nil
end

local function rootOf(character: Model?): BasePart?
	local root = if character ~= nil then character:FindFirstChild(ROBLOX.RootPart) else nil
	return if root ~= nil and root:IsA(ROBLOX.BasePart) then root :: BasePart else nil
end

-- what a part under the pointer belongs to: the target Interact.click reads, and where it stands (.at)
type Clicked = {
	kind: string?,
	key: string?,
	id: string?,
	pieceId: any?,
	pieceState: string?,
	ownHeld: boolean?,
	at: Vector3,
}
local TABLE_KEY, ITEM_ID = Detail.Attr.TableKey, Detail.Attr.ItemId

-- the slab or the TableDetail model a part belongs to
local function ownerOf(part: Instance): (Instance?, Model?)
	local grills = foodFolder(E.GrillsFolder)
	local parent = part.Parent
	if part:GetAttribute(PIECE_ID) ~= nil and grills ~= nil and parent ~= nil and parent.Parent == grills then
		return part, nil
	end
	local node: Instance? = part
	while node ~= nil and node ~= workspace do
		if node:IsA(ROBLOX.Model) and node:GetAttribute(TABLE_KEY) ~= nil then
			return live.slabOf[node], node :: Model
		end
		node = node.Parent
	end
	return nil, nil
end

-- a table item's click target by its entry's FoodKind (a taken piece on a plate is food; a FoodKind that is not a string
-- is food too); none without a FoodKind
local function kindOf(item: Instance): string?
	local kind = item:GetAttribute(KIND)
	return Interact.targetOf(if kind ~= nil then tostring(kind) else nil, item:GetAttribute(PIECE_ID) ~= nil)
end

local function classify(part: Instance, now: number): Clicked?
	local slab, model = ownerOf(part)
	local slabParent = if slab ~= nil then slab.Parent else nil
	if slab ~= nil and slab:IsA(ROBLOX.BasePart) and slabParent ~= nil then
		local piece = Grill.decode(slab:GetAttributes())
		return {
			kind = TARGET.Piece,
			key = slabParent.Name,
			pieceId = slab:GetAttribute(PIECE_ID),
			pieceState = if piece ~= nil then Grill.state(piece, now, grillCfg) else nil,
			at = (slab :: BasePart).Position,
		}
	end
	if model == nil then
		return nil
	end
	local key, id = stringAttr(model, TABLE_KEY), stringAttr(model, ITEM_ID)
	local item = if key ~= nil and id ~= nil then TableItems.find(key, id) else nil
	if key == nil or id == nil or item == nil then
		return nil
	end
	return {
		kind = kindOf(item),
		key = key,
		id = id,
		at = model:GetPivot().Position,
		ownHeld = model.Name == HELD_NAME and model.Parent == player.Character,
	}
end

local MODIFIER = Enum.KeyCode:FromName(E.ToastModifier)
local DROP, TOAST = Enum.KeyCode:FromName(E.DropKey), Enum.KeyCode:FromName(E.ToastKey)
if MODIFIER == nil or DROP == nil or TOAST == nil then
	warn("FoodClient: no Enum.KeyCode for Kit.Food.Eat.ToastModifier, DropKey or ToastKey: that key does nothing")
end

local function send(intent: Interact.Intent)
	if not limiter.allow(player, Interact.gapOf(intent), os.clock()) then
		return
	end
	local remote = if intent.remote == Interact.REMOTE.Grill then grillRemote else actRemote
	remote:FireServer(table.unpack(intent.args))
	local anim = intent.anim
	if anim ~= nil then
		playAct(anim)
	end
end

-- the hand client has the table: FoodClient sends no act of its own
local function handOn(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute(Hand.ATTR.HandOn) == true
end

-- whether an input reaches the world: no UI took it and photo mode is off (InputGate)
local function reaches(processed: boolean): boolean
	return InputGate.reaches(processed, player:GetAttribute(PHOTO))
end

-- the part a screen point's ray hits within ClickRange, past the character
local function hitAt(character: Model, camera: Camera, position: Vector2 | Vector3): Instance?
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * CLICK_RANGE, params)
	return if result ~= nil then result.Instance else nil
end

local function click(position: Vector2 | Vector3)
	if handOn() then
		return
	end
	local character = player.Character
	local camera = workspace.CurrentCamera
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	if character == nil or camera == nil or humanoid == nil then
		return
	end
	local part = hitAt(character, camera, position)
	local target = if part ~= nil then classify(part, workspace:GetServerTimeNow()) else nil
	local root = rootOf(character)
	local distance = if target ~= nil and root ~= nil then (target.at - root.Position).Magnitude else nil
	local near = HandRules.reaches(distance, REACH)
	local intent = Interact.click({
		seated = humanoid.SeatPart ~= nil,
		near = near,
		held = held(),
		modifier = MODIFIER ~= nil and UserInputService:IsKeyDown(MODIFIER),
	}, target, nil)
	if intent ~= nil then
		send(intent)
	end
end

session:add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not reaches(processed) then
		return -- a UI or photo mode has it
	end
	-- the toast key: with any hand (brief 37 answer 32), the hand client on or off; the server joins whoever may
	if TOAST ~= nil and input.KeyCode == TOAST then
		send(Interact.toast())
		return
	end
	if handOn() then
		return -- the hand has the table
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		click(input.Position)
	elseif DROP ~= nil and input.KeyCode == DROP then
		local drop = Interact.drop(held())
		if drop ~= nil then
			send(drop)
		end
	end
end))
-- a tap (not a drag of the camera or the thumbstick) is a click
session:add(UserInputService.TouchTap:Connect(function(positions: { Vector2 }, processed: boolean)
	local at: Vector2? = positions[1]
	if reaches(processed) and at ~= nil then
		click(at)
	end
end))

-- ---------------------------------------------------------------- the toast's cue and clink

local function clinkAt(centre: Vector3, id: number?): AudioPlayer?
	if id == nil or id == 0 then
		return nil
	end
	local carrier = Instance.new("Part")
	carrier.Name = CLINK_NAME
	carrier.Anchored = true
	carrier.CanCollide, carrier.CanTouch, carrier.CanQuery = false, false, false
	carrier.Transparency = 1
	carrier.Size = Vector3.one * E.ClinkCarrier
	carrier.CFrame = CFrame.new(centre)
	local emitter = Instance.new("AudioEmitter")
	local mode = Enum.DistanceAttenuationMode:FromName(E.ClinkMode)
	if mode ~= nil then
		emitter.DistanceAttenuationMode = mode
	else
		warnOnce(E.ClinkMode, "no Enum.DistanceAttenuationMode " .. E.ClinkMode .. ": the clink rolls off by default")
	end
	emitter.DistanceAttenuationBounds = NumberRange.new(E.ClinkNear, E.ClinkFar)
	emitter.Parent = carrier
	local sound = Instance.new("AudioPlayer")
	sound.Asset = ROBLOX.AssetPrefix .. id
	sound.Volume = E.Clink.volume
	sound.Parent = carrier
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = sound, emitter
	wire.Parent = carrier
	carrier.Parent = workspace
	task.delay(E.Clink.life, function()
		carrier:Destroy()
	end)
	return sound
end

-- the player's raise at the cue: ToastRaise for the house toast, else the cue's own gesture; standing still, the
-- character turns to face the centre first (a seated one keeps the seat's facing)
local raise = ToolAnimPlayer.new(Kit)
local function raiseAt(centre: Vector3, anim: number?)
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(ROBLOX.Humanoid) else nil
	local root = rootOf(character)
	if humanoid ~= nil and root ~= nil and humanoid.SeatPart == nil and humanoid.MoveDirection.Magnitude == 0 then
		local at = root.Position
		local toward = Vector3.new(centre.X, at.Y, centre.Z)
		if (toward - at).Magnitude > 0 then
			root.CFrame = CFrame.lookAt(at, toward)
		end
	end
	if not ToolAnim.raisesOwn(anim, animId(Interact.ACT.toast)) then
		playId(anim)
	elseif character ~= nil then
		raise:play(character, ToolAnim.USE.Toast)
	end
end

-- the cue's extras: a visit's own gesture and clink
type CueExtra = { anim: number?, clink: number? }
session:add(toastCue.OnClientEvent:Connect(function(cue: number, centre: Vector3, members: { Model }, extra: CueExtra?)
	local mine = table.find(members, player.Character) ~= nil
	local anim = if extra ~= nil then extra.anim else nil
	local clink = if extra ~= nil and extra.clink ~= nil then extra.clink else E.Clink.id
	-- the carrier is made now, ahead of the cue, so the clink's asset has loaded when it plays
	local sound = clinkAt(centre, clink)
	task.delay(math.max(0, cue - workspace:GetServerTimeNow()), function()
		if mine then
			raiseAt(centre, anim)
		end
		if sound ~= nil and sound.Parent ~= nil then
			sound:Play()
		end
	end)
end))
