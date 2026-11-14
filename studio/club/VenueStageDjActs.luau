--!strict
-- A show venue's DJ bodies and their acts (VenueStage's contract: each DJ's act, its role and slot attributes, its stand
-- and its stop), shared by the DJ runner's adapters (VenueStageDjs) and the swaps' (VenueStageSwaps).
--
--   VenueStageDjActs.djMove(st, npc, name, priority, looped) -> AnimationTrack?: a DJ's move loaded on its body; nil,
--       warned once a move, when the move has no animation or does not load
--   VenueStageDjActs.standsOn(npc, feet) -> boolean: whether the body already stands on feet
--   VenueStageDjActs.setOnLeg(st, npc, feet, why): a walking body set on a failed leg's end (warned), its walk going on
--   VenueStageDjActs.setAct(st, npc, name?): name loaded (one load a move per body) and made the body's act
--   VenueStageDjActs.drawAct(st, npc, names, used) -> string?: a move free of used while names has enough
--   VenueStageDjActs.roleAct(st, npc, playing, used) -> string?: the act of a DJ playing (one of Kit.ClubLife.DjLoops)
--       or not (one of Dances, free of used while it has enough)
--   VenueStageDjActs.markRole(npc, standing): the body's DjRole and DjSlot attributes for the clients
--   VenueStageDjActs.settleDj(st, npc): a DJ standing still, anchored, its act playing (its idle when it has none)
--   VenueStageDjActs.stopDj(npc): every track on a DJ's body stopped and its walk under way ended (with the clients
--       playing the NPCs, ClubAnim.on: its act through NpcBody.setAction, its drop move's Shot slot and its swap's path:
--       endWalk)
--   VenueStageDjActs.endWalk(npc): with the clients playing the NPCs, a swap's scripted walk under way cut short where
--       its path has it (ClubAnim.cancel), so no client drives a body another walk, a placing or a removal has taken
-- No module state.
local D = require("./ClubLifeDeps")
local DjRoster = require("./DjRoster")
local Parts = require("./VenueStageParts")
local ClubAnim = require("./ClubAnim")

local Kit, NpcBody, KeyedRandom = D.Kit, D.NpcBody, D.KeyedRandom
local C = Kit.ClubLife
local REASON = Parts.REASON

type Stage = Parts.Stage
type Npc = Parts.Npc

local VenueStageDjActs = {}

-- one of names, keyed by the venue and index
local function keyedName(st: Stage, names: { string }, index: number): string
	local u = KeyedRandom.unit({ st.venue.id, KeyedRandom.fromInt(index) })
	return names[math.clamp(math.floor(u * #names) + 1, 1, #names)]
end

-- a DJ's move loaded on its body; nil, warned once a move, when the move has no animation or does not load
function VenueStageDjActs.djMove(
	st: Stage,
	npc: Npc,
	name: string,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	local id = C.Anim[name]
	if id == nil or id == 0 then
		st.warn(REASON.MoveMissing, name)
		return nil
	end
	local track = NpcBody.loadTrack(npc.animator, id, priority, looped)
	if track == nil then
		st.warn(REASON.MoveFailed, name)
	end
	return track
end

-- whether a body already stands on feet: a walk there has nowhere to go
function VenueStageDjActs.standsOn(npc: Npc, feet: Vector3): boolean
	local up = Vector3.new(0, NpcBody.rootHeight(npc), 0)
	return (npc.root.Position - up - feet).Magnitude <= C.SpotReach
end

-- sets a walking body on a leg's end, its walk going on from there
function VenueStageDjActs.setOnLeg(st: Stage, npc: Npc, feet: Vector3, why: unknown)
	st.warn(REASON.LegFailed, tostring(why))
	npc.model:PivotTo(CFrame.new(feet) + Vector3.new(0, NpcBody.rootHeight(npc), 0))
end

-- loads npc's act name (one load a move per body), makes it its act; a move that won't load leaves it no act
function VenueStageDjActs.setAct(st: Stage, npc: Npc, name: string?)
	npc.actName = name
	if name == nil then
		npc.act = nil
		return
	end
	local track = npc.acts[name]
	if track == nil then
		local loaded = VenueStageDjActs.djMove(st, npc, name, Enum.AnimationPriority.Action, true)
		track = if loaded ~= nil then loaded else false
		npc.acts[name] = track
		npc.dances[name] = loaded
	end
	npc.act = if track ~= false then track else nil
end

-- a DJ's move, free of used while names has enough: keyed by the venue, the DJ's spawn and its picks so far
function VenueStageDjActs.drawAct(st: Stage, npc: Npc, names: { string }, used: { [string]: boolean }): string?
	npc.picks += 1
	local key = { st.venue.id, KeyedRandom.fromInt(npc.index), KeyedRandom.fromInt(npc.picks) }
	return DjRoster.pickMove(names, used, npc.actName, KeyedRandom.unit(key))
end

-- the act of a DJ playing (one of DjLoops) or not (one of Dances, free of used while it has enough)
function VenueStageDjActs.roleAct(st: Stage, npc: Npc, playing: boolean, used: { [string]: boolean }): string?
	if playing then
		return keyedName(st, C.DjLoops, npc.index)
	end
	npc.actName = nil
	local name = VenueStageDjActs.drawAct(st, npc, C.Dances, used)
	if name ~= nil then
		used[name] = true
	end
	return name
end

-- a DJ's DjRole attribute for the clients: while it stands, DjPrimary on the DJ playing (DjHandsUp's pick on a peak),
-- DjHype on any other; none on a walk or a swap (the stage's controller reads npc.role). The DJ playing's DjSlot too: the
-- stand it stands at is its deck (DjGear); any other has none
function VenueStageDjActs.markRole(npc: Npc, standing: boolean)
	npc.standing = standing
	local role = if npc.isHead == true then C.Client.DjPrimary else C.Client.DjHype
	npc.model:SetAttribute(C.Client.DjRole, if standing then role else nil)
	local deck = if standing then C.Client.DjDeck else C.Client.DjWalking
	npc.model:SetAttribute(C.Client.DjSlot, if npc.isHead == true then deck else nil)
end

-- a DJ standing still: anchored, its act playing (its idle when it has none)
function VenueStageDjActs.settleDj(st: Stage, npc: Npc)
	NpcBody.hold(npc, true)
	VenueStageDjActs.markRole(npc, true)
	if npc.act ~= nil then
		st.dance.perform(npc, npc.actName)
	else
		NpcBody.animate(npc)
	end
end

-- with the clients' play, a swap's walk under way cut short (the header)
function VenueStageDjActs.endWalk(npc: Npc)
	if ClubAnim.on() then
		ClubAnim.cancel(npc)
	end
end

-- stops every track on a DJ's body and ends its walk under way: nothing plays on it again
function VenueStageDjActs.stopDj(npc: Npc)
	npc.walks += 1
	npc.act = nil
	NpcBody.setAction(npc, nil)
	NpcBody.setBase(npc, nil)
	VenueStageDjActs.endWalk(npc)
	if ClubAnim.on() then
		ClubAnim.stop(npc, ClubAnim.names().Slot.Shot, C.Fade)
	else
		for _, track in npc.moves do
			if track ~= false then
				track:Stop(C.Fade)
			end
		end
	end
	table.clear(npc.moves)
end

return table.freeze(VenueStageDjActs)
