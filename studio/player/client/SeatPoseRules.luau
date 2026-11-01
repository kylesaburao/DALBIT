--!strict
-- The seated poses' rules (brief 34, b3-features-design section 1): when a picked pose starts, stops or is refused, when
-- a playing pose ends, and the wheel's pose page. A pose plays only while the character is seated (any seat) and holds
-- nothing; it ends when the character stands or picks something up (its held item or kind, Kit.Food.Eat's
-- HeldItemAttribute and HeldKindAttribute, becomes a non-empty string), or another pose is picked. Picking the pose
-- playing stops it, as the emote wheel's slices do.
-- Pure Luau on plain values, no Roblox API; tested offline by studio/player/tests/seat_poses.luau.
--   SeatPoseRules.holding(item, kind)              whether the held attributes' values name something held
--   SeatPoseRules.holds(state)                     whether a playing pose carries on in `state`
--   SeatPoseRules.pick(state, pose, ids, playing)  a SeatPoseNames.Decision for a picked pose
--   SeatPoseRules.ready(state, pose, ids)          whether a pose's chip is live (not dimmed)
--   SeatPoseRules.page(config, pageKey)            the wheel's pose page, its slices in config.Order, each with its
--                                                  short name where config.Short has one (a pose with no id or label
--                                                  stops it with an error)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SeatPoseRules. Mirror of studio/player/client/SeatPoseRules.luau in
-- the project folder.
local N = require("./SeatPoseNames")
local SeatPoses = require("./SeatPoses")

local D = N.Decision

local SeatPoseRules = {}

-- what the rules read of the character: seated on any seat, and holding something
export type State = { seated: boolean, holding: boolean }
-- a slice of the wheel's pose page: the pose's key, its label, its short name on the chip (nil: the label) and its id
export type Slice = { pose: string, name: string, short: string?, id: number }
export type Page = { group: { key: string, name: string }, slices: { Slice } }

local function named(value: unknown): boolean
	return type(value) == "string" and value ~= ""
end

function SeatPoseRules.holding(item: unknown, kind: unknown): boolean
	return named(item) or named(kind)
end

function SeatPoseRules.holds(state: State): boolean
	return state.seated and not state.holding
end

function SeatPoseRules.pick(state: State, pose: string, ids: { [string]: number }, playing: string?): string
	local id = ids[pose]
	if id == nil then
		return D.Unknown
	end
	if playing == pose then
		return D.Stop
	end
	if id <= 0 then
		return D.Unready
	end
	if not state.seated then
		return D.NotSeated
	end
	if state.holding then
		return D.Holding
	end
	return D.Play
end

function SeatPoseRules.ready(state: State, pose: string, ids: { [string]: number }): boolean
	local decision = SeatPoseRules.pick(state, pose, ids, nil)
	return decision == D.Play
end

function SeatPoseRules.page(config: SeatPoses.Config, pageKey: string): Page
	local slices: { Slice } = {}
	for _, pose in config.Order do
		local id, label = config.Ids[pose], config.Labels[pose]
		assert(id ~= nil and label ~= nil, "SeatPoseRules: SeatPoses names no id or label for pose " .. pose)
		table.insert(slices, { pose = pose, name = label, short = config.Short[pose], id = id })
	end
	return { group = { key = pageKey, name = config.PageLabel }, slices = slices }
end

return table.freeze(SeatPoseRules)
