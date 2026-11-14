--!strict
-- The house life's bodies and their animations (6b3-L, the Life split): a body built for a look (NpcBody.spawn), tagged
-- and counted, and the animations played over its base track. A body is NpcBody's record; this module adds overlays,
-- wholeTracks, overlay, overlayName, overlayFade, assetTracks (track -> AssetTrack), assetIds (asset overlay ids),
-- overlayEnded, fadingName, fadingUntil and group to it. npc.overlay is the overlay playing: its track with the switch
-- off, its NpcAnimSlots record (the Over slot's, an identity to compare) with the switch on.
-- An asset overlay (a seated pose) is one track at a time and gives way to any other action: each track the body's
-- Animator starts is sorted by DinerPoses.Track and handled by DinerPoses.played (a second pose stops at once; any
-- other action, the slot's own or one played outside it, such as DalbitFood's NPC sips and toasts, stops the pose).
-- Every stop of the slot also sweeps the body's asset tracks (stopStrays), so a pose track whose Stop did not take is
-- stopped again however the slot was cleared.
-- The switch (NpcAnimSlots.enabled, Kit.Npc.ClientAnim): off, all of the above plays here on the body's Animator. On,
-- the server plays nothing: an overlay and an asset overlay are the Over slot's records (NpcAnimSlots), a whole-body
-- loop is the Act slot's (NpcBody.setAction), and each start on any of the body's slots (NpcAnimSlots.onPlayed) is
-- handled as AnimationPlayed's was, deferred to the same point (task.defer: AnimationPlayed fires deferred, so the
-- handler sees the state the caller's code leaves, as the off path does). A start is sorted by its slot and record
-- (DinerPoses.slotKind). busy reads the slots' isPlaying, and nothing plays outside a slot, so there are no strays
-- (stopStrays finds none).
--
--   LifeBodies.makeBody(look, name, group, build) -- a body for look (a plain one named name when nil; built by build,
--                                      -- HouseLooks.build when nil), tagged Kit.Npc.Tag and counted in NpcWalk.stats
--                                      -- under group (LifeNames.Group); nil when it could not be built (warned). Its
--                                      -- walk follows its tipsy level from birth (tipsyWalk, below)
--   LifeBodies.overlay(npc, name, weight) -- plays name over the base (nil: none) at weight (0..1, whole where nil); a
--                                      -- looping one already playing goes on, a once-off one (Kit.Npc.Once) plays again;
--                                      -- the overlay playing stops at its own fade (overlayAsset's, else Kit.Npc.Fade)
--   LifeBodies.overlayAsset(npc, name, id, priority, fade, ended) -> boolean -- plays the looping animation id as the
--                                      -- overlay named name (a seated pose, LifePoses), fading over fade seconds;
--                                      -- false when it does not load. ended (optional) runs once when it stops, by any
--                                      -- path; while it fades out, fading() names it
--   LifeBodies.busy(npc) -> boolean    -- an action plays on the body (DinerPoses.busy): the slot's once-off, or any
--                                      -- track played outside the slot that is no base track and no asset overlay
--   LifeBodies.overlayPlaying(npc) -> boolean -- the overlay slot holds a track (or record) that still plays
--   LifeBodies.stopStrays(npc) -> number -- stops each asset track still playing outside the slot past its last stop's
--                                      -- fade (DinerPoses.stray) at its own fade, warning once per track per play;
--                                      -- the count stopped
--   LifeBodies.fading(npc) -> (string?, number) -- the asset overlay fading out and the os.clock() its fade ends
--   LifeBodies.wholeTrack(npc, name)   -- a whole-body loop played as the action (the hall DJ's), loaded on first use
--   LifeBodies.tipsyWalk(npc)          -- the body's walk for the Kit.Food.Tipsy.LevelAttribute on its model: at the
--                                      -- wobbly walk's level (Tipsy.effects' Walk) the Walk base track is the loop
--                                      -- Kit.Food.Tipsy.Walk.Anim (NpcBody.setWalk) and its own walk speed the wobbly
--                                      -- walk's for its height when slower (Tipsy.walkSpeed through SprintRules.base, the
--                                      -- player's rule), else the default walk at cfg.WalkSpeed (NpcBody.setWalkSpeed).
--                                      -- makeBody runs it at birth and on each change of the attribute (its connection
--                                      -- dropped when the model is destroyed, with the Animator's AnimationPlayed one);
--                                      -- a walk that does not load warns, at most every Kit.Food.Tipsy.WarnGap seconds
--                                      -- per body, and the usual walk stays
-- Kit values: Kit.Npc (Tag, Anim, Once, Fade); Kit.Food.Tipsy (LevelAttribute, Effects, Walk, WarnGap).
-- Mirror of studio/npc/LifeBodies.luau in the project folder.
local CollectionService = game:GetService("CollectionService")

local D = require("./LifeDeps")
local S = require("./LifeState")
local DinerPoses = require("./DinerPoses")
local NpcAnimNames = require("./NpcAnimNames")
local NpcAnimRecord = require("./NpcAnimRecord")
local NpcAnimSlots = require("./NpcAnimSlots")

local NpcBody, NpcLooks, HouseLooks = D.NpcBody, D.NpcLooks, D.HouseLooks
local Tipsy, SprintRules = D.Tipsy, D.SprintRules
local C = D.Kit.Npc
local TIPSY = D.Kit.Food.Tipsy
local TRACK, REACTION = DinerPoses.Track, DinerPoses.Reaction
local SLOT = NpcAnimNames.Slot
-- the slots busy reads with the switch on (every slot a record plays on)
local PLAYED_SLOTS = table.freeze({ SLOT.Act, SLOT.Over, SLOT.Shot, SLOT.Walk, SLOT.Pose })

type Record = NpcAnimRecord.Record

-- a body (NpcBody's record) with the overlays this module adds
export type Npc = any
-- an asset overlay's track record: its overlay name, its fade, the os.clock() its last stop's fade ends (nil: never
-- stopped) and whether a stray stop of it warned since it last played
export type AssetTrack = { name: string, fade: number, stopUntil: number?, warned: boolean }

local LifeBodies = {}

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

-- the kind of a track just started on the body (DinerPoses.Track)
local function kindOf(npc: Npc, track: AnimationTrack): string
	if track == npc.overlay then
		return TRACK.Own
	end
	if npc.assetTracks[track] ~= nil then
		return TRACK.Pose
	end
	for _, t in npc.baseTracks do
		if t == track then
			return TRACK.Base
		end
	end
	for _, t in npc.walkTracks or {} do
		if t == track then
			return TRACK.Base
		end
	end
	return TRACK.Action
end

-- switch on: the kind of a record just started on one of the body's slots (the header)
local function kindOfSlot(npc: Npc, slot: string, rec: Record): string
	return DinerPoses.slotKind(slot, rec == npc.overlay, npc.assetIds[rec.id] ~= nil)
end

-- an asset track stops over fade seconds, its stop's fade end kept (DinerPoses.stray)
local function stopAsset(t: AnimationTrack, rec: AssetTrack, fade: number)
	t:Stop(fade)
	rec.stopUntil = os.clock() + fade
end

-- each asset track still playing outside the slot past its last stop's fade stops at its own fade (the header)
local function stopStrays(npc: Npc): number
	local now, count = os.clock(), 0
	for t, rec in npc.assetTracks :: { [AnimationTrack]: AssetTrack } do
		if DinerPoses.stray({ slot = t == npc.overlay, playing = t.IsPlaying, stopUntil = rec.stopUntil }, now) then
			if not rec.warned then
				rec.warned = true
				warn(
					"LifeBodies: "
						.. tostring(npc.name)
						.. "'s "
						.. rec.name
						.. " still played outside its slot; stopped"
				)
			end
			stopAsset(t, rec, rec.fade)
			count += 1
		end
	end
	return count
end

-- the overlay playing stops, at its own fade (overlayAsset's) or Kit.Npc.Fade; an asset overlay is named by fading()
-- till its fade ends, and its ended runs. Then any stray asset track stops too (stopStrays)
local function stopOverlayOn(npc: Npc)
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

local function stopOverlay(npc: Npc)
	if NpcAnimSlots.enabled() then
		stopOverlayOn(npc)
		return
	end
	local t, ended = npc.overlay, npc.overlayEnded
	if t ~= nil then
		local fade = if npc.overlayFade ~= nil then npc.overlayFade else C.Fade
		local rec: AssetTrack? = npc.assetTracks[t]
		if rec ~= nil then
			stopAsset(t, rec, fade)
			npc.fadingName, npc.fadingUntil = npc.overlayName, os.clock() + fade
		else
			t:Stop(fade)
		end
	end
	npc.overlay, npc.overlayFade, npc.overlayEnded = nil, nil, nil
	stopStrays(npc)
	if ended ~= nil then
		ended()
	end
end

-- a track the body's Animator started (DinerPoses.played): a second pose stops at once (unless it is one fading out
-- of the slot, whose start this deferred handler sees late), any other action stops the pose
local function onPlayed(npc: Npc, track: AnimationTrack)
	local posing = npc.overlay ~= nil and npc.assetTracks[npc.overlay] ~= nil
	local reaction = DinerPoses.played(kindOf(npc, track), posing)
	if reaction == REACTION.StopTrack then
		local rec: AssetTrack = npc.assetTracks[track]
		-- playing: its start counts whatever IsPlaying reads now (DinerPoses.played)
		if DinerPoses.stray({ slot = false, playing = true, stopUntil = rec.stopUntil }, os.clock()) then
			stopAsset(track, rec, 0) -- 0: no fade, a second pose is never seen
		end
	elseif reaction == REACTION.StopPose then
		stopOverlay(npc)
		npc.overlayName = nil
	end
end

-- switch on: a record started on one of the body's slots, handled at the deferred point (the header). A Pose kind's
-- StopTrack needs nothing: the client plays only each slot's current record, so a replaced pose is already gone
local function onSlotPlayed(npc: Npc, slot: string, rec: Record)
	local current: Record? = npc.overlay
	local posing = current ~= nil and npc.assetIds[current.id] ~= nil
	if DinerPoses.played(kindOfSlot(npc, slot, rec), posing) == REACTION.StopPose then
		stopOverlay(npc)
		npc.overlayName = nil
	end
end

-- tipsyWalk now and on each change of the level, and onPlayed on each track started (with the switch on, on each
-- slot's start, NpcAnimSlots.onPlayed, dropped with the body), until the model is destroyed
local function watch(npc: Npc)
	local model = npc.model
	local changed = model:GetAttributeChangedSignal(TIPSY.LevelAttribute):Connect(function()
		tipsyWalk(npc)
	end)
	local played = npc.animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		onPlayed(npc, track)
	end)
	NpcAnimSlots.onPlayed(npc, function(slot: string, rec: Record)
		if NpcAnimSlots.enabled() then
			task.defer(onSlotPlayed, npc, slot, rec)
		end
	end)
	local ending
	ending = model.Destroying:Connect(function()
		changed:Disconnect()
		played:Disconnect()
		ending:Disconnect()
	end)
	tipsyWalk(npc)
end

-- a body for look (a plain one named name when nil; built by build, HouseLooks.build when nil), counted in
-- NpcWalk.stats under group ("house" or "staff")
local function makeBody(look: any, name: string?, group: string, build: any): Npc?
	local npc, err
	if look ~= nil then
		npc, err = NpcBody.spawn(look, if build ~= nil then build else HouseLooks.build, S.cfg)
	else
		npc, err = NpcBody.spawn({ name = name }, function(l)
			return NpcLooks.plain(l.name)
		end, S.cfg)
	end
	if npc == nil then
		warn("Life: skipping " .. tostring(name) .. ": " .. tostring(err))
		return nil
	end
	CollectionService:AddTag(npc.model, C.Tag)
	npc.group = group
	npc.overlays = {}
	npc.wholeTracks = {}
	npc.assetTracks = {}
	npc.assetIds = {}
	watch(npc)
	return npc
end

-- an upper-body animation over the base track (walk, idle or sit), loaded on first use; false when it has no id
local function overlayTrack(npc: Npc, name: string): AnimationTrack?
	local t = npc.overlays[name]
	if t == nil then
		local loaded = NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, not C.Once[name])
		t = if loaded ~= nil then loaded else false
		npc.overlays[name] = t
	end
	return if t == false then nil else t
end

-- switch on: an Over record of id now (rate 1, on the server clock)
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

-- switch on: the Over slot starts rec, which is the overlay (the record the slot keeps, a one-shot's with its seq)
local function playOver(npc: Npc, rec: Record)
	npc.overlay = rec
	NpcAnimSlots.play(npc, SLOT.Over, rec)
	npc.overlay = NpcAnimSlots.record(npc, SLOT.Over)
end

-- switch on: overlay's (below), on the Over slot
local function overlayOn(npc: Npc, name: string?, weight: number?)
	stopOverlay(npc)
	npc.overlayName = name
	local id = if name ~= nil then C.Anim[name] else nil
	if name ~= nil and id ~= nil and id ~= 0 then
		local priority = NpcAnimNames.Priority.Action
		playOver(npc, overRecord(id, C.Once[name] ~= true, priority, C.Fade, weight, name))
	end
end

-- plays name over the base (nil: none) at weight (0..1, whole where nil); a looping one already playing goes on, a
-- once-off one plays again
local function overlay(npc: Npc, name: string?, weight: number?)
	if npc.overlayName == name and not (name ~= nil and C.Once[name] == true) then
		return
	end
	if NpcAnimSlots.enabled() then
		overlayOn(npc, name, weight)
		return
	end
	stopOverlay(npc)
	npc.overlayName = name
	local t = if name ~= nil then overlayTrack(npc, name) else nil
	if t ~= nil then
		-- the slot's before it plays, so its start is the slot's own (onPlayed)
		npc.overlay = t
		t:Play(C.Fade, weight or 1)
	end
end

-- plays the looping animation id over the base as the overlay named name (a seated pose: b3's SeatPoses key, none of
-- Kit.Npc.Anim's names, so the two share the overlays cache), fading in and out over fade seconds at priority; one
-- already playing goes on. ended runs once when it stops. False when its track does not load (NpcBody.loadTrack warns
-- a failed load): no overlay then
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
	if NpcAnimSlots.enabled() then
		if id == 0 then
			return false -- no animation (the client loads the track)
		end
		npc.assetIds[id] = true
		npc.overlayName, npc.overlayFade, npc.overlayEnded = name, fade, ended
		playOver(npc, overRecord(id, true, priority.Name, fade, nil, name))
		return true
	end
	local t = npc.overlays[name]
	if t == nil then
		local loaded = NpcBody.loadTrack(npc.animator, id, priority, true)
		t = if loaded ~= nil then loaded else false
		npc.overlays[name] = t
	end
	if t == false then
		return false
	end
	local rec: AssetTrack? = npc.assetTracks[t]
	if rec == nil then
		npc.assetTracks[t] = { name = name, fade = fade, stopUntil = nil, warned = false }
	else
		rec.fade, rec.stopUntil, rec.warned = fade, nil, false
	end
	-- the slot's before it plays, so its start is the slot's own (onPlayed)
	npc.overlay, npc.overlayName, npc.overlayFade, npc.overlayEnded = t, name, fade, ended
	t:Play(fade)
	return true
end

-- the overlay slot holds a track (switch on: its record, still the Over slot's) that still plays
local function overlayPlaying(npc: Npc): boolean
	local current = npc.overlay
	if current == nil then
		return false
	elseif NpcAnimSlots.enabled() then
		return NpcAnimSlots.record(npc, SLOT.Over) == current and NpcAnimSlots.isPlaying(npc, SLOT.Over)
	end
	return current.IsPlaying
end

-- an action plays on the body: the slot's once-off, or a track outside the slot (DinerPoses.busy)
local function busy(npc: Npc): boolean
	local name = npc.overlayName
	local slotOnce = name ~= nil and C.Once[name] == true and overlayPlaying(npc)
	local kinds: { string } = {}
	if NpcAnimSlots.enabled() then
		for _, slot in PLAYED_SLOTS do
			local rec = NpcAnimSlots.record(npc, slot)
			if rec ~= nil and NpcAnimSlots.isPlaying(npc, slot) then
				table.insert(kinds, kindOfSlot(npc, slot, rec))
			end
		end
	else
		for _, track in npc.animator:GetPlayingAnimationTracks() do
			table.insert(kinds, kindOf(npc, track))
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
LifeBodies.stopStrays = stopStrays
LifeBodies.fading = fading
LifeBodies.wholeTrack = wholeTrack
LifeBodies.tipsyWalk = tipsyWalk

return LifeBodies
