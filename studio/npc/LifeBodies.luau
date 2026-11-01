--!strict
-- The house life's bodies and their animations (6b3-L, the Life split): a body built for a look (NpcBody.spawn), tagged
-- and counted, and the animations played over its base track. A body is NpcBody's record; this module adds overlays,
-- wholeTracks, overlay, overlayName, overlayFade, assetTracks (track -> AssetTrack), overlayEnded, fadingName,
-- fadingUntil and group to it.
-- An asset overlay (a seated pose) is one track at a time and gives way to any other action: each track the body's
-- Animator starts is sorted by DinerPoses.Track and handled by DinerPoses.played (a second pose stops at once; any
-- other action, the slot's own or one played outside it, such as DalbitFood's NPC sips and toasts, stops the pose).
-- Every stop of the slot also sweeps the body's asset tracks (stopStrays), so a pose track whose Stop did not take is
-- stopped again however the slot was cleared.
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

local NpcBody, NpcLooks, HouseLooks = D.NpcBody, D.NpcLooks, D.HouseLooks
local Tipsy, SprintRules = D.Tipsy, D.SprintRules
local C = D.Kit.Npc
local TIPSY = D.Kit.Food.Tipsy
local TRACK, REACTION = DinerPoses.Track, DinerPoses.Reaction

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
local function stopOverlay(npc: Npc)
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

-- tipsyWalk now and on each change of the level, and onPlayed on each track started, until the model is destroyed
local function watch(npc: Npc)
	local model = npc.model
	local changed = model:GetAttributeChangedSignal(TIPSY.LevelAttribute):Connect(function()
		tipsyWalk(npc)
	end)
	local played = npc.animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		onPlayed(npc, track)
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

-- plays name over the base (nil: none) at weight (0..1, whole where nil); a looping one already playing goes on, a
-- once-off one plays again
local function overlay(npc: Npc, name: string?, weight: number?)
	if npc.overlayName == name and not (name ~= nil and C.Once[name] == true) then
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

-- an action plays on the body: the slot's once-off, or a track outside the slot (DinerPoses.busy)
local function busy(npc: Npc): boolean
	local name, t = npc.overlayName, npc.overlay
	local slotOnce = name ~= nil and C.Once[name] == true and t ~= nil and t.IsPlaying
	local kinds: { string } = {}
	for _, track in npc.animator:GetPlayingAnimationTracks() do
		table.insert(kinds, kindOf(npc, track))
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
LifeBodies.stopStrays = stopStrays
LifeBodies.fading = fading
LifeBodies.wholeTrack = wholeTrack
LifeBodies.tipsyWalk = tipsyWalk

return LifeBodies
