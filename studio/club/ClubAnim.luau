--!strict
-- The club's and the stadium's side of the client-played NPC animation (brief 61 item 242): the one place the venues'
-- server code reaches the server's slot model (ServerScriptService.DalbitNpcs.NpcAnimSlots) and its names. With the
-- switch off (NpcAnimSwitch, Kit.Npc.ClientAnim) the callers run the server-played path; on, they publish through here.
--   ClubAnim.on() -> boolean           -- the switch (NpcAnimSlots.enabled)
--   ClubAnim.anim(C) -> DanceCrowd.Anim -- a dancing controller's hooks (DanceCrowd's env.anim): the switch, the clock
--                                      -- names, the Action priority (Action2 a drop move's), the server's clock and a
--                                      -- move's id (C.Anim's,
--                                      -- Kit.ClubLife's; nil for none or 0)
--   ClubAnim.mark(npc, venue)          -- a body's venue (NpcAnimNames.Attr.Venue on its model: the VenueNames id whose
--                                      -- song its Music records are on) and its lag seed (the Seed slot: npc.name), set
--                                      -- again only when the venue or the name has changed
--   ClubAnim.play(npc, venue, slot, rec) -- mark, then the slot plays rec (NpcAnimSlots.play)
--   ClubAnim.shot(npc, id, opts?)      -- a one-shot now on the Server clock (NpcAnimSlots.shot)
--   ClubAnim.stop(npc, slot, fade?)    -- NpcAnimSlots.stop
--   ClubAnim.walk(npc, id, rate)       -- the Walk slot loops id from now at rate on the Server clock (an anchored body's
--                                      -- stride, which the client can't read from its velocity)
--   ClubAnim.walkLeg(npc, from, to, look, duration) -- an anchored body's leg from feet from to feet to, facing look
--                                      -- (horizontal), over duration seconds from now: the body is set on its start pose
--                                      -- and the Path slot published (NpcAnimSlots.path); the caller waits duration and
--                                      -- calls land. Each client moves the body between them
--   ClubAnim.land(npc, feet, look)     -- the leg's one end write: the body set on feet facing look, its path cleared
--   ClubAnim.halt(npc)                 -- a leg cut short: the body set where its path has it now, the path cleared
--   ClubAnim.pose(npc, feet, look)     -- the pose write the client's runner makes too: the model pivoted to
--                                      -- CFrame.new(feet + (0, rootHeight, 0)) * CFrame.fromEulerAnglesYXZ(0, yaw, 0),
--                                      -- rootHeight HipHeight plus half the root's height (NpcBody.rootHeight's rule),
--                                      -- yaw = atan2(-look.X, -look.Z), so the yaw's look is look
--   ClubAnim.names() -> NpcAnimNames  -- the slot, clock and priority names
-- State: each body's last published path and mark, weakly keyed by its record. The DalbitNpcs modules are required on
-- first use, so the offline tests load the modules that require this one.
-- ModuleScript at ServerScriptService.DalbitClub.ClubAnim.
local DanceCrowd = require("./DanceCrowd")

-- the slot model and the names (types only here, required on first use)
type Slots = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimSlots))
type Names = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimNames))
type Place = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimPlace))
type Record = DanceCrowd.Record
type PathRecord = typeof(assert(
	require(game:GetService("ServerScriptService").DalbitNpcs.NpcAnimRecord).decodePath(nil :: never),
	"a path"
))
type ShotOpts = { priority: string?, fade: number?, rate: number?, weight: number?, name: string? }

-- NpcBody's record, as this module reads it
export type Npc = { [string]: any }

local ClubAnim = {}

local NAMES =
	table.freeze({ DalbitNpcs = "DalbitNpcs", Slots = "NpcAnimSlots", Names = "NpcAnimNames", Place = "NpcAnimPlace" })

local modules: { slots: Slots, names: Names, place: Place }? = nil
local paths: { [Npc]: PathRecord } = setmetatable({}, { __mode = "k" }) :: any
local marks: { [Npc]: { venue: string, name: string } } = setmetatable({}, { __mode = "k" }) :: any

