--!strict
-- The house life's bodies and their animations (6b3-L, the Life split): a body built for a look (NpcBody.spawn), tagged
-- and counted, and the animations played over its base track. A body is NpcBody's record; this module adds overlays,
-- wholeTracks, overlay, overlayName, overlayFade and group to it.
--
--   LifeBodies.makeBody(look, name, group, build) -- a body for look (a plain one named name when nil; built by build,
--                                      -- HouseLooks.build when nil), tagged Kit.Npc.Tag and counted in NpcWalk.stats
--                                      -- under group (LifeNames.Group); nil when it could not be built (warned). Its
--                                      -- walk follows its tipsy level from birth (tipsyWalk, below)
--   LifeBodies.overlay(npc, name, weight) -- plays name over the base (nil: none) at weight (0..1, whole where nil); a
--                                      -- looping one already playing goes on, a once-off one (Kit.Npc.Once) plays again;
--                                      -- the overlay playing stops at its own fade (overlayAsset's, else Kit.Npc.Fade)
--   LifeBodies.overlayAsset(npc, name, id, priority, fade) -> boolean -- plays the looping animation id as the overlay
--                                      -- named name (a seated pose, LifePoses), fading over fade seconds; false when it
--                                      -- does not load
--   LifeBodies.wholeTrack(npc, name)   -- a whole-body loop played as the action (the hall DJ's), loaded on first use
--   LifeBodies.tipsyWalk(npc)          -- the body's walk for the Kit.Food.Tipsy.LevelAttribute on its model: at the
--                                      -- wobbly walk's level (Tipsy.effects' Walk) the Walk base track is the loop
--                                      -- Kit.Food.Tipsy.Walk.Anim (NpcBody.setWalk) and its own walk speed the wobbly
--                                      -- walk's for its height when slower (Tipsy.walkSpeed through SprintRules.base, the
--                                      -- player's rule), else the default walk at cfg.WalkSpeed (NpcBody.setWalkSpeed).
--                                      -- makeBody runs it at birth and on each change of the attribute (its connection
--                                      -- dropped when the model is destroyed); a walk that does not load warns, at most
--                                      -- every Kit.Food.Tipsy.WarnGap seconds per body, and the usual walk stays
-- Kit values: Kit.Npc (Tag, Anim, Once, Fade); Kit.Food.Tipsy (LevelAttribute, Effects, Walk, WarnGap).
-- Mirror of studio/npc/LifeBodies.luau in the project folder.
local CollectionService = game:GetService("CollectionService")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any

local NpcBody, NpcLooks, HouseLooks = D.NpcBody, D.NpcLooks, D.HouseLooks
local Tipsy, SprintRules = D.Tipsy, D.SprintRules
local C = D.Kit.Npc
local TIPSY = D.Kit.Food.Tipsy

-- a body (NpcBody's record) with the overlays this module adds
export type Npc = any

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

-- tipsyWalk now and on each change of the level, until the model is destroyed
local function watchTipsy(npc: Npc)
	local model = npc.model
	local changed = model:GetAttributeChangedSignal(TIPSY.LevelAttribute):Connect(function()
		tipsyWalk(npc)
	end)
	local ending
	ending = model.Destroying:Connect(function()
		changed:Disconnect()
		ending:Disconnect()
	end)
	tipsyWalk(npc)
end

-- a body for look (a plain one named name when nil; built by build, HouseLooks.build when nil), counted in
-- NpcWalk.stats under group ("house" or "staff")
local function makeBody(look: any, name: string?, group: string, build: any): Npc?
	local npc, err
	if look then
		npc, err = NpcBody.spawn(look, build or HouseLooks.build, S.cfg)
	else
		npc, err = NpcBody.spawn({ name = name }, function(l)
			return NpcLooks.plain(l.name)
		end, S.cfg)
	end
	if not npc then
		warn("Life: skipping " .. tostring(name) .. ": " .. tostring(err))
		return nil
	end
	CollectionService:AddTag(npc.model, C.Tag)
	npc.group = group
	npc.overlays = {}
	npc.wholeTracks = {}
	watchTipsy(npc)
	return npc
end

-- an upper-body animation over the base track (walk, idle or sit), loaded on first use; false when it has no id
local function overlayTrack(npc: Npc, name: string): any
	local t = npc.overlays[name]
	if t == nil then
		t = NpcBody.loadTrack(npc.animator, C.Anim[name], Enum.AnimationPriority.Action, not C.Once[name]) or false
		npc.overlays[name] = t
	end
	return t or nil
end

-- the overlay playing stops, at its own fade (overlayAsset's) or Kit.Npc.Fade
local function stopOverlay(npc: Npc)
	if npc.overlay then
		npc.overlay:Stop(if npc.overlayFade ~= nil then npc.overlayFade else C.Fade)
	end
	npc.overlay, npc.overlayFade = nil, nil
end

-- plays name over the base (nil: none) at weight (0..1, whole where nil); a looping one already playing goes on, a
-- once-off one plays again
local function overlay(npc: Npc, name: string?, weight: number?)
	if npc.overlayName == name and not (name and C.Once[name]) then
		return
	end
	stopOverlay(npc)
	npc.overlayName = name
	local t = name and overlayTrack(npc, name)
	if t then
		t:Play(C.Fade, weight or 1)
		npc.overlay = t
	end
end

-- plays the looping animation id over the base as the overlay named name (a seated pose: b3's SeatPoses key, none of
-- Kit.Npc.Anim's names, so the two share the overlays cache), fading in and out over fade seconds at priority; one
-- already playing goes on. False when its track does not load (NpcBody.loadTrack warns a failed load): no overlay then
local function overlayAsset(npc: Npc, name: string, id: number, priority: Enum.AnimationPriority, fade: number): boolean
	if npc.overlayName == name and npc.overlay then
		return true
	end
	stopOverlay(npc)
	npc.overlayName = nil
	local t = npc.overlays[name]
	if t == nil then
		t = NpcBody.loadTrack(npc.animator, id, priority, true) or false
		npc.overlays[name] = t
	end
	if not t then
		return false
	end
	t:Play(fade)
	npc.overlay, npc.overlayName, npc.overlayFade = t, name, fade
	return true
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
LifeBodies.wholeTrack = wholeTrack
LifeBodies.tipsyWalk = tipsyWalk

return LifeBodies
