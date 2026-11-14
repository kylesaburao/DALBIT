--!strict
-- A show venue's DJs on the server (VenueStage's contract: the DJs): the cast from the entry's Djs.Cast, a VenueDjs runner
-- at the geometry's Sets with this module's adapters (spawn, remove, walkPath, place, face, play, role, stage), its
-- swaps (VenueStageSwaps) and the mix state (VenueStageMix).
--
--   VenueStageDjs.start(st, looks, djs): the DJs run; st.djs is their runner, its stop on st.stops. A part missing (no
--       Cast, no cast found, no walk, no DJ values, no runner) is warned and runs nothing
-- No module state: each venue's lives in its Stage.
local D = require("./ClubLifeDeps")
local DjActs = require("./VenueStageDjActs")
local N = require("./ClubLifeNames")
local Parts = require("./VenueStageParts")
local Speech = require("./ClubLifeSpeech")
local StageMix = require("./VenueStageMix")
local StageSwaps = require("./VenueStageSwaps")
local VenueDjs = require("./VenueDjs")
local VenueGeometry = require("./VenueGeometry")
local VenueLooks = require("./VenueLooks")
local VenueRun = require("./VenueRun")

local Kit, NpcBody, NpcWalk, KeyedRandom = D.Kit, D.NpcBody, D.NpcWalk, D.KeyedRandom
local C = Kit.ClubLife
local REASON = Parts.REASON
local world, facing, subscribe, waitIn, spawnBody =
	Parts.world, Parts.facing, Parts.subscribe, Parts.waitIn, Parts.spawnBody

type Stage = Parts.Stage
type Npc = Parts.Npc
type Point = Parts.Point
type Look = Parts.Look

-- a quiet walk: this module warns a failed leg once and sets the body on its end
local QUIET = table.freeze({ quiet = true })

local VenueStageDjs = {}

