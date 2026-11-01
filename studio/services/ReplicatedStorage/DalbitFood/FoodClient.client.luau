-- The food loop on each client (phase 6b1, decisions 2, 5, 6, 8, 9, 22, e; brief 22 A1 and A6): the meat's colour as it
-- cooks, the grill's smoke and sizzle, the player's clicks and keys, their gestures, and the toast's cue and clink.
-- Every value is Kit.Food.Eat's, published by ServerScriptService.DalbitFood.Eat on the Configuration
-- ReplicatedStorage.DalbitFood.Eat (Kit.Food.Grill as its GrillJson); the ramp is ReplicatedStorage.DalbitFood.Tones
-- (FoodTone.fromAttributes). It makes no screen text.
-- Colour. Each grill piece is a slab Part under Workspace.DalbitFood/Grills/<GrillKey> carrying Grill.encode's
-- attributes; the server places and turns it, TableDetail (TableDetailClient) builds the meat on a near one, and this
-- colours only what TableDetail built and the slabs: every frame each near piece's meat (TableDetail.live.pieces) has its
-- parts recoloured by their FoodSide (1 or 2) and FoodRole with FoodTone.part at Grill.look's stages (the up side its
-- top, the down side its edge, on the server's clock), in the slab's meat class (MeatClassAttribute; the ramp's first class where it has none); a slab with
-- no meat on it takes its up side's tone, every frame within ColourRange of the camera and every
-- Kit.Food.Detail.ScanSeconds farther off.
-- Smoke and sizzle (client-local). For a grill with pieces near the camera, its table's Smoke ParticleEmitter (tagged
-- SmokeTag, run by the Ambient motion script, which sets its Rate only as it switches it on) runs at SmokeRate x
-- (1 + SmokeLift x Grill.smoke) and the table's sizzle fader (its SizzleRef ObjectValue) at SizzleSeated x
-- (1 + SizzleLift x Grill.sizzle); when its last piece goes both are put back (the fader at SizzleSeated while anyone
-- sits at the table, SizzleRest otherwise, as SeatResponse sets it). A grill with no emitter or fader is skipped.
-- Clicks (Interact.click), only while the hand is off (the character's Hand.ATTR.HandOn unset: the hand client,
-- HandClient, takes every click, tap and key at a table, 6b3): a mouse click or a tap on the world, within Reach. A click on a model
-- TableDetail built (or a held copy) finds its TableKey and ItemId and the entry they name (TableItems.find); one on a
-- grill piece's slab or the meat on it (TableDetail.live.slabOf) finds the piece. A raw meat plate places a piece (Grill
-- ("place", key, id)), a piece on the grill flips it, or takes it to the player's plate once both sides are done or it
-- has burnt ("flip", "take"); a pick is the hand's alone (Remotes.Hand). Holding food or a glass, a click bites or sips; holding a
-- bottle, a click on another diner's glass pours. ToastModifier held, a click starts the toast with any hand (brief 37
-- answer 32); DropKey puts the held item back. ToastKey starts the toast with any hand, the hand client on or off: this
-- script is its one sender. The server checks every act; the gesture (Grill, Eat, Drink,
-- Pour) plays at once on the player's own Animator, seated or not, at AnimPriority, once; never while the hand is on
-- (the IK hand is the motion, C2's keyed parts).
-- The toast. ToastCue (cueServerTime, centre, members, { anim, clink }): at the cue a player among the members raises
-- with ToastRaise (ToastRaiseL LEFT-HANDED; ToolAnim.raisesOwn, played by ToolAnimPlayer at Kit.Food.Tools.UsePriority,
-- above a tool's hold pose) for the house toast, or the cue's own gesture as sent (a visit's), and, standing still,
-- turns to face the centre (brief 37 answer 96: the raise goes toward the middle; seated, the seat keeps its facing).
-- Every client sounds the clink at the centre (an AudioPlayer wired to an AudioEmitter on a carrier part
-- of its own, rolling off as a table's sizzle, kept Clink_life seconds).
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.FoodClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent
local config = folder:WaitForChild("Eat") -- Kit.Food.Eat.ConfigName
local tonesConfig = folder:WaitForChild("Tones") -- FoodModels.publishTones
local HAND_MODULE = "Hand" -- ReplicatedStorage.DalbitFood.Hand, the hand's names
local Grill = require(folder:WaitForChild("Grill"))
local Hand = require(folder:WaitForChild(HAND_MODULE))
local FoodTone = require(folder:WaitForChild("FoodTone"))
local Interact = require(folder:WaitForChild("Interact"))
local TableDetail = require(folder:WaitForChild("TableDetail"))
local TableItems = require(folder:WaitForChild("TableItems"))
local ToolAnim = require("./ToolAnim")
local ToolAnimPlayer = require("./ToolAnimPlayer")
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local Detail = Kit.Food.Detail
-- Roblox's own names: the character's parts this script finds
local ROBLOX = table.freeze({ Humanoid = "Humanoid", Animator = "Animator", RootPart = "HumanoidRootPart" })
local live = TableDetail.live

local function cfg(name: string): any
	return config:GetAttribute(name)
end

local remotes = folder:WaitForChild(cfg("RemotesName"))
local actRemote = remotes:WaitForChild(cfg("RemoteAct")) :: RemoteEvent
local grillRemote = remotes:WaitForChild(cfg("RemoteGrill")) :: RemoteEvent
local toastCue = remotes:WaitForChild(cfg("RemoteToastCue")) :: RemoteEvent

local grillCfg = HttpService:JSONDecode(cfg("GrillJson"))
local tones = FoodTone.fromAttributes(tonesConfig:GetAttributes())
tonesConfig.AttributeChanged:Connect(function()
	tones = FoodTone.fromAttributes(tonesConfig:GetAttributes())
end)

local SIDE, ROLE, MEAT_CLASS = cfg("SideAttribute"), cfg("RoleAttribute"), cfg("MeatClassAttribute")
local KIND, HELD_KIND, HELD_NAME = cfg("KindAttribute"), cfg("HeldKindAttribute"), cfg("HeldName")
local PIECE_ID = Grill.ATTR.Id
local REACH, CLICK_RANGE, COLOUR_RANGE = cfg("Reach"), cfg("ClickRange"), cfg("ColourRange")

local function foodFolder(name: string): Instance?
	local f = workspace:FindFirstChild(cfg("WorkspaceFolder"))
	return f and f:FindFirstChild(name)
end

-- the ramp's first class by name: a piece without a meat class still cooks visibly
local function defaultClass(): string?
	local names = {}
	for name in tones.Classes do
		table.insert(names, name)
	end
	table.sort(names)
	return names[1]
end

-- ---------------------------------------------------------------- colour

local materials: { [string]: Enum.Material } = {}
local function material(name: string): Enum.Material
	local m = materials[name]
	if not m then
		m = (Enum.Material :: any)[name]
		materials[name] = m
	end
	return m
end

-- a piece's coloured parts { part, side, role }, rebuilt when its parts change
type Coloured = { part: BasePart, side: number, role: string }
local partsOf: { [Instance]: { Coloured } } = setmetatable({}, { __mode = "k" }) :: any
local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function colouredParts(model: Model): { Coloured }
	local list = partsOf[model]
	if list then
		return list
	end
	list = {}
	for _, d in model:GetDescendants() do
		local side = d:GetAttribute(SIDE)
		if d:IsA("BasePart") and side then
			table.insert(list, { part = d, side = side, role = d:GetAttribute(ROLE) or "tone" })
		end
	end
	partsOf[model] = list
	if not watched[model] then
		watched[model] = true
		local function stale()
			partsOf[model] = nil
		end
		model.DescendantAdded:Connect(stale)
		model.DescendantRemoving:Connect(stale)
	end
	return list
end

-- the meat class to colour by: the given one when the ramp has it, else the ramp's first
local function classOr(class: string?): string?
	if class and tones.Classes[class] then
		return class
	end
	return defaultClass()
end

-- the slab's up side in its tone
local function colourSlab(slab: BasePart, piece, now: number)
	local class = classOr(slab:GetAttribute(MEAT_CLASS))
	if not class then
		return
	end
	local look = Grill.look(piece, now, grillCfg)
	local colour3, materialName = FoodTone.part(tones, class, "tone", look.top, look.topFraction)
	slab.Color = colour3
	if materialName then
		slab.Material = material(materialName)
	end
end

local function colour(model: Model, piece, now: number, class: string?)
	class = class or model:GetAttribute(MEAT_CLASS)
	if not (class and tones.Classes[class]) then
		class = defaultClass()
	end
	if not class then
		return
	end
	-- the up side shows the look's top, the down side its edge (a one-sided side shows its cooked face on both)
	local look = Grill.look(piece, now, grillCfg)
	local up = 3 - piece.down
	local stage, fraction = {}, {}
	stage[up], fraction[up] = look.top, look.topFraction
	stage[piece.down], fraction[piece.down] = look.edge, look.edgeFraction
	for _, c in colouredParts(model) do
		local s = stage[c.side]
		if s then
			local colour3, materialName, transparency = FoodTone.part(tones, class, c.role, s, fraction[c.side])
			c.part.Color = colour3
			if materialName then
				c.part.Material = material(materialName)
			end
			if transparency then
				c.part.Transparency = transparency
			end
		end
	end
end

-- ---------------------------------------------------------------- smoke and sizzle

local SMOKE_RATE, SMOKE_LIFT, SMOKE_TAG = cfg("SmokeRate"), cfg("SmokeLift"), cfg("SmokeTag")
local SIZZLE_LIFT, SIZZLE_SEATED, SIZZLE_REST = cfg("SizzleLift"), cfg("SizzleSeated"), cfg("SizzleRest")
local GRILL_TAG, GRILL_KEY, SIZZLE_REF = cfg("GrillTag"), cfg("GrillKeyAttribute"), cfg("SizzleRef")

-- a grill's table: its Part (tagged GrillTag), the table Model (the nearest ancestor naming a sizzle fader, else the
-- nearest Model), its smoke emitters, its fader and its seats; found again when its Part leaves (streaming)
type Fixture = { part: BasePart, emitters: { ParticleEmitter }, fader: Instance?, seats: { Seat }, overridden: boolean }
local fixtures: { [string]: Fixture } = {}

local function fixtureOf(key: string): Fixture?
	local f = fixtures[key]
	if f and f.part.Parent then
		return f
	end
	fixtures[key] = nil
	for _, part in CollectionService:GetTagged(GRILL_TAG) do
		if part:GetAttribute(GRILL_KEY) == key and part:IsA("BasePart") then
			local model = part:FindFirstAncestorWhichIsA("Model")
			local node = model
			while node and not node:FindFirstChild(SIZZLE_REF) do
				node = node:FindFirstAncestorWhichIsA("Model")
			end
			model = node or model
			if not model then
				return nil
			end
			local emitters, seats = {}, {}
			for _, d in model:GetDescendants() do
				if d:IsA("ParticleEmitter") and d:HasTag(SMOKE_TAG) then
					table.insert(emitters, d)
				elseif d:IsA("Seat") then
					table.insert(seats, d)
				end
			end
			local ref = model:FindFirstChild(SIZZLE_REF)
			f = {
				part = part,
				emitters = emitters,
				fader = ref and ref:IsA("ObjectValue") and ref.Value or nil,
				seats = seats,
				overridden = false,
			}
			fixtures[key] = f
			return f
		end
	end
	return nil
end

local function occupied(seats: { Seat }): boolean
	for _, s in seats do
		if s.Occupant then
			return true
		end
	end
	return false
end

local function smokeAndSizzle(key: string, pieces, near: boolean, now: number)
	local f = fixtures[key]
	if near and #pieces > 0 then
		f = fixtureOf(key)
		if not f then
			return
		end
		local smoke = Grill.smoke(pieces, now, grillCfg)
		local sizzle = Grill.sizzle(pieces, now, grillCfg)
		for _, e in f.emitters do
			e.Rate = SMOKE_RATE * (1 + SMOKE_LIFT * smoke)
		end
		if f.fader then
			(f.fader :: any).Volume = SIZZLE_SEATED * (1 + SIZZLE_LIFT * sizzle)
		end
		f.overridden = true
	elseif f and f.overridden then
		for _, e in f.emitters do
			e.Rate = SMOKE_RATE
		end
		if f.fader then
			(f.fader :: any).Volume = if occupied(f.seats) then SIZZLE_SEATED else SIZZLE_REST
		end
		f.overridden = false
	end
end

local farDue = 0 -- os.clock() when the slabs past ColourRange are coloured next
RunService.RenderStepped:Connect(function()
	local grills = foodFolder(cfg("GrillsFolder"))
	local camera = workspace.CurrentCamera
	if not grills or not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local far = os.clock() >= farDue
	if far then
		farDue = os.clock() + Detail.ScanSeconds
	end
	local seen = {}
	for _, grill in grills:GetChildren() do
		-- the pieces near the camera colour every frame, and their grill smokes and sizzles by them
		local pieces, near = {}, false
		for _, slab in grill:GetChildren() do
			if slab:IsA("BasePart") and slab:GetAttribute(PIECE_ID) ~= nil then
				local meat = live.pieces[slab]
				local close = (slab.Position - eye).Magnitude <= COLOUR_RANGE
				local piece = (meat or close or far) and Grill.decode(slab:GetAttributes())
				if piece then
					if close then
						table.insert(pieces, piece)
						near = true
					end
					if meat then
						colour(meat, piece, now, classOr(slab:GetAttribute(MEAT_CLASS)))
					else
						colourSlab(slab, piece, now)
					end
				end
			end
		end
		seen[grill.Name] = true
		smokeAndSizzle(grill.Name, pieces, near, now)
	end
	-- a grill whose folder went: back to rest
	for key, f in fixtures do
		if not seen[key] and f.overridden then
			smokeAndSizzle(key, {}, false, now)
		end
	end
end)

-- ---------------------------------------------------------------- gestures

local FADE, PRIORITY = cfg("AnimFade"), Enum.AnimationPriority[cfg("AnimPriority")]
local tracks: { [number]: AnimationTrack } = {}
local animator: Animator? = nil

local function playId(id: number?)
	local loader = animator
	if not id or id == 0 or not loader then
		return
	end
	local track = tracks[id]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local ok, loaded = pcall(loader.LoadAnimation, loader, animation)
		if not ok or animator ~= loader then
			return
		end
		track = loaded
		track.Priority = PRIORITY
		track.Looped = false
		tracks[id] = track
	end
	track:Play(FADE)
end

local function playAct(act: string)
	playId(cfg("Anim_" .. act))
end

local function bind(character: Model)
	table.clear(tracks)
	animator = nil
	local humanoid = character:WaitForChild(ROBLOX.Humanoid) :: Humanoid
	animator = humanoid:WaitForChild(ROBLOX.Animator) :: Animator
end
player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(function()
	table.clear(tracks)
	animator = nil
end)
if player.Character then
	task.spawn(bind, player.Character)
end

-- ---------------------------------------------------------------- clicks and keys

local gaps = {}
for _, act in Interact.ACTS do
	gaps[act] = cfg("Gaps_" .. act)
end
gaps.grill = cfg("Gaps_grill")
local limiter = Interact.limiter(gaps)

local function held(): string?
	local character = player.Character
	return character and character:GetAttribute(HELD_KIND)
end

local function rootOf(character: Model?): BasePart?
	return character and character:FindFirstChild(ROBLOX.RootPart) :: BasePart?
end

-- what a part under the pointer belongs to: the target Interact.click reads, and where it stands (.at)
local TABLE_KEY, ITEM_ID = Detail.Attr.TableKey, Detail.Attr.ItemId
local function classify(part: Instance, now: number)
	local grills = foodFolder(cfg("GrillsFolder"))
	local slab: Instance? = nil
	local model: Model? = nil
	if part:GetAttribute(PIECE_ID) ~= nil and grills and part.Parent and part.Parent.Parent == grills then
		slab = part
	else
		local node: Instance? = part
		while node and node ~= workspace do
			if node:IsA("Model") and node:GetAttribute(TABLE_KEY) ~= nil then
				model = node
				slab = live.slabOf[node]
				break
			end
			node = node.Parent
		end
	end
	if slab and slab:IsA("BasePart") and slab.Parent then
		local piece = Grill.decode(slab:GetAttributes())
		return {
			kind = "piece",
			key = slab.Parent.Name,
			pieceId = slab:GetAttribute(PIECE_ID),
			pieceState = piece and Grill.state(piece, now, grillCfg),
			at = slab.Position,
		}
	end
	if not model then
		return nil
	end
	local key, id = model:GetAttribute(TABLE_KEY), model:GetAttribute(ITEM_ID)
	local item = type(key) == "string" and type(id) == "string" and TableItems.find(key, id)
	if not item then
		return nil
	end
	local target = {
		key = key,
		id = id,
		at = model:GetPivot().Position,
		ownHeld = model.Name == HELD_NAME and model.Parent == player.Character,
	}
	local kind = item:GetAttribute(KIND)
	if item:GetAttribute(PIECE_ID) ~= nil then
		target.kind = "food" -- a taken piece on a plate
	elseif kind == "Meat" then
		target.kind = "meat"
	elseif kind == "Glass" then
		target.kind = "glass"
	elseif kind == "Bottle" then
		target.kind = "bottle"
	elseif kind ~= nil then
		target.kind = "food"
	end
	return target
end

local MODIFIER = Enum.KeyCode[cfg("ToastModifier")]

local function send(intent)
	local gap = if intent.remote == "Grill" then "grill" else intent.args[1]
	if not limiter.allow(player, gap, os.clock()) then
		return
	end
	local remote = if intent.remote == "Grill" then grillRemote else actRemote
	remote:FireServer(table.unpack(intent.args))
	if intent.anim then
		playAct(intent.anim)
	end
end

-- the hand client has the table: FoodClient sends no act of its own
local function handOn(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute(Hand.ATTR.HandOn) == true
end

local function click(position: Vector2 | Vector3)
	if handOn() then
		return
	end
	local character = player.Character
	local camera = workspace.CurrentCamera
	local humanoid = character and character:FindFirstChildOfClass(ROBLOX.Humanoid)
	if not character or not camera or not humanoid then
		return
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * CLICK_RANGE, params)
	local now = workspace:GetServerTimeNow()
	local target = result and classify(result.Instance, now)
	local root = rootOf(character)
	local near = target ~= nil and root ~= nil and (target.at - root.Position).Magnitude <= REACH
	local intent = Interact.click({
		seated = humanoid.SeatPart ~= nil,
		near = near,
		held = held(),
		modifier = UserInputService:IsKeyDown(MODIFIER),
	}, target, nil)
	if intent then
		send(intent)
	end
end

local DROP, TOAST = Enum.KeyCode[cfg("DropKey")], Enum.KeyCode[cfg("ToastKey")]
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	-- the toast key: with any hand (brief 37 answer 32), the hand client on or off; the server joins whoever may
	if input.KeyCode == TOAST then
		send({ remote = "Act", args = { "toast" } })
		return
	end
	if handOn() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		click(input.Position)
	elseif input.KeyCode == DROP and held() ~= nil then
		send({ remote = "Act", args = { "drop" } })
	end
end)
-- a tap (not a drag of the camera or the thumbstick) is a click
UserInputService.TouchTap:Connect(function(positions, processed)
	if not processed and positions[1] then
		click(positions[1])
	end
end)

-- ---------------------------------------------------------------- the toast's cue and clink

local function clinkAt(centre: Vector3, id: number?)
	if not id or id == 0 then
		return nil
	end
	local carrier = Instance.new("Part")
	carrier.Name = "ToastClink"
	carrier.Anchored = true
	carrier.CanCollide, carrier.CanTouch, carrier.CanQuery = false, false, false
	carrier.Transparency = 1
	carrier.Size = Vector3.one * cfg("ClinkCarrier")
	carrier.CFrame = CFrame.new(centre)
	local emitter = Instance.new("AudioEmitter")
	emitter.DistanceAttenuationMode = (Enum.DistanceAttenuationMode :: any)[cfg("ClinkMode")]
	emitter.DistanceAttenuationBounds = NumberRange.new(cfg("ClinkNear"), cfg("ClinkFar"))
	emitter.Parent = carrier
	local sound = Instance.new("AudioPlayer")
	sound.Asset = "rbxassetid://" .. id
	sound.Volume = cfg("Clink_volume")
	sound.Parent = carrier
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = sound, emitter
	wire.Parent = carrier
	carrier.Parent = workspace
	task.delay(cfg("Clink_life"), function()
		carrier:Destroy()
	end)
	return sound
end

-- the player's raise at the cue: ToastRaise for the house toast, else the cue's own gesture; standing still, the
-- character turns to face the centre first (a seated one keeps the seat's facing)
local raise = ToolAnimPlayer.new(Kit)
local function raiseAt(centre: Vector3, anim: number?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass(ROBLOX.Humanoid)
	local root = rootOf(character)
	if humanoid ~= nil and root ~= nil and humanoid.SeatPart == nil and humanoid.MoveDirection.Magnitude == 0 then
		local at = root.Position
		local toward = Vector3.new(centre.X, at.Y, centre.Z)
		if (toward - at).Magnitude > 0 then
			root.CFrame = CFrame.lookAt(at, toward)
		end
	end
	if not ToolAnim.raisesOwn(anim, cfg("Anim_toast")) then
		playId(anim)
	elseif character ~= nil then
		raise:play(character, ToolAnim.USE.Toast)
	end
end

toastCue.OnClientEvent:Connect(function(cue: number, centre: Vector3, members: { Model }, extra)
	extra = extra or {}
	local mine = table.find(members, player.Character) ~= nil
	-- the carrier is made now, ahead of the cue, so the clink's asset has loaded when it plays
	local sound = clinkAt(centre, extra.clink or cfg("Clink_id"))
	task.delay(math.max(0, cue - workspace:GetServerTimeNow()), function()
		if mine then
			raiseAt(centre, extra.anim)
		end
		if sound and sound.Parent then
			sound:Play()
		end
	end)
end)