local function get(): { slots: Slots, names: Names, place: Place }
	local m = modules
	if m == nil then
		local folder = game:GetService("ServerScriptService"):WaitForChild(NAMES.DalbitNpcs)
		local made = {
			slots = require(folder:WaitForChild(NAMES.Slots)) :: Slots,
			names = require(folder:WaitForChild(NAMES.Names)) :: Names,
			place = require(folder:WaitForChild(NAMES.Place)) :: Place,
		}
		modules = made
		return made
	end
	return m :: { slots: Slots, names: Names, place: Place }
end

function ClubAnim.on(): boolean
	return get().slots.enabled()
end

function ClubAnim.anim(C: { Anim: { [string]: number } }): DanceCrowd.Anim
	local names = get().names
	return {
		on = ClubAnim.on,
		clock = names.Clock,
		priority = names.Priority.Action,
		shotPriority = names.Priority.Action2,
		serverNow = function(): number
			return workspace:GetServerTimeNow()
		end,
		id = function(name: string): number?
			local id = C.Anim[name]
			return if id ~= nil and id ~= 0 then id else nil
		end,
	}
end

function ClubAnim.mark(npc: Npc, venue: string)
	local name: string = npc.name
	local last = marks[npc]
	if last ~= nil and last.venue == venue and last.name == name then
		return
	end
	marks[npc] = { venue = venue, name = name }
	local m = get()
	npc.model:SetAttribute(m.names.Attr.Venue, venue)
	m.slots.seed(npc :: any, name)
end

function ClubAnim.play(npc: Npc, venue: string, slot: string, rec: Record)
	ClubAnim.mark(npc, venue)
	get().slots.play(npc :: any, slot, rec)
end

function ClubAnim.shot(npc: Npc, id: number, opts: ShotOpts?)
	get().slots.shot(npc :: any, id, opts)
end

function ClubAnim.stop(npc: Npc, slot: string, fade: number?)
	get().slots.stop(npc :: any, slot, fade)
end

function ClubAnim.walk(npc: Npc, id: number, rate: number)
	local m = get()
	m.slots.play(npc :: any, m.names.Slot.Walk, {
		id = id,
		clock = m.names.Clock.Server,
		start = workspace:GetServerTimeNow(),
		rate = rate,
		looped = true,
	})
end

local function yawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

local function rootHeight(npc: Npc): number
	return npc.humanoid.HipHeight + npc.root.Size.Y / 2
end

local function pivot(npc: Npc, x: number, y: number, z: number, yaw: number)
	local model: Model = npc.model
	model:PivotTo(CFrame.new(x, y + rootHeight(npc), z) * CFrame.fromEulerAnglesYXZ(0, yaw, 0))
end

function ClubAnim.pose(npc: Npc, feet: Vector3, look: Vector3)
	pivot(npc, feet.X, feet.Y, feet.Z, yawOf(look))
end

function ClubAnim.walkLeg(npc: Npc, from: Vector3, to: Vector3, look: Vector3, duration: number)
	local m = get()
	local yaw = yawOf(look)
	local path: PathRecord = {
		clock = m.names.Clock.Server,
		start = workspace:GetServerTimeNow(),
		duration = duration,
		from = { x = from.X, y = from.Y, z = from.Z, yaw = yaw },
		to = { x = to.X, y = to.Y, z = to.Z, yaw = yaw },
	}
	pivot(npc, from.X, from.Y, from.Z, yaw)
	paths[npc] = path
	m.slots.path(npc :: any, path)
end

function ClubAnim.land(npc: Npc, feet: Vector3, look: Vector3)
	ClubAnim.pose(npc, feet, look)
	paths[npc] = nil
	get().slots.clearPath(npc :: any)
end

function ClubAnim.halt(npc: Npc)
	local path = paths[npc]
	if path == nil then
		return
	end
	paths[npc] = nil
	local m = get()
	local at = m.place.pathAt(path, workspace:GetServerTimeNow())
	pivot(npc, at.x, at.y, at.z, at.yaw)
	m.slots.clearPath(npc :: any)
end

function ClubAnim.names(): Names
	return get().names
end

return table.freeze(ClubAnim)