local function djAdapters(st: Stage): VenueDjs.Adapters<Look, Npc>
	local spawned = 0
	local usedHype: { [string]: boolean } = {}
	return {
		enabled = st.alive,
		spawn = function(look: Look, at: Point, yaw: number, playing: boolean): Npc
			spawned += 1
			local isHead = playing
			local index = spawned
			local npc = spawnBody(st, look, facing(world(at), yaw), true, function(body: Npc)
				if body.model.Parent ~= nil then
					st.dance.enlist(body)
					DjActs.setAct(st, body, body.actName)
					DjActs.settleDj(st, body)
				end
			end, function(body: Npc)
				body.walks, body.moves, body.acts, body.index, body.picks = 0, {}, {}, index, 0
				body.dances = {}
				body.isHead = isHead
				body.actName = DjActs.roleAct(st, body, isHead, usedHype)
			end)
			if npc == nil then
				return { model = Instance.new(N.Class.Folder), missing = true }
			end
			return npc
		end,
		remove = function(npc: Npc)
			if npc.missing ~= true then
				DjActs.stopDj(npc)
			end
			npc.model:Destroy()
		end,
		walkPath = function(npc: Npc, points: { Point }, done: () -> ())
			if npc.missing == true then
				return
			end
			npc.walks += 1
			DjActs.endWalk(npc)
			local mine = npc.walks
			local function isCurrent(): boolean
				return npc.walks == mine
			end
			task.spawn(function()
				waitIn(npc)
				if not isCurrent() then
					return
				end
				NpcBody.hold(npc, false)
				NpcBody.setAction(npc, nil)
				DjActs.markRole(npc, false)
				local last: Vector3? = nil
				for _, p in points do
					local feet = world(p)
					last = feet
					if not DjActs.standsOn(npc, feet) then
						local arrived, why = NpcWalk.walkTo(npc, feet, C.SpotReach, nil, nil, isCurrent, nil, QUIET)
						if not isCurrent() then
							return
						end
						if not arrived then
							DjActs.setOnLeg(st, npc, feet, why)
						end
					end
				end
				-- the reach says when a walk stops, not where it ends: the body ends on its last point, so a move shorter
				-- than the reach (the hold's step back) lands too
				if last ~= nil then
					NpcWalk.setOnto(npc, last, nil)
				end
				DjActs.settleDj(st, npc)
				done()
			end)
		end,
		place = function(npc: Npc, at: Point, yaw: number)
			if npc.missing ~= true then
				npc.walks += 1
				DjActs.endWalk(npc)
				npc.model:PivotTo(facing(world(at), yaw) + Vector3.new(0, NpcBody.rootHeight(npc), 0))
				if npc.entered == true then
					DjActs.settleDj(st, npc)
				end
			end
		end,
		face = function(npc: Npc, yaw: number)
			if npc.missing ~= true then
				local feet = npc.root.Position
				npc.model:PivotTo(facing(feet, yaw))
			end
		end,
		play = function(npc: Npc, moveName: string, speak: boolean)
			if npc.missing ~= true and npc.entered == true then
				local track = npc.moves[moveName]
				if track == nil then
					-- one load a move: false keeps a failed one from loading (and warning) again at each drop
					local loaded = DjActs.djMove(st, npc, moveName, Enum.AnimationPriority.Action2, false)
					track = if loaded ~= nil then loaded else false
					npc.moves[moveName] = track
				end
				if track ~= false then
					-- VenueDjs plays this on its hype DJs alone; a hold since the drop silences a line waiting for its lag
					-- at: the server time the move starts (the clients' play stamps the line with it; nil: now)
					st.dance.dropMove(npc, track, moveName, function(at: number?)
						if speak and not st.held then
							Speech.hype(st, npc, st.hypeAction, at)
						end
					end)
				end
			end
		end,
		role = function(npc: Npc, playing: boolean)
			if npc.missing == true then
				return
			end
			npc.isHead = playing
			npc.actName = DjActs.roleAct(st, npc, playing, usedHype)
			if npc.entered == true then
				DjActs.setAct(st, npc, npc.actName)
				if npc.standing == true then
					DjActs.settleDj(st, npc)
				else
					DjActs.markRole(npc, false) -- on a walk: its slot follows the role
				end
			end
		end,
		stage = function(set: number, stand: number)
			local config = st.config
			if config == nil then
				st.warn(REASON.NoStage, st.entry.Id)
				return
			end
			config:SetAttribute(Kit.ShowVenueAttr.DjStand, stand)
			config:SetAttribute(Kit.ShowVenueAttr.DjSet, set)
		end,
		trackChanged = subscribe(st.dance.onTrack),
		onDrop = subscribe(st.dance.onDrop),
		warn = function(message: string)
			st.warn(message)
		end,
	}
end

function VenueStageDjs.start(st: Stage, looks: { Look }, djs: Parts.DjsEntry)
	local entry = st.entry
	local names = djs.Cast
	if names == nil then
		st.warn(REASON.NoDjs, entry.Id)
		return
	end
	local cast, missing = VenueRun.cast(names, looks, VenueLooks.nameOf)
	for _, name in missing do
		st.warn(REASON.CastMissing, name)
	end
	if cast == nil then
		st.warn(REASON.NoDjs, entry.Id)
		return
	end
	local walk, whyWalk = VenueGeometry.walk(djs, st.geometry)
	if walk == nil then
		st.warn(REASON.NoDjs, tostring(whyWalk))
		return
	end
	local values = table.clone(djs)
	values.Lane, values.Step = walk.Lane, walk.Step
	local data, why = VenueRun.djs({
		id = entry.Id,
		djs = values,
		geometry = st.geometry,
		cast = cast,
		lists = st.venue.lists,
		rotation = Kit.ShowVenueRotation,
	})
	if data == nil then
		st.warn(REASON.NoDjs, tostring(why))
		return
	end
	local runner, reason = VenueDjs.new({
		id = data.id,
		sets = data.sets,
		centre = data.centre,
		djs = data.djs,
		lists = data.lists,
		dropMove = data.dropMove,
		track = nil,
		keyed = KeyedRandom,
		rotation = data.rotation,
		adapters = djAdapters(st),
		swap = StageSwaps.swapOf(st, cast, djs.OnStage),
	})
	if runner == nil then
		st.warn(REASON.NoDjs, tostring(reason))
		return
	end
	table.insert(st.stops, runner.stop)
	st.djs = runner
	StageMix.start(st)
end

return table.freeze(VenueStageDjs)
