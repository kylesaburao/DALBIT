--!strict
-- The house life's bodies and their animations (6b3-L, the Life split): a body built for a look (NpcBody.spawn), tagged
-- and counted, and the animations played over its base track. A body is NpcBody's record; this module adds
-- wholeTracks, overlay, overlayName, overlayFade, assetIds (asset overlay ids), overlayEnded, fadingName, fadingUntil
-- and group to it. npc.overlay is the overlay playing: its NpcAnimSlots record (the Over slot's, an identity to
-- compare).
-- The server plays nothing: an overlay and an asset overlay are the Over slot's records (NpcAnimSlots), a whole-body
-- loop is the Act slot's (NpcBody.setAction), and each client plays them.
-- An asset overlay (a seated pose) is one at a time and gives way to any other action: each start on any of the body's
-- slots (NpcAnimSlots.onPlayed) is sorted by its slot and record (DinerPoses.slotKind) and handled by DinerPoses.played
-- (any other action, the slot's own or another slot's, such as DalbitFood's NPC sips and toasts, stops the pose),
-- deferred (task.defer) so the handler sees the state the caller's code leaves. busy reads the slots' isPlaying.
--
--   LifeBodies.makeBody(look, name, group, build) -- a body for look (a plain one named name when nil; built by build,
--                                      -- HouseLooks.build when nil), tagged Kit.Npc.Tag and counted in NpcWalk.stats
--                                      -- under group (LifeNames.Group); a look whose build fails is built again
--                                      -- (Kit.Npc.BuildRetry), then plain (BuildRetry); nil when even that could not
--                                      -- be built (warned). Its
--                                      -- walk follows its tipsy level from birth (tipsyWalk, below)
--   LifeBodies.overlay(npc, name, weight) -- plays name over the base (nil: none) at weight (0..1, whole where nil); a
--                                      -- looping one already playing goes on, a once-off one (Kit.Npc.Once) plays again;
--                                      -- the overlay playing stops at its own fade (overlayAsset's, else Kit.Npc.Fade)
--   LifeBodies.overlayAsset(npc, name, id, priority, fade, ended) -> boolean -- plays the looping animation id as the
--                                      -- overlay named name (a seated pose, LifePoses), fading over fade seconds;
--                                      -- false for id 0 (no animation). ended (optional) runs once when it stops, by any
--                                      -- path; while it fades out, fading() names it
--   LifeBodies.busy(npc) -> boolean    -- an action plays on the body (DinerPoses.busy): the slot's once-off, or any
--                                      -- other slot's record that is no base and no asset overlay
--   LifeBodies.overlayPlaying(npc) -> boolean -- the overlay slot still holds and plays the overlay's record
--   LifeBodies.fading(npc) -> (string?, number) -- the asset overlay fading out and the os.clock() its fade ends
--   LifeBodies.wholeTrack(npc, name)   -- a whole-body loop played as the action (the hall DJ's), loaded on first use
--   LifeBodies.tipsyWalk(npc)          -- the body's walk for the Kit.Food.Tipsy.LevelAttribute on its model: at the
--                                      -- wobbly walk's level (Tipsy.effects' Walk) the Walk base track is the loop
--                                      -- Kit.Food.Tipsy.Walk.Anim (NpcBody.setWalk) and its own walk speed the wobbly
--                                      -- walk's for its height when slower (Tipsy.walkSpeed through SprintRules.base, the
--                                      -- player's rule), else the default walk at cfg.WalkSpeed (NpcBody.setWalkSpeed).
--                                      -- makeBody runs it at birth and on each change of the attribute (its connection
--                                      -- dropped when the model is destroyed);
--                                      -- a walk that does not load warns, at most every Kit.Food.Tipsy.WarnGap seconds
--                                      -- per body, and the usual walk stays
--   Every body from makeBody is also put in the sky cars' Characters collision group (SkyCarJoin), its connection
--   dropped when the model is destroyed
-- Kit values: Kit.Npc (Tag, Anim, Once, Fade, BuildRetry); Kit.Food.Tipsy (LevelAttribute, Effects, Walk, WarnGap).
-- Mirror of studio/npc/LifeBodies.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")

local D = require("./LifeDeps")
local S = require("./LifeState")
local BuildRetry = require("./BuildRetry")
local DinerPoses = require("./DinerPoses")
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimRecord = require("./NpcAnimRecord")
local NpcAnimSlots = require("./NpcAnimSlots")
local SkyCarJoin = require("./SkyCarJoin")

local NpcBody, NpcLooks, HouseLooks = D.NpcBody, D.NpcLooks, D.HouseLooks
local Tipsy, SprintRules = D.Tipsy, D.SprintRules
local C = D.Kit.Npc
local TIPSY = D.Kit.Food.Tipsy
local REACTION = DinerPoses.Reaction
local SLOT = NpcAnimNames.Slot
-- the slots busy reads (every slot a record plays on)
local PLAYED_SLOTS = table.freeze({ SLOT.Act, SLOT.Over, SLOT.Shot, SLOT.Walk, SLOT.Pose })

type Record = NpcAnimRecord.Record

-- a body (NpcBody's record) with the overlays this module adds
export type Npc = any

local LifeBodies = {}

-- SkyCarBodies.join, found on first use (the place may lack the sky car: nil then, and makeBody warns once)
local function findJoin(): SkyCarJoin.Join?
	local folder = ServerScriptService:FindFirstChild(SkyCarJoin.Name.Folder)
	local module = if folder ~= nil then folder:FindFirstChild(SkyCarJoin.Name.Module) else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, bodies = pcall(require, module)
	if ok and type(bodies) == "table" and type(bodies.join) == "function" then
		return bodies.join
	end
	return nil
end

-- every body in the sky cars' Characters group (SkyCarJoin), its join dropped with the model
local skyCarJoin = SkyCarJoin.new(findJoin, warn)

-- the body's walk for its tipsy level (the header)
local function tipsyWalk(npc: Npc)
	local value = npc.model:GetAttribute(TIPSY.LevelAttribute)
	local level = if type(value) == "number" then value else 0
	local wobbly = Tipsy.effects(TIPSY, level, false).Walk
	local slow = if wobbly then Tipsy.walkSpeed(TIPSY, Tipsy.heightScale(TIPSY, npc.humanoid.HipHeight)) else nil
	NpcBody.setWalkSpeed(npc, SprintRules.base(npc.cfg.WalkSpeed, slow))
	if NpcBody.setWalk(npc, if wobbly then TIPSY.Walk.Anim else nil) then
		return
	end
	local now = os.clock()
	if npc.walkWarnAt == nil or now - npc.walkWarnAt >= TIPSY.WarnGap then
		npc.walkWarnAt = now
		warn(
			"Life: " .. tostring(npc.name) .. "'s walk for tipsy level " .. level .. " did not load; it keeps its walk"
		)
	end
end

-- the kind of a record just started on one of the body's slots (the header)
local function kindOfSlot(npc: Npc, slot: string, rec: Record): string
	return DinerPoses.slotKind(slot, rec == npc.overlay, npc.assetIds[rec.id] ~= nil)
end

-- the overlay playing stops, at its own fade (overlayAsset's) or Kit.Npc.Fade; an asset overlay is named by fading()
-- till its fade ends, and its ended runs
local function stopOverlay(npc: Npc)
	local rec: Record?, ended = npc.overlay, npc.overlayEnded
	if rec ~= nil then
		local fade = if npc.overlayFade ~= nil then npc.overlayFade else C.Fade
		if npc.assetIds[rec.id] ~= nil then
			npc.fadingName, npc.fadingUntil = npc.overlayName, os.clock() + fade
		end
		NpcAnimSlots.stop(npc, SLOT.Over, fade)
	end
	npc.overlay, npc.overlayFade, npc.overlayEnded = nil, nil, nil
	if ended ~= nil then
		ended()
	end
end

-- a record started on one of the body's slots, handled at the deferred point (the header). A Pose kind's StopTrack
-- needs nothing: the client plays only each slot's current record, so a replaced pose is already gone
local function onSlotPlayed(npc: Npc, slot: string, rec: Record)
	local current: Record? = npc.overlay
	local posing = current ~= nil and npc.assetIds[current.id] ~= nil
	if DinerPoses.played(kindOfSlot(npc, slot, rec), posing) == REACTION.StopPose then
		stopOverlay(npc)
		npc.overlayName = nil
	end
end

-- tipsyWalk now and on each change of the level, and onSlotPlayed on each slot's start (NpcAnimSlots.onPlayed,
-- dropped with the body), until the model is destroyed
local function watch(npc: Npc)
	local model = npc.model
	local changed = model:GetAttributeChangedSignal(TIPSY.LevelAttribute):Connect(function()
		tipsyWalk(npc)
	end)
	NpcAnimSlots.onPlayed(npc, function(slot: string, rec: Record)
		task.defer(onSlotPlayed, npc, slot, rec)
	end)
	local ending
	ending = model.Destroying:Connect(function()
		changed:Disconnect()
		ending:Disconnect()
	end)
	tipsyWalk(npc)
end

-- a body for look (a plain one named name when nil; built by build, HouseLooks.build when nil), counted in
-- NpcWalk.stats under group ("house" or "staff"). A build that fails is tried again, then a plain body takes the
-- look's place (BuildRetry)
local function makeBody(look: any, name: string?, group: string, build: any): Npc?
	local retry = C.BuildRetry
	local npc = BuildRetry.run({
		name = tostring(name),
		look = look ~= nil,
		tries = retry.Tries,
		gap = retry.Gap,
	}, function(plain: boolean)
		if plain then
			return NpcBody.spawn({ name = name }, function(l)
				return NpcLooks.plain(l.name)
			end, S.cfg)
		end
		return NpcBody.spawn(look, if build ~= nil then build else HouseLooks.build, S.cfg)
	end, task.wait, warn)
	if npc == nil then
		return nil
	end
	CollectionService:AddTag(npc.model, C.Tag)
	npc.group = group
	npc.wholeTracks = {}
	npc.assetIds = {}
	skyCarJoin.attach(npc.model, function(cb: () -> ())
		local model: Model = npc.model
		local ending
		ending = model.Destroying:Connect(function()
			cb()
			ending:Disconnect()
		end)
	end)
	watch(npc)
	return npc
end

-- an Over record of id now (rate 1, on the server clock)
local function overRecord(
	id: number,
	looped: boolean,
	priority: string,
	fade: number,
	weight: number?,
	name: string
): Record
	return {
		id = id,
		clock = NpcAnimNames.Clock.Server,
		start = workspace:GetServerTimeNow(),
		rate = 1,
		looped = looped,
		name = name,
		weight = weight,
		priority = priority,
		fade = fade,
	}
end

-- the Over slot starts rec, which is the overlay (the record the slot keeps, a one-shot's with its seq)
local function playOver(npc: Npc, rec: Record)
	npc.overlay = rec
	NpcAnimSlots.play(npc, SLOT.Over, rec)
	npc.overlay = NpcAnimSlots.record(npc, SLOT.Over)
end

-- plays name over the base (nil: none) at weight (0..1, whole where nil) on the Over slot; a looping one already
-- playing goes on, a once-off one plays again
local function overlay(npc: Npc, name: string?, weight: number?)
	if npc.overlayName == name and not (name ~= nil and C.Once[name] == true) then
		return
	end
	stopOverlay(npc)
	npc.overlayName = name
	local id = if name ~= nil then C.Anim[name] else nil
	if name ~= nil and id ~= nil and id ~= 0 then
		local priority = NpcAnimNames.Priority.Action
		playOver(npc, overRecord(id, C.Once[name] ~= true, priority, C.Fade, weight, name))
	end
end

-- plays the looping animation id over the base as the overlay named name (a seated pose: b3's SeatPoses key, none of
-- Kit.Npc.Anim's names), fading in and out over fade seconds at priority; one already playing goes on. ended runs once
-- when it stops. False for id 0 (no animation): no overlay then
local function overlayAsset(
	npc: Npc,
	name: string,
	id: number,
	priority: Enum.AnimationPriority,
	fade: number,
	ended: (() -> ())?
): boolean
	if npc.overlayName == name and npc.overlay ~= nil then
		return true
	end
	stopOverlay(npc)
	npc.overlayName = nil
	if id == 0 then
		return false -- no animation (the client loads the track)
	end
	npc.assetIds[id] = true
	npc.overlayName, npc.overlayFade, npc.overlayEnded = name, fade, ended
	playOver(npc, overRecord(id, true, priority.Name, fade, nil, name))
	return true
end

-- the overlay slot still holds the overlay's record, and it still plays
local function overlayPlaying(npc: Npc): boolean
	local current = npc.overlay
	if current == nil then
		return false
	end
	return NpcAnimSlots.record(npc, SLOT.Over) == current and NpcAnimSlots.isPlaying(npc, SLOT.Over)
end

-- an action plays on the body: the slot's once-off, or another slot's record (DinerPoses.busy)
local function busy(npc: Npc): boolean
	local name = npc.overlayName
	local slotOnce = name ~= nil and C.Once[name] == true and overlayPlaying(npc)
	local kinds: { string } = {}
	for _, slot in PLAYED_SLOTS do
		local rec = NpcAnimSlots.record(npc, slot)
		if rec ~= nil and NpcAnimSlots.isPlaying(npc, slot) then
			table.insert(kinds, kindOfSlot(npc, slot, rec))
		end
	end
	return DinerPoses.busy(slotOnce, kinds)
end

-- the asset overlay fading out, and the os.clock() its fade ends
local function fading(npc: Npc): (string?, number)
	return npc.fadingName, if npc.fadingUntil ~= nil then npc.fadingUntil else 0
end

-- a whole-body loop played as the action (the hall DJ's, as Hina's)
local function wholeTrack(npc: Npc, name: string): any
	local t = npc.wholeTracks[name]
	if t == nil then
		t = NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, true) or false
		npc.wholeTracks[name] = t
	end
	return t or nil
end

LifeBodies.makeBody = makeBody
LifeBodies.overlay = overlay
LifeBodies.overlayAsset = overlayAsset
LifeBodies.busy = busy
LifeBodies.overlayPlaying = overlayPlaying
LifeBodies.fading = fading
LifeBodies.wholeTrack = wholeTrack
LifeBodies.tipsyWalk = tipsyWalk

return LifeBodies
