-- The group toast (phase 6b1, decisions 9 and e; brief 22 A6): everyone in it raises a glass on one cue and one clink
-- sounds at their centre. General, so 6b2's champagne tower starts one the same way.
--
--   Toast.start(origin, members, opts) -> handle, or nil when there is no one to toast with
--       origin   the Model (or a Vector3) the toast starts from: the centre when no member has a place
--       members  { Model }: characters, players' and NPCs'; who joins is the caller's (Eat picks everyone seated at
--                the table holding a glass, NPC diners picking theirs up)
--       opts     { anim: number? (the Toast animation id), clink: number? (the clink's asset id), lead: number?
--                (seconds to the cue), settle: number? (seconds after it a member stays in the toast), play:
--                ((Model, number) -> ())? (plays an NPC's gesture; default on its Humanoid's Animator), key: string?
--                (the table's or place's key the toast is at), kind: string? (what the group did: "Toast" by
--                default; 6b2's tower passes its own) }
--       handle   { cue (server time), centre (Vector3), members }
--     The cue is one moment `lead` ahead on the server's clock (workspace:GetServerTimeNow()), told to every client by
--     ToastCue (cueServerTime, centre, members, { anim, clink }): each player in members plays the Toast on their own
--     Animator at the cue (seated or not) and every client sounds the clink at the centre (FoodClient). An NPC member
--     (no Player) plays it here on the server at the cue. At the cue the toast is done: ServerStorage.DalbitFood.
--     ToastDone (BindableEvent) fires (key, players {Player} in it, count of everyone in it, NPCs included, kind).
--   Toast.gesture(model, id)           -- plays an animation once at Action on the model's Humanoid's Animator
--   Toast.busy(model)                  -> true while the model is in a toast (from its start to `settle` after its cue)
--   Toast.bind(cueRemote, defaults, doneEvent) -- the ToastCue RemoteEvent, the default opts and the ToastDone
--                                      BindableEvent (Eat.connect calls it)
--   Toast.new(world)                   -- a toast runner on a world of functions (the offline tests' stand-in):
--       world { now() -> number, after(seconds, fn), fire(cue, centre, members, extra), centre(members, origin) ->
--               Vector3, isPlayer(model) -> boolean, play(model, animId), done(key, members, kind) }
-- ModuleScript at ServerScriptService.DalbitFood.Toast. Mirror of
-- studio/services/ServerScriptService/DalbitFood/Toast.luau in the project folder.
local Toast = {}

type Opts = { anim: number?, clink: number?, lead: number?, settle: number?, play: ((any, number) -> ())?, key: string?,
	kind: string? }

local DEFAULT_KIND = "Toast" -- what a toast with no kind of its own is (opts.kind)

function Toast.new(world)
	local runner = {}
	local busyUntil: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
	runner.defaults = {} :: Opts

	function runner.busy(model): boolean
		local untilAt = busyUntil[model]
		return untilAt ~= nil and world.now() < untilAt
	end

	function runner.start(origin, members: { any }, opts: Opts?)
		local o: Opts = {}
		for k, v in runner.defaults do
			(o :: any)[k] = v
		end
		for k, v in opts or {} do
			(o :: any)[k] = v
		end
		if #members == 0 then
			return nil
		end
		local now = world.now()
		local lead, settle = o.lead or 0, o.settle or 0
		local cue = now + lead
		local centre = world.centre(members, origin)
		for _, m in members do
			busyUntil[m] = cue + settle
		end
		world.fire(cue, centre, members, { anim = o.anim, clink = o.clink })
		local play = o.play or world.play
		world.after(lead, function()
			if o.anim then
				for _, m in members do
					if not world.isPlayer(m) then
						play(m, o.anim :: number)
					end
				end
			end
			world.done(o.key, members, o.kind or DEFAULT_KIND)
		end)
		return { cue = cue, centre = centre, members = members }
	end

	return runner
end

-- ---------------------------------------------------------------- the game's runner

local live = nil

-- Toast.gesture(model, id): a gesture played once at Action on the model's Humanoid's Animator, loaded once per
-- animator and id (an NPC's Toast here; Eat's NPC bites, sips and pours)
local tracks: { [any]: { [number]: any } } = setmetatable({}, { __mode = "k" }) :: any
function Toast.gesture(model, id: number)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local mine = tracks[animator]
	if not mine then
		mine = {}
		tracks[animator] = mine
	end
	local track = mine[id]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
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

function Toast.bind(cueRemote: RemoteEvent, defaults: Opts, doneEvent: BindableEvent)
	local Players = game:GetService("Players")
	live = Toast.new({
		now = function()
			return workspace:GetServerTimeNow()
		end,
		after = function(seconds, fn)
			task.delay(seconds, fn)
		end,
		fire = function(cue, centre, members, extra)
			cueRemote:FireAllClients(cue, centre, members, extra)
		end,
		centre = function(members, origin)
			local sum, n = Vector3.zero, 0
			for _, m in members do
				if m.Parent then
					sum += m:GetPivot().Position
					n += 1
				end
			end
			if n > 0 then
				return sum / n
			end
			return if typeof(origin) == "Vector3" then origin else origin:GetPivot().Position
		end,
		isPlayer = function(model)
			return Players:GetPlayerFromCharacter(model) ~= nil
		end,
		play = Toast.gesture,
		done = function(key, members, kind)
			local players, count = {}, 0
			for _, m in members do
				if m.Parent then
					count += 1
					local p = Players:GetPlayerFromCharacter(m)
					if p then
						table.insert(players, p)
					end
				end
			end
			doneEvent:Fire(key, players, count, kind)
		end,
	})
	live.defaults = defaults
	return live
end

function Toast.start(origin, members: { any }, opts: Opts?)
	assert(live, "Toast: not bound (Eat.connect binds it)")
	return live.start(origin, members, opts)
end

function Toast.busy(model): boolean
	return live ~= nil and live.busy(model)
end

return Toast
