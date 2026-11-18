--!strict
-- HandTools: the hand client's food and drink tools (brief 37 T9). Thin Roblox glue over ToolHit (what the cursor is
-- on, as ToolIntent's records), ToolIntent (the act a press makes) and ToolAnim and ToolReact with ToolAnimPlayer (the
-- use's gesture, reaction and sounds). HandClient makes one and calls it in a few places; every name is Kit's, ToolNames', Hand's or Spots'.
--   The tool out (out): the character's equipped Tool carrying Kit.Food.Tools.ToolAttr.Kind of a food or drink kind; gear
-- is none. While one is out the hand targets as empty-handed (the item under the cursor, for a fold, a mix, a bottle
-- tool's pour or the water bottle's pick) and hover gives the glows: over your own table (seated: the cursor on its
-- top, HandScene's scene.top; on foot: a listed table's spot or item under the ray, else its top's extent) the table's
-- top outline at GlowDim (the Spots/<key> folder's extent, or at a tablet place the found top's part, HandScene.topPart)
-- and its spots as for a held item, the landing spot bright with a ghost of the Tool's model (its utensil left out,
-- standing on its foot) where ToolIntent puts it (answers 18, 73, 141); off it nothing glows, since a click eats.
--   A press (press: a click, a tap, the gamepad's trigger, Backspace): ToolIntent.press on the hit. Tools acts go out on
-- Remotes.Tools (seq, act, ...) as ToolServer reads them: Use (), Drop (), PutBack, Grill, Scrap (key, spotId, at: the
-- landing in the world), Dip (key, spotId, at: the same, onto the dipping dish), Blow (), Fold (key, leafId), Mix (key,
-- id). A Use plays its gesture and its bite, sip or swig sound at
-- once (answers 5, 54, 84, 148; for a kind ToolReact types, its gesture, the reaction clip that follows and the eater's own
-- sound, ToolAnim's gesture where Kit has no id for the clip); while it plays a press is ignored (25). The water bottle's pick and a pour (the water
-- bottle's or a bottle tool's, into a held-out glass or, a bottle tool's, a glass on your table: answers 148, 151) go
-- back to the hand as a HandIntent (Remotes.Hand's Pick, PourBegin, whose server checks reach and table access; the
-- release is the hand's PourEnd). An empty glass's sip and a mismatched pour tick (Kit.Food.Hand.Sounds.Spot); a full
-- spot, or one that can't take the tool, plays nothing and sends nothing (Full, answers 138, 140, 143, 152); a click on
-- nothing with the water bottle is the hand's own.
--   A hot piece out (brief 74; the Tool's ToolAttr.HotUntil past the server time makes ToolIntent.Tool.hot): where a press
-- would be a bite, ToolIntent makes it a Hold, which sends nothing and waits on its release (HandHold): released before
-- Kit.Food.Eat.Hot.HoldSeconds it is a Use (a bite, its gesture and sound as any), held that long it is a Blow (the BlowCool
-- clip and its sound), sent at once. HandClient calls tools.release(input) on every InputEnded.
--   Remotes.ToolsResult (seq, ok, reason): a refused Use stops its gesture (the server corrects, 84), a put back that
-- landed clinks or taps (33), Spot ticks. A food or drink Tool that comes into your hand for the first time this session
-- clinks or taps (a pick-up, 33); a switch plays nothing.
--   Keys of its own: Kit.Food.Tools.DropKey drops the tool out (11); the gamepad's Use (Kit.Food.Tools.Hotbar.Gamepad)
-- takes a bite or sip (58). B is the hotbar's. Neither acts in photo mode (InputGate, Kit.PhotoMode.Attribute); the
-- hand client gates its own presses and hover the same way. While a work tool is out (WorkStandDown) a press does
-- nothing here: the work client has the click, the tap and the gamepad's Use.
--   The hand's IK lets go of the arm while a gesture plays (pausedUntil); seated or on foot it carries nothing while a
-- tool is out (holdsTool) and plays only a click's reach: the server's hold pose has the arm.
--   The pour glow (pourGlow, answers 55, 93): holding the water bottle or with a bottle tool out, another diner's
-- held-out glass tool under the cursor that the bottle pours into (ToolHit.pours) is outlined, on the pourer's screen
-- only.
--
--   HandTools.new(deps) -> Tools   deps: { Kit, play(soundKey), remote(name, class) -> Instance?, listen(name, class, fn),
--       session (Scope) }
--   tools.out(character) -> ToolIntent.Tool?, Tool?   the tool out
--   tools.holdsTool(character) -> boolean             a food or drink Tool is out (no allocation: per frame)
--   tools.hover(sense, heldKind, heldModel) -> glowKind?, ghostModel?   at each scan: with a tool out, sets
--       sense.hovered and sense.landing (ToolIntent's) and the top glow; returns the kind the spots glow for and the
--       ghost's model; with none, heldKind and heldModel back unchanged
--   tools.press(sense?, diner?, input) -> handled, HandIntent.Intent?   sense nil: a press with no cursor (a key)
--   tools.pausedUntil() -> number?                    the server time the use's gesture ends
--   tools.company(character) -> ToolReact.Company    whether anyone else sits at the table the hand is on (HandCompany):
--       the Occupant of each Seat that table's spots name (Spots.ATTR.Seat), as ToolReact.of reads it
--   tools.release(input)                              an InputEnded: ends the hold that input began, if any
--   tools.dinerOf(part) -> Model?                     the character a part under the cursor belongs to (its own parts,
--       or a Tool's or held model's in its hand), nil for none
--   tools.pourGlow(character, part) -> Instance?      holding the water bottle or with a bottle tool out, the held-out
--       glass tool's model to outline under the cursor's ray hit (part), nil for none
-- Types: Sense, Deps, Tools.
-- ModuleScript at ReplicatedStorage.DalbitFood.HandTools. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandTools.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Hand = require("./Hand")
local Spots = require("./Spots")
local BiteRules = require("./BiteRules")
local EatDepthNames = require("./EatDepthNames")
local HandAim = require("./HandAim")
local HandCompany = require("./HandCompany")
local HandHold = require("./HandHold")
local HandIntent = require("./HandIntent")
local HandOutline = require("./HandOutline")
local HandScene = require("./HandScene")
local HandTarget = require("./HandTarget")
local InputGate = require("./InputGate")
local Interact = require("./Interact")
local Scope = require("./Scope")
local ToolAnim = require("./ToolAnim")
local ToolAnimPlayer = require("./ToolAnimPlayer")
local ToolHit = require("./ToolHit")
local ToolIntent = require("./ToolIntent")
local ToolNames = require("./ToolNames")
local ToolReact = require("./ToolReact")
local ToolRules = require("./ToolRules")
local WorkStandDown = require("./WorkStandDown")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit)) -- a type only, never run

local HandTools = {}

-- What the hand client knows at a scan (HandClient's Life): the scene, the cursor (input: its point on the table top;
-- rayPoint: the ray's hit), the item under it, and the hover and landing it shows.
export type Sense = {
	character: Model,
	scene: HandScene.Scene,
	standing: boolean,
	input: HandAim.Input,
	rayPoint: Vector3?,
	pick: HandTarget.Pickable?,
	hovered: Spots.Spot?,
	landing: Spots.Point?,
	outline: HandOutline.Outline,
}

export type Deps = {
	Kit: KitT,
	play: (key: string) -> (),
	remote: (name: string, class: string) -> Instance?,
	listen: (name: string, class: string, fn: (...any) -> ()) -> (),
	session: Scope.Scope,
}

export type Tools = {
	out: (character: Model) -> (ToolIntent.Tool?, Tool?),
	holdsTool: (character: Model) -> boolean,
	hover: (sense: Sense, heldKind: string?, heldModel: Instance?) -> (string?, Instance?),
	press: (sense: Sense?, diner: Model?, input: ToolIntent.Input) -> (boolean, HandIntent.Intent?),
	pausedUntil: () -> number?,
	release: (input: InputObject) -> (),
	company: (character: Model) -> ToolReact.Company,
	dinerOf: (part: Instance?) -> Model?,
	pourGlow: (character: Model, part: Instance?) -> Instance?,
}

-- Roblox's own class names
local ROBLOX = table.freeze({
	Tool = "Tool",
	BasePart = "BasePart",
	Model = "Model",
	Humanoid = "Humanoid",
	ObjectValue = "ObjectValue",
	Seat = "Seat",
})
-- the table top's outline among the hand's spot outlines: its id is Hand.ref(key, TOP), apart from every spot's
local TOP = "Top"

local I, N, W = ToolIntent.INPUT, ToolIntent.INTENT, ToolIntent.WHY
local ACT = ToolNames.ACT
-- the Tool's Grade attribute values by value
local Grade = EatDepthNames.GRADE
local GRADES: { [string]: EatDepthNames.Grade } = {
	[Grade.Perfect] = Grade.Perfect :: EatDepthNames.Grade,
	[Grade.Done] = Grade.Done :: EatDepthNames.Grade,
	[Grade.Burnt] = Grade.Burnt :: EatDepthNames.Grade,
	[Grade.Under] = Grade.Under :: EatDepthNames.Grade,
}
-- the intents that go out on Remotes.Tools onto a spot of the table
local ONTO =
	table.freeze({ [N.PutBack] = true, [N.Grill] = true, [N.Scrap] = true, [N.Dip] = true } :: { [string]: boolean })

-- the equipped food or drink Tool of a character, or nil
local function toolOf(character: Model, kindAttr: string): Tool?
	local t = character:FindFirstChildOfClass(ROBLOX.Tool)
	if t == nil or not t:IsA(ROBLOX.Tool) then
		return nil
	end
	local kind = t:GetAttribute(kindAttr)
	return if type(kind) == "string" and ToolNames.KINDS[kind] == true then t :: Tool else nil
end

-- the ghost's model: a copy of the Tool's, its utensil left out, its pivot at the foot of what is left
local function ghostOf(tool: Tool, heldName: string, utensilAttr: string): Model?
	local model = tool:FindFirstChild(heldName)
	if model == nil or not model:IsA(ROBLOX.Model) then
		return nil
	end
	local copy = (model :: Model):Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA(ROBLOX.BasePart) and d:GetAttribute(utensilAttr) == true then
			d:Destroy()
		end
	end
	local box, size = copy:GetBoundingBox()
	copy.WorldPivot = box * CFrame.new(0, -size.Y / 2, 0)
	return copy
end

function HandTools.new(deps: Deps): Tools
	local Kit = deps.Kit
	local T, H, E = Kit.Food.Tools, Kit.Food.Hand, Kit.Food.Eat
	local A = T.ToolAttr
	local player = Players.LocalPlayer
	local anim = ToolAnimPlayer.new(Kit)
	local limiter = Interact.limiter(T.Gaps)
	local seq = 0
	local pending: { [number]: { act: string, kind: string } } = {}
	local heard: { [string]: boolean } = {}
	local ghost: { tool: Tool?, model: Model? } = { tool = nil, model = nil }
	local topId: string? = nil
	local topOutline: HandOutline.Outline? = nil
	local warnedTop: { [string]: boolean } = {}
	local hold = HandHold.new(E.Hot.HoldSeconds)
	local reactCfg: ToolReact.Cfg = {
		ByKind = E.React.ByKind,
		Order = E.React.Order,
		Clips = E.React.Clips,
		Sounds = E.React.Sounds,
		Word = E.Word.Text,
	}
	local tools = {} :: Tools

	function tools.out(character: Model): (ToolIntent.Tool?, Tool?)
		local t = toolOf(character, A.Kind)
		if t == nil then
			return nil, nil
		end
		local attrs: ToolHit.Attrs = {
			kind = t:GetAttribute(A.Kind),
			empty = t:GetAttribute(A.Empty),
			fill = t:GetAttribute(A.Fill),
			id = t:GetAttribute(A.Id),
		}
		local rec = ToolHit.tool(attrs, Kit.Food.Pour.SomaekFrom)
		if rec ~= nil then
			-- ToolWorld caps the Tool's HotUntil at the entry's CooledAt, so the Tool's own HotUntil is the whole test
			local hotUntil = t:GetAttribute(A.HotUntil)
			rec.hot =
				BiteRules.hotAt(if type(hotUntil) == "number" then hotUntil else nil, nil, workspace:GetServerTimeNow())
		end
		return rec, t
	end

	function tools.holdsTool(character: Model): boolean
		return toolOf(character, A.Kind) ~= nil
	end

	function tools.pausedUntil(): number?
		return anim:pausedUntil()
	end

	-- a table's Spots/<key> folder, whose own Pivot and Size are its top's extent
	local function folderOf(key: string): Instance?
		local root = workspace:FindFirstChild(E.WorkspaceFolder)
		local spots = if root ~= nil then root:FindFirstChild(H.SpotsFolder) else nil
		return if spots ~= nil then spots:FindFirstChild(key) else nil
	end

	function tools.company(character: Model): ToolReact.Company
		local key = character:GetAttribute(Hand.ATTR.HandKey)
		local folder = if type(key) == "string" then folderOf(key) else nil
		local names: { string } = {}
		local all: { Instance } = if folder ~= nil then folder:GetDescendants() else {}
		for _, d in all do
			local seat = if d:IsA(ROBLOX.ObjectValue) and d.Name == Spots.ATTR.Seat
				then (d :: ObjectValue).Value
				else nil
			local occupant = if seat ~= nil and seat:IsA(ROBLOX.Seat) then (seat :: Seat).Occupant else nil
			local sitter = if occupant ~= nil then occupant.Parent else nil
			if sitter ~= nil then
				table.insert(names, sitter.Name)
			end
		end
		return { others = HandCompany.others(names, character.Name) }
	end

	-- on foot: the listed table whose top's extent holds the ray's point
	local function topUnder(scene: HandScene.Scene, p: Vector3): string?
		local seen: { [string]: boolean } = {}
		for _, key in scene.spotKey do
			local folder = if seen[key] ~= true then folderOf(key) else nil
			seen[key] = true
			local pivot = if folder ~= nil then folder:GetAttribute(Spots.ATTR.Pivot) else nil
			local size = if folder ~= nil then folder:GetAttribute(Spots.ATTR.Size) else nil
			if typeof(pivot) == "CFrame" and typeof(size) == "Vector3" then
				local rel = pivot:PointToObjectSpace(p)
				if ToolHit.inExtent(rel.X, rel.Z, size.X, size.Z) then
					return key
				end
			end
		end
		return nil
	end

	-- the cursor's point (the table top's seated, the ray's on foot) and the table it is on
	local function under(s: Sense): (boolean, string?, Spots.Point?)
		local scene = s.scene
		if not s.standing then
			local on = s.input.hit and not s.input.overUi and HandAim.onTop(scene.top, s.input.x, s.input.z)
			return on, scene.key, if on then { x = s.input.x, z = s.input.z } else nil
		end
		local p = s.rayPoint
		local at: Spots.Point? = if p ~= nil then { x = p.X, z = p.Z } else nil
		local spot = if at ~= nil then ToolHit.spotAt(scene.spots, at, H.SpotRadius) else nil
		local key = if spot ~= nil then scene.spotKey[spot.id] else nil
		local pick = s.pick
		if key == nil and pick ~= nil and #ToolHit.forTable(scene.spots, scene.spotKey, pick.key) > 0 then
			key = pick.key
		end
		if key == nil and p ~= nil then
			key = topUnder(scene, p)
		end
		return key ~= nil, key, at
	end

	function tools.dinerOf(part: Instance?): Model?
		local node: Instance? = if part ~= nil then part:FindFirstAncestorWhichIsA(ROBLOX.Model) else nil
		while node ~= nil do
			if node:IsA(ROBLOX.Model) and node:FindFirstChildOfClass(ROBLOX.Humanoid) ~= nil then
				return node :: Model
			end
			node = node:FindFirstAncestorWhichIsA(ROBLOX.Model)
		end
		return nil
	end

	function tools.pourGlow(character: Model, part: Instance?): Instance?
		-- the pourer: the hand-held water bottle with no tool out, or a bottle tool out (its HeldKind names it)
		local bottle = character:GetAttribute(Hand.ATTR.HeldKind)
		if type(bottle) ~= "string" then
			return nil
		end
		local out = toolOf(character, A.Kind) ~= nil
		if not (if out then ToolRules.isBottle(bottle) else HandTarget.POURS[bottle] == true) then
			return nil
		end
		local diner = tools.dinerOf(part)
		local t = if diner ~= nil and diner ~= character then toolOf(diner, A.Kind) else nil
		local kind = if t ~= nil then t:GetAttribute(A.Kind) else nil
		if t == nil or type(kind) ~= "string" or not ToolHit.pours(bottle, kind) then
			return nil
		end
		return t:FindFirstChild(E.HeldName)
	end

	-- another diner's name and the drink tool they hold out
	local function dinerFacts(view: ToolHit.View, diner: Model?)
		local t = if diner ~= nil then toolOf(diner, A.Kind) else nil
		if diner == nil or t == nil then
			return
		end
		local kind, item = t:GetAttribute(A.Kind), t:GetAttribute(A.Id)
		view.dinerName = diner.Name
		view.dinerKind = if type(kind) == "string" then kind else nil
		view.dinerItem = if type(item) == "string" then item else nil
	end

	local function hitFor(s: Sense, diner: Model?): ToolIntent.Hit
		local scene = s.scene
		local own, key, at = under(s)
		local pick = s.pick
		local entry = if pick ~= nil then scene.entryOf[pick] else nil
		local item = if entry ~= nil then entry:GetAttribute(Kit.Food.Detail.Attr.FoodItem) else nil
		local bottle = s.character:GetAttribute(Hand.ATTR.HeldKind)
		local view: ToolHit.View = {
			ownTable = own,
			key = key,
			spots = if s.standing and key ~= nil
				then ToolHit.forTable(scene.spots, scene.spotKey, key)
				else scene.spots,
			standing = scene.standing,
			at = at,
			radius = H.SpotRadius,
			pick = pick,
			pickItem = if type(item) == "string" then item else nil,
			bottleKind = if type(bottle) == "string" then bottle else nil,
			beerItem = Kit.Food.Pour.SomaekInto,
		}
		dinerFacts(view, diner)
		return ToolHit.hit(view)
	end

	-- the table top's faint outline under a tool (answers 73, 141): the Spots/<key> folder's own Pivot and Size, or seated
	-- at a tablet place the found top's part
	local function top(s: Sense, key: string?)
		if s.outline ~= topOutline then
			topOutline, topId = s.outline, nil -- a new hand: its outlines are new
		end
		local id = if key ~= nil then Hand.ref(key, TOP) else nil
		if id == topId then
			return
		end
		if topId ~= nil then
			s.outline:spot(topId, nil, 0)
			s.outline:top(nil, 0)
		end
		topId = id
		if id == nil or key == nil then
			return
		end
		local part = if s.standing then nil else s.scene.topPart
		local folder = if part == nil then folderOf(key) else nil
		if part ~= nil then
			s.outline:top(part, H.GlowDim)
		elseif folder ~= nil then
			s.outline:spot(id, folder, H.GlowDim)
		elseif warnedTop[key] ~= true then
			warnedTop[key] = true
			warn("HandTools: table " .. key .. " has no Spots folder and no found top: its top shows no outline")
		end
	end

	local function ghostModel(tool: Tool): Model?
		if ghost.tool ~= tool then
			local old = ghost.model
			if old ~= nil then
				old:Destroy()
			end
			ghost.tool, ghost.model = tool, ghostOf(tool, E.HeldName, T.UtensilAttribute)
		end
		return ghost.model
	end

	function tools.hover(s: Sense, heldKind: string?, heldModel: Instance?): (string?, Instance?)
		local rec, tool = tools.out(s.character)
		if rec == nil or tool == nil then
			top(s, nil)
			return heldKind, heldModel
		end
		local hit = hitFor(s, nil)
		top(s, if hit.ownTable then hit.key else nil)
		if not hit.ownTable then
			return nil, nil
		end
		local intent = ToolIntent.press({ tool = rec, bottle = false, busy = false }, hit, I.Click)
		if ONTO[intent.intent] == true then
			s.hovered, s.landing = intent.spot, intent.at
		end
		return rec.kind, ghostModel(tool)
	end

	local function sendTool(act: string, kind: string, ...: any): boolean
		if not limiter.allow(player, act, os.clock()) then
			return false
		end
		local r = deps.remote(ToolNames.REMOTE.Tools, ToolNames.REMOTE_CLASS[ToolNames.REMOTE.Tools])
		if r == nil or not r:IsA(ToolNames.REMOTE_CLASS[ToolNames.REMOTE.Tools]) then
			return false
		end
		seq += 1
		pending[seq] = { act = act, kind = kind }
		(r :: RemoteEvent):FireServer(seq, act, ...)
		return true
	end

	local function isLeft(): boolean
		return player:GetAttribute(H.LeftHandedAttr) == true
	end

	-- the Tool's Grade attribute as a grade, nil for none or a value that is not one
	local function gradeOf(tool: Tool): EatDepthNames.Grade?
		local grade = tool:GetAttribute(A.Grade)
		return if type(grade) == "string" then GRADES[grade] else nil
	end

	-- a use of a kind ToolReact doesn't type: the act, the use's own gesture and sound
	local function useOwn(character: Model, tool: Tool, kind: string)
		local u: ToolAnim.Use = ToolAnim.useFor(kind, tool:GetAttribute(T.BurntAttribute) == true)
		if not sendTool(ACT.Use, kind) then
			return
		end
		anim:play(character, u)
		local sound = ToolAnim.soundFor(u, T.Sounds)
		if sound ~= nil then
			deps.play(sound)
		end
	end

	-- a bite or sip, then the act: ToolReact picks the gesture, the reaction that follows it and the eater's own sound
	-- (others hear BiteMoment, not this). A gesture Kit has no animation id for falls back to the use's own (ToolAnim);
	-- the reaction starts when the gesture's window ends
	local function use(character: Model, tool: Tool, kind: string)
		if reactCfg.ByKind[kind] == nil then
			useOwn(character, tool, kind) -- a kind ToolReact has no type for (Rice, Bottle): the use's own gesture and sound
			return
		end
		local hotUntil, item = tool:GetAttribute(A.HotUntil), tool:GetAttribute(A.Id)
		local left = isLeft()
		local react = ToolReact.of({
			kind = kind,
			item = if type(item) == "string" then item else nil,
			grade = gradeOf(tool),
			hotUntil = if type(hotUntil) == "number" then hotUntil else nil,
			now = workspace:GetServerTimeNow(),
			left = left,
		}, tools.company(character), reactCfg)
		if not sendTool(ACT.Use, kind) then
			return
		end
		if not anim:playClip(character, react.use, false) then
			anim:play(character, ToolAnim.useFor(kind, tool:GetAttribute(T.BurntAttribute) == true))
		end
		deps.play(react.sound)
		local gestureEnds = anim:pausedUntil()
		if react.reaction ~= nil and gestureEnds ~= nil then
			anim:react(character, react.reaction, math.max(0, gestureEnds - workspace:GetServerTimeNow()))
		end
	end

	-- a blow on a hot piece: its act, the BlowCool clip (a use's own gesture while Kit has no id for it) and the sound
	local function blow(character: Model, tool: Tool, kind: string)
		if not sendTool(ACT.Blow, kind) then
			return
		end
		if not anim:playClip(character, E.React.Clips.Blow.Key, isLeft()) then
			anim:play(character, ToolAnim.useFor(kind, tool:GetAttribute(T.BurntAttribute) == true))
		end
		deps.play(E.React.Sounds.Blow)
	end

	-- a held press ends: released early it is a bite (Use, with its gesture), held to Kit.Food.Eat.Hot.HoldSeconds it is a
	-- blow (Blow), sent at once and not waited on
	local function holdResult(result: HandHold.Result?)
		if result == nil then
			return
		end
		local character = player.Character
		if character == nil then
			return
		end
		local _, tool = tools.out(character)
		if tool == nil then
			return
		elseif result.act == ACT.Blow then
			blow(character, tool, result.kind)
		else
			use(character, tool, result.kind)
		end
	end

	-- a press ToolIntent made a hold of (a hot piece out) starts waiting on its release; the blow goes out when the hold
	-- length has passed
	local function beginHold(input: ToolIntent.Input, kind: string)
		hold:begin(input, kind, os.clock())
		task.delay(E.Hot.HoldSeconds, function()
			holdResult(hold:step(os.clock()))
		end)
	end

	-- an act onto a spot of the table: its key, its own spot id and the landing in the world
	local function onto(s: Sense, intent: ToolIntent.Intent, kind: string)
		local spot, at, key = intent.spot, intent.at, intent.key
		local id = ToolHit.wireSpot(spot, if s.standing then s.scene.spotId else nil)
		if spot == nil or at == nil or key == nil or id == nil then
			warn("HandTools: " .. intent.intent .. " with no spot to land on: not sent")
			return
		end
		sendTool(intent.intent, kind, key, id, s.scene:landingWorld(spot, at))
	end

	local function handIntent(act: Hand.Act, key: string?, id: string?, pour: boolean): HandIntent.Intent
		return { act = act, tick = false, pour = pour, key = key, id = id }
	end

	local function act(s: Sense?, intent: ToolIntent.Intent, rec: ToolIntent.Tool, tool: Tool, character: Model)
		local name = intent.intent
		if name == N.Use then
			use(character, tool, rec.kind)
		elseif name == N.Drop then
			sendTool(ACT.Drop, rec.kind)
		elseif ONTO[name] == true and s ~= nil then
			onto(s, intent, rec.kind)
		elseif (name == N.Fold or name == N.Mix) and intent.key ~= nil and intent.id ~= nil then
			sendTool(name, rec.kind, intent.key, intent.id)
		end
	end

	function tools.press(s: Sense?, diner: Model?, input: ToolIntent.Input): (boolean, HandIntent.Intent?)
		local character = if s ~= nil then s.character else player.Character
		if character == nil or WorkStandDown.out(character, T.GearAttribute) then
			return false, nil -- none, or a work tool has the press
		end
		local rec, tool = tools.out(character)
		local heldKind = character:GetAttribute(Hand.ATTR.HeldKind)
		local bottle = rec == nil and type(heldKind) == "string" and HandTarget.POURS[heldKind] == true
		if rec == nil and not bottle then
			return false, nil
		end
		local hit = if s ~= nil then hitFor(s, diner) else ToolIntent.emptyHit()
		local intent = ToolIntent.press({ tool = rec, bottle = bottle, busy = anim:busy() }, hit, input)
		local name = intent.intent
		if name == N.Pour then
			return true, handIntent(Hand.ACT.PourBegin, intent.key, intent.id, true)
		elseif name == N.Pick then
			return true, handIntent(Hand.ACT.Pick, intent.key, intent.id, false)
		elseif name == N.Hold then
			beginHold(input, if rec ~= nil then rec.kind else "")
			return true, nil
		elseif name == N.None then
			if intent.why == W.Mismatch or intent.why == W.Empty then
				deps.play(H.Sounds.Spot)
			end
			return rec ~= nil or intent.why ~= W.Nothing, nil
		end
		if rec ~= nil and tool ~= nil then
			act(s, intent, rec, tool, character)
		end
		return true, nil
	end

	-- the answers: a refused use's gesture stops; a landed put back sounds; Spot ticks
	deps.listen(
		ToolNames.REMOTE.ToolsResult,
		ToolNames.REMOTE_CLASS[ToolNames.REMOTE.ToolsResult],
		function(n: any, ok: any, why: any)
			local sent = if type(n) == "number" then pending[n] else nil
			if sent == nil then
				return
			end
			pending[n] = nil
			if ok == true then
				if sent.act == ACT.PutBack or sent.act == ACT.Dip then
					deps.play(ToolAnim.placeSound(sent.kind, T.Sounds))
				end
				return
			end
			if sent.act == ACT.Use then
				anim:stop()
			end
			if why == ToolNames.REASON.Spot then
				deps.play(H.Sounds.Spot)
			end
		end
	)

	-- a food or drink Tool in hand for the first time this session: picked up (answer 33)
	local charScope = Scope.new()
	deps.session:add(function()
		charScope:clean()
	end)
	local function watch(character: Model)
		charScope:clean()
		charScope:add(character.ChildAdded:Connect(function(child: Instance)
			local t = if child:IsA(ROBLOX.Tool) then toolOf(character, A.Kind) else nil
			if t == nil or t ~= child or heard[t.Name] == true then
				return
			end
			heard[t.Name] = true
			local kind = t:GetAttribute(A.Kind)
			if type(kind) == "string" then
				deps.play(ToolAnim.placeSound(kind, T.Sounds))
			end
		end))
	end
	deps.session:add(player.CharacterAdded:Connect(watch))
	local now = player.Character
	if now ~= nil then
		watch(now)
	end

	-- the keys: the drop, and the gamepad's bite or sip
	local DROP, USE = Enum.KeyCode:FromName(T.DropKey), Enum.KeyCode:FromName(T.Hotbar.Gamepad.Use)
	if DROP == nil or USE == nil then
		warn("HandTools: no Enum.KeyCode for Kit.Food.Tools.DropKey or Hotbar.Gamepad.Use: that key does nothing")
	end
	deps.session:add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not InputGate.reaches(processed, player:GetAttribute(Kit.PhotoMode.Attribute)) then
			return -- a UI or photo mode has it
		end
		if DROP ~= nil and input.KeyCode == DROP then
			tools.press(nil, nil, I.Backspace)
		elseif USE ~= nil and input.KeyCode == USE then
			tools.press(nil, nil, I.Gamepad)
		end
	end))
	-- an input's release (HandClient's InputEnded): the left button's, a touch's and the gamepad's Use end the hold they began
	function tools.release(input: InputObject)
		local released: ToolIntent.Input? = nil
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			released = I.Click
		elseif input.UserInputType == Enum.UserInputType.Touch then
			released = I.Tap
		elseif USE ~= nil and input.KeyCode == USE then
			released = I.Gamepad
		end
		if released ~= nil then
			holdResult(hold:release(released, os.clock()))
		end
	end
	return tools
end

return table.freeze(HandTools)
