--!strict
-- The group toast (phase 6b1, decisions 9 and e; brief 22 A6 and item 43; phase 6b3-B3, brief 31 C2): everyone in it
-- raises what they hold on one cue and one clink sounds at their centre: a glass, a bottle, a piece of food, or an empty
-- hand for a diner holding nothing (who joins is the caller's). General, so 6b2's champagne tower starts one the same
-- way.
--
--   Toast.start(origin, members, opts) -> handle, or nil when there is no one to toast with
--       origin   the Model (or a Vector3) the toast starts from: the centre when no member has a place
--       members  { Model }: characters, players' and NPCs'
--       opts     { anim: number? (the Toast animation id), clink: number? (the clink's asset id), lead: number?
--                (seconds to the cue), settle: number? (seconds after it a member stays in the toast), play:
--                ((Model, number) -> ())? (plays an NPC's gesture; default on its Humanoid's Animator), pause:
--                ((Model, number) -> ())? (pauses a player's IK hand until that server time: the raise keys the
--                hand-side arm, C2's ToastRaise, so Eat writes Hand.ATTR.HandPause), key: string? (the table's or
--                place's key the toast is at), kind: string? (what the group did: "Toast" by default; 6b2's tower
--                passes its own) }
--       handle   { cue (server time), centre (Vector3), members }
--     The cue is one moment `lead` ahead on the server's clock (workspace:GetServerTimeNow()), told to every client by
--     ToastCue (cueServerTime, centre, members, { anim, clink }): each player in members raises on their own Animator
--     at the cue (seated or not; FoodClient: ToastRaise for the house toast's anim, else the cue's anim as sent) and
--     every client sounds the clink at the centre. Each player
--     member's hand pauses from the start until `settle` after the cue (opts.pause). An NPC member (no Player) plays it
--     here on the server at the cue. At the cue the toast is done: ServerStorage.DalbitFood.ToastDone (BindableEvent)
--     fires (key, players {Player} in it, count of everyone in it, NPCs included, kind, meals): meals[i] is
--     players[i]'s served meal's MealComplete id (bind's mealOf), or false when they have none (the profile pays the
--     toast's MOON only during a meal).
--   Toast.gesture(model, id)           -- plays an animation once at Action: an NPC's through NpcAnimSlots' Shot slot,
--                                      -- any other model's on its Humanoid's Animator
--   Toast.busy(model)                  -> true while the model is in a toast (from its start to `settle` after its cue)
--   Toast.bind(cueRemote, defaults, doneEvent, mealOf?) -> Runner   the ToastCue RemoteEvent, the default opts, the
--                                      ToastDone BindableEvent and mealOf(player) -> the player's served meal's id or nil
--                                      (FoodMeals.mealIdOf; unset, every player's is false) (Eat.connect calls it)
--   Toast.new(world) -> Runner         -- a toast runner on a world of functions (the offline tests' stand-in)
-- Types: Opts, World, Runner, Handle.
-- ModuleScript at ServerScriptService.DalbitFood.Toast. Mirror of
-- studio/services/ServerScriptService/DalbitFood/Toast.luau in the project folder.
local Toast = {}

type Model = any -- a character Model, a player's or an NPC's (an Instance; any for the offline luau-analyze)
type Point = any -- a Vector3 (any for the offline luau-analyze, which has no Roblox types)

export type Opts = {
	anim: number?,
	clink: number?,
	lead: number?,
	settle: number?,
	play: ((Model, number) -> ())?,
	pause: ((Model, number) -> ())?,
	key: string?,
	kind: string?,
}
export type Handle = { cue: number, centre: Point, members: { Model } }
export type World = {
	now: () -> number,
	after: (seconds: number, fn: () -> ()) -> (),
	fire: (cue: number, centre: Point, members: { Model }, extra: { anim: number?, clink: number? }) -> (),
	centre: (members: { Model }, origin: any) -> Point,
	isPlayer: (model: Model) -> boolean,
	play: (model: Model, animId: number) -> (),
	done: (key: string?, members: { Model }, kind: string) -> (),
}
export type Runner = {
	defaults: Opts,
	busy: (model: Model) -> boolean,
	start: (origin: any, members: { Model }, opts: Opts?) -> Handle?,
}

local DEFAULT_KIND = "Toast" -- what a toast with no kind of its own is (opts.kind)
local ASSET = "rbxassetid://" -- an animation id's content prefix
local CLASS = table.freeze({ Humanoid = "Humanoid", Animator = "Animator" })
local VECTOR = "Vector3" -- typeof a Vector3 origin

local function merged(defaults: Opts, opts: Opts?): Opts
	local o: Opts = table.clone(defaults) :: Opts
	if opts ~= nil then
		for k, v in opts :: any do
			(o :: any)[k] = v
		end
	end
	return o
end

function Toast.new(world: World): Runner
	local busyUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
	local runner: Runner
	runner = {
		defaults = {} :: Opts,
		busy = function(model: Model): boolean
			local untilAt = busyUntil[model]
			return untilAt ~= nil and world.now() < untilAt
		end,
		start = function(origin: any, members: { Model }, opts: Opts?): Handle?
			local o = merged(runner.defaults, opts)
			if #members == 0 then
				return nil
			end
			local now = world.now()
			local lead = if o.lead ~= nil then o.lead else 0
			local settle = if o.settle ~= nil then o.settle else 0
			local cue = now + lead
			local centre = world.centre(members, origin)
			local pause = o.pause
			for _, m in members do
				busyUntil[m] = cue + settle
				if pause ~= nil and world.isPlayer(m) then
					pause(m, cue + settle)
				end
			end
			world.fire(cue, centre, members, { anim = o.anim, clink = o.clink })
			local play = if o.play ~= nil then o.play else world.play
			world.after(lead, function()
				local anim = o.anim
				if anim ~= nil then
					for _, m in members do
						if not world.isPlayer(m) then
							play(m, anim)
						end
					end
				end
				world.done(o.key, members, if o.kind ~= nil then o.kind else DEFAULT_KIND)
			end)
			return { cue = cue, centre = centre, members = members }
		end,
	}
	return runner
end

-- ---------------------------------------------------------------- the game's runner

local live: Runner? = nil

-- Toast.gesture(model, id): a gesture played once at Action. An NPC's goes through NpcAnimSlots' Shot slot; any other
-- model's plays on its Humanoid's Animator, loaded once per animator and id (an NPC's Toast here; Eat's NPC bites,
-- sips and pours)
local tracks: { [any]: { [number]: any } } = setmetatable({}, { __mode = "k" }) :: any
function Toast.gesture(model: Model, id: number)
	local ServerScriptService = game:GetService("ServerScriptService")
	local NpcAnimSlots = require(ServerScriptService.DalbitNpcs.NpcAnimSlots)
	local NpcAnimNames = require(ServerScriptService.DalbitNpcs.NpcAnimNames)
	local npc = NpcAnimSlots.forModel(model)
	if npc ~= nil then
		NpcAnimSlots.shot(npc, id, { priority = NpcAnimNames.Priority.Action })
		return
	end
	local humanoid = model:FindFirstChildOfClass(CLASS.Humanoid)
	local animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass(CLASS.Animator) else nil
	if animator == nil then
		return
	end
	local mine = tracks[animator]
	if mine == nil then
		mine = {}
		tracks[animator] = mine
	end
	local track = mine[id]
	if track == nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = ASSET .. id
		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
		if not ok then
			warn("Toast: cannot load animation " .. id .. ": " .. tostring(loaded))
			return
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
		mine[id] = track
	end
	track:Play()
end

function Toast.bind(cueRemote: any, defaults: Opts, doneEvent: any, mealOf: ((player: Player) -> string?)?): Runner
	local Players = game:GetService("Players")
	local runner = Toast.new({
		now = function(): number
			return workspace:GetServerTimeNow()
		end,
		after = function(seconds: number, fn: () -> ())
			task.delay(seconds, fn)
		end,
		fire = function(cue: number, centre: Point, members: { Model }, extra: any)
			cueRemote:FireAllClients(cue, centre, members, extra)
		end,
		centre = function(members: { Model }, origin: any): Point
			local sum, n = Vector3.zero, 0
			for _, m in members do
				if m.Parent ~= nil then
					sum += m:GetPivot().Position
					n += 1
				end
			end
			if n > 0 then
				return sum / n
			end
			return if typeof(origin) == VECTOR then origin else origin:GetPivot().Position
		end,
		isPlayer = function(model: Model): boolean
			return Players:GetPlayerFromCharacter(model) ~= nil
		end,
		play = Toast.gesture,
		done = function(key: string?, members: { Model }, kind: string)
			local players, meals, count = {}, {}, 0
			for _, m in members do
				if m.Parent ~= nil then
					count += 1
					local p = Players:GetPlayerFromCharacter(m)
					if p ~= nil then
						table.insert(players, p)
						local meal = if mealOf ~= nil then mealOf(p) else nil
						table.insert(meals, if meal ~= nil then meal else false)
					end
				end
			end
			doneEvent:Fire(key, players, count, kind, meals)
		end,
	})
	runner.defaults = defaults
	live = runner
	return runner
end

function Toast.start(origin: any, members: { Model }, opts: Opts?): Handle?
	local runner = live
	assert(runner ~= nil, "Toast: not bound (Eat.connect binds it)")
	return runner.start(origin, members, opts)
end

function Toast.busy(model: Model): boolean
	return live ~= nil and (live :: Runner).busy(model)
end

return Toast
