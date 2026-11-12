--!strict
-- FrontJobs: the front roles' jobs on a clocked-in player's prompts (brief 61 item 44; 6c-design.md decision 15): COAT CHECK's TAKE
-- COAT and RETURN COAT, SECURITY's WAVE IN, the VIP HOST's WELCOME, the ECLIPSE bar's NPC orders (the MIX the bartender's player
-- takes) and the DJ's DROP. The rules are ReplicatedStorage.DalbitWork's FrontRules and JobRules, the values FrontConfig's (WorkConfig.Front),
-- the rail FrontCoats'. ModuleScript at ServerScriptService.DalbitWork.FrontJobs.
--
-- A worked post that sees no guest for FrontConfig.GuestFloorSeconds gets one from ClubFront.visit (the guest floor, FrontRules.floor*).
-- With the coat rail full, the coat post's floor guest instead collects the oldest NPC-owned coat (FrontRules.oldestCoat, rekey):
-- it waits at the counter, leaving, for RETURN COAT; with no NPC coat hanging there is no guest.
-- Guests come to the roles through ClubFront's slots (the club's, found by a nil-safe watch): ClubFront.arrive gives an
-- arriving club guest the stops it makes, ClubFront.leaving tells it is on its way out. Every stop is asked only while a player
-- works the chip it serves, one in CoatOneIn (the coat counter) or BarOneIn (the bar) of the arrivals, at most one per Gap
-- seconds per player on the chip, and it ends by itself after AutoSeconds, so with no player on a chip, nothing changes and
-- nothing ever stalls. No front job holds, blocks, ejects or touches a player.
--
--   FrontJobs.new(ctx) -> FrontJobs   ctx: Ctx below
--   front.start(worker)               a player works a chip: its gates open, a colleague's welcome line if one works beside
--   front.stop(worker's player)       the player's claims given up; a counter with no attendant left lets its guests walk on
--   front.step(now)                   every WorkConfig.Tick with os.clock(): the ledge's newcomers, expired waits, the rail's
--                                     coats whose owner is gone
--   front.offers(worker) -> { Offer } the front prompts of the worker's chip now (FrontRules.offers)
--   front.press(worker, id, verb, reach) -> boolean?  a press on a front prompt: nil when it is none, else whether it was
--                                     made (reach(at) says the player is near enough)
--   front.claimOrder(player) -> string?  the bartender's MIX takes the oldest waiting order: its drink (a menu key)
--   front.served(player)              that order is out: the guest walks on
--   front.release(player)             the mixer closed: the order waits again
--   front.hooks                       the staff speech's and the NPC body's modules, filled by Work's watches
--   front.attach(club)                the club's ClubFront found: its arrive and leaving slots filled, beatOf read for DROP
--   front.bindSync(sync)              the music's SoundSync found: each deck zone's RISER pad watched for a DROP; the line
--                                     chip's (the hall's) is no DROP while ctx.handed says the DJ line holds it
--   front.destroy()                   the club's slots emptied again
-- Types: FrontJobs, Worker, Ctx, Hooks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local DeckRules = require(ReplicatedStorage.DalbitWork.DeckRules)
local FrontConfig = require(ReplicatedStorage.DalbitWork.FrontConfig)
local FrontRules = require(ReplicatedStorage.DalbitWork.FrontRules)
local JobRules = require(ReplicatedStorage.DalbitWork.JobRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local FrontCoats = require("./FrontCoats")
local FrontSeams = require("./FrontSeams")
local PlayerBody = require("./PlayerBody")
local WorkPaths = require("./WorkPaths")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))

local Gate, Offer, Verb = FrontConfig.Gate, WorkNames.Offer, WorkNames.Verb

export type Worker = {
	player: Player,
	chip: WorkConfig.Chip,
	verbs: { [string]: boolean },
	entry: { name: string, role: string, runner: boolean?, zones: { string }? }?,
	counter: Vector3?,
	line: string?,
	lineAt: number,
}
export type ClubFront = {
	arrive: ((npc: any) -> { any })?,
	leaving: ((npc: any) -> ())?,
	visit: ((make: (npc: any) -> { any }) -> boolean)?,
	beatOf: ((key: string) -> { phrases: { number }, bpm: number }?)?,
}
export type Hooks = {
	celeb: FrontSeams.CelebHook?,
	desk: FrontSeams.DeskHook?,
	tower: FrontSeams.TowerHook?,
	claims: FrontSeams.ClaimsHook?,
	club: ClubFront?,
	speech: { say: (model: Model, action: string?, text: string?) -> boolean }?,
	body: {
		loadTrack: (
			animator: Animator,
			id: number,
			priority: Enum.AnimationPriority,
			looped: boolean
		) -> AnimationTrack?,
	}?,
}
export type Ctx = {
	Kit: KitT,
	Plan: PlanT,
	W: WorkConfig.Config,
	say: (reason: string, message: string) -> (),
	scope: Scope.Scope,
	roster: { { name: string, role: string } },
	items: { FrontRules.Item },
	held: () -> { [string]: boolean },
	done: (player: Player, verb: string) -> (),
	music: (zone: string) -> (string?, number?),
	handed: (() -> boolean)?, -- the DJ line holds the line chip's deck (DeckHooks.hallClaimed): its DROP is off
}
export type FrontJobs = {
	hooks: Hooks,
	start: (worker: Worker) -> (),
	stop: (player: Player) -> (),
	step: (now: number) -> (),
	offers: (worker: Worker) -> { FrontRules.Offer },
	press: (worker: Worker, id: unknown, verb: unknown, reach: (at: Vector3) -> boolean) -> boolean?,
	attach: (club: ClubFront) -> (),
	bindSync: (sync: Instance) -> (),
	destroy: () -> (),
	claimOrder: (player: Player) -> string?,
	served: (player: Player) -> (),
	release: (player: Player) -> (),
}

type Npc = any
local FrontJobs = {}

local SECONDS_PER_MINUTE = 60
local TWO = 2

function FrontJobs.new(ctx: Ctx): FrontJobs
	local W, Kit = ctx.W, ctx.Kit
	local F = W.Front
	local hooks: Hooks = { celeb = nil, desk = nil, tower = nil, claims = nil, club = nil, speech = nil, body = nil }
	local workers: { [Player]: Worker } = {}
	local gates: { [Player]: { [string]: number } } = {}
	local rail = FrontRules.newRail(F.Rail.Slots)
	local floor = FrontRules.newFloor()
	local coatQ, waveQ, welcomeQ, orderQ, collectQ =
		FrontRules.newQueue(),
		FrontRules.newQueue(),
		FrontRules.newQueue(),
		FrontRules.newQueue(),
		FrontRules.newQueue()
	-- by the club's NPC records: each entry is cleared when its stop finishes or its coat is lifted
	local drinkOf: { [Npc]: string } = {}
	local claimed: { [Npc]: Player } = {}
	local claimedAt: { [Npc]: number } = {}
	local leaving: { [Npc]: boolean } = {}
	local goneAt: { [any]: number } = {}
	local ledge = { known = {} :: { [any]: boolean }, welcomed = {} :: { [any]: boolean }, seeded = false }
	local lastDrop: { [Player]: number } = {}
	local counts = { coat = 0, bar = 0, orders = 0 }
	local drinks = FrontRules.drinks(ctx.items, F.BarPlace, F.BarClass, F.BarSkip)
	local plan = (ctx.Plan :: unknown) :: { [string]: unknown }
	local floorZ = plan.Z_LOWER

	local rack: { coats: FrontCoats.Coats? } = { coats = nil }
	rack.coats = FrontCoats.new({
		W = W,
		Kit = Kit,
		Plan = ctx.Plan,
		scope = ctx.scope,
		say = ctx.say,
		onGive = function(player: Player)
			local coat = FrontRules.hang(rail, player, F.Rail.TicketWrap)
			local shown = rack.coats
			if coat ~= nil and shown ~= nil then
				shown.show(coat)
			elseif coat == nil then
				ctx.say(
					"givecoat",
					"DalbitWork.FrontJobs: the rail is full or holds "
						.. player.Name
						.. "'s coat, so GIVE COAT hangs none"
				)
			end
		end,
		onReturn = function(player: Player)
			local coat = FrontRules.coatOf(rail, player)
			local shown = rack.coats
			if coat ~= nil and shown ~= nil then
				FrontRules.lift(rail, coat.ticket)
				shown.hide(coat.ticket)
			end
		end,
	})
	local coats = rack.coats :: FrontCoats.Coats

	-- where a guest waits at each place, from the Plan's rects; a place the Plan lacks is said and its stop is never made
	local function placeRect(name: string): { number }?
		local r = FrontRules.rectOf(plan, name)
		if r == nil then
			ctx.say("rect:" .. name, "DalbitWork.FrontJobs: the Plan has no " .. name .. ", so its role has no place")
		end
		return r
	end
	local stands: { [string]: Vector3 } = {}
	for _, name in { F.Places.Podium, F.Places.Coat } do
		local r = placeRect(name)
		if r ~= nil then
			stands[name] = Kit.world((r[1] + r[3]) / TWO, r[2] - F.StandOff, floorZ)
		end
	end
	local barRect, barFront = placeRect(F.Places.Bar), FrontRules.numberOf(plan, F.Places.BarFront)
	if barRect ~= nil and barFront ~= nil then
		stands[F.Places.Bar] = Kit.world(barFront + F.StandOff, (barRect[2] + barRect[4]) / TWO, floorZ)
	end
	local ledgeRect = placeRect(F.Places.Ledge)

	local function workerWith(verb: string): Worker?
		for _, w in workers do
			if w.verbs[verb] == true then
				return w
			end
		end
		return nil
	end

	local function barWorker(): Worker?
		for _, w in workers do
			if w.chip.id == F.BarChip then
				return w
			end
		end
		return nil
	end

	-- the first worker of verb whose gate for kind is open at now; its gate is spent
	local function spend(verb: string, kind: string, now: number): boolean
		for player, w in workers do
			local last = if gates[player] ~= nil then gates[player][kind] else nil
			if w.verbs[verb] == true and FrontRules.allow(last, now, F.Gap[kind]) then
				gates[player][kind] = now
				return true
			end
		end
		return false
	end

	local function openCounter()
		coats.setOpen(workerWith(Offer.TakeCoat) ~= nil)
	end

	-- a stop's wait: the guest joins the queue when it first asks (it has reached the stop) and only while the role is
	-- worked; it holds while it is in the queue (and, for an order, until it is out) and ends by itself
	local function waits(queue: FrontRules.Queue, npc: Npc, worked: () -> boolean): () -> boolean
		local joined = false
		return function(): boolean
			if not joined then
				joined = true
				if not worked() then
					return false
				end
				FrontRules.join(queue, npc, os.clock())
			end
			local since = queue.since[npc]
			if since == nil then
				return false
			end
			-- a claimed order has the bartender's hold, as a held job; else the guest's wait is AutoSeconds
			local holder: Player? = claimed[npc]
			local limit = if holder ~= nil then claimedAt[npc] + W.HoldSeconds else since + F.AutoSeconds
			if os.clock() >= limit then
				FrontRules.leave(queue, npc)
				return false
			end
			return true
		end
	end

	local function stopOf(at: Vector3, queue: FrontRules.Queue, npc: Npc, worked: () -> boolean): any
		return {
			at = at,
			wait = waits(queue, npc, worked),
			finish = function()
				FrontRules.leave(queue, npc)
				drinkOf[npc], claimed[npc], claimedAt[npc] = nil, nil, nil
			end,
		}
	end

	local function hasWave(): boolean
		return workerWith(Offer.WaveIn) ~= nil
	end
	local function hasCoat(): boolean
		return workerWith(Offer.TakeCoat) ~= nil
	end
	local function hasBar(): boolean
		return barWorker() ~= nil
	end

	-- the stop of each post for npc, nil when the post has none now; each counts as a natural guest for the floor
	local function waveStop(npc: Npc, now: number): any
		local podium: Vector3? = stands[F.Places.Podium]
		if podium == nil or workerWith(Offer.WaveIn) == nil then
			return nil
		end
		FrontRules.floorJob(floor, F.Posts.Wave, now)
		return stopOf(podium, waveQ, npc, hasWave)
	end
	local function coatStop(npc: Npc, now: number): any
		local counter: Vector3? = stands[F.Places.Coat]
		if counter == nil or workerWith(Offer.TakeCoat) == nil or FrontRules.full(rail) then
			return nil
		end
		FrontRules.floorJob(floor, F.Posts.Coat, now)
		return stopOf(counter, coatQ, npc, hasCoat)
	end
	local function orderStop(npc: Npc, now: number): any
		local bar: Vector3? = stands[F.Places.Bar]
		if bar == nil or barWorker() == nil or #drinks == 0 then
			return nil
		end
		counts.orders += 1
		local drink = FrontRules.pick(drinks, counts.orders)
		if drink == nil then
			return nil
		end
		FrontRules.floorJob(floor, F.Posts.Bar, now)
		drinkOf[npc] = drink
		return stopOf(bar, orderQ, npc, hasBar)
	end

	local function arrive(npc: Npc): { any }
		local now = os.clock()
		local out: { any } = {}
		if workerWith(Offer.WaveIn) ~= nil and spend(Offer.WaveIn, Gate.Wave, now) then
			local stop = waveStop(npc, now)
			if stop ~= nil then
				table.insert(out, stop)
			end
		end
		if workerWith(Offer.TakeCoat) ~= nil and not FrontRules.full(rail) then
			counts.coat += 1
			if
				FrontRules.oneIn(FrontRules.unit(counts.coat), F.CoatOneIn) and spend(Offer.TakeCoat, Gate.Coat, now)
			then
				local stop = coatStop(npc, now)
				if stop ~= nil then
					table.insert(out, stop)
				end
			end
		end
		if barWorker() ~= nil then
			counts.bar += 1
			if FrontRules.oneIn(FrontRules.unit(counts.bar), F.BarOneIn) then
				local stop = orderStop(npc, now)
				if stop ~= nil then
					table.insert(out, stop)
				end
			end
		end
		return out
	end

	local function modelOf(npc: Npc): Model?
		local m = if type(npc) == "table" then npc.model else nil
		return if typeof(m) == "Instance" and m:IsA("Model") then m else nil
	end

	local function gone(owner: any): boolean
		if typeof(owner) == "Instance" then
			return owner.Parent == nil
		end
		local m = modelOf(owner)
		return leaving[owner] == true or m == nil or m.Parent == nil
	end

	-- the floor guest of a full rail comes to collect the oldest NPC coat still hanging: the coat is re-keyed to the guest (its
	-- ticket and hook stay), who is leaving, so RETURN COAT opens; it waits at the counter until the coat is returned, the
	-- attendant leaves or AutoSeconds pass (collectQ times the wait, apart from coatQ so TAKE COAT never sees it)
	local function oldestToCollect(): FrontRules.Coat?
		return FrontRules.oldestCoat(rail, function(owner: any): boolean
			return typeof(owner) ~= "Instance" and not gone(owner)
		end)
	end
	local function collectStop(npc: Npc, now: number): any
		local counter: Vector3? = stands[F.Places.Coat]
		local coat = oldestToCollect()
		if counter == nil or coat == nil or FrontRules.rekey(rail, coat.ticket, npc) == nil then
			return nil
		end
		leaving[npc] = true
		FrontRules.floorJob(floor, F.Posts.Coat, now)
		local inner = waits(collectQ, npc, function(): boolean
			return workerWith(Offer.ReturnCoat) ~= nil
		end)
		return {
			at = counter,
			wait = function(): boolean
				return FrontRules.coatOf(rail, npc) ~= nil and inner()
			end,
			finish = function()
				FrontRules.leave(collectQ, npc)
			end,
		}
	end

	-- the guest floor: the posts with a player on them now
	local function workedPosts(): { [string]: boolean }
		return {
			[F.Posts.Wave] = workerWith(Offer.WaveIn) ~= nil,
			[F.Posts.Coat] = workerWith(Offer.TakeCoat) ~= nil,
			[F.Posts.Bar] = barWorker() ~= nil,
		}
	end

	-- the guest floor's own stop for a post
	local stopFor: { [string]: (npc: Npc, now: number) -> any } = {
		[F.Posts.Wave] = waveStop,
		[F.Posts.Coat] = coatStop,
		[F.Posts.Bar] = orderStop,
	}

	-- a post with no natural guest for GuestFloorSeconds gets one guest from the club, who makes only that post's stop; its
	-- window starts again whether or not the club could send one, so a refusal is said once, not every tick
	local function stepFloor(now: number)
		FrontRules.floorSync(floor, workedPosts(), now)
		for _, post in FrontRules.floorDue(floor, now, F.GuestFloorSeconds) do
			FrontRules.floorJob(floor, post, now)
			local club = hooks.club
			local visit = if club ~= nil then club.visit else nil
			local collect = post == F.Posts.Coat and FrontRules.full(rail)
			if collect and oldestToCollect() == nil then
				ctx.say(
					"floor-coats:" .. post,
					"DalbitWork.FrontJobs: the rail is full and holds no NPC coat, so the coat post gets no floor guest"
				)
			elseif visit == nil then
				ctx.say(
					"floor:" .. post,
					"DalbitWork.FrontJobs: the club sends no visitor, so the " .. post .. " post gets no floor guest"
				)
			else
				local make: (npc: Npc, now: number) -> any = if collect then collectStop else stopFor[post]
				local sent = visit(function(npc: Npc): { any }
					local stop = make(npc, os.clock())
					return if stop ~= nil then { stop } else {}
				end)
				if not sent then
					ctx.say(
						"floor-body:" .. post,
						"DalbitWork.FrontJobs: the club could not bring a guest to the " .. post .. " post"
					)
				end
			end
		end
	end

	local function nod(npc: Npc)
		local body, m = hooks.body, modelOf(npc)
		local found = if m ~= nil then m:FindFirstChildWhichIsA(WorkPaths.Class.Animator, true) else nil
		local animator = if found ~= nil and found:IsA("Animator") then found else nil
		if body ~= nil and animator ~= nil then
			local track = body.loadTrack(animator, Kit.Npc.Anim.Bow, Enum.AnimationPriority.Action, false)
			if track ~= nil then
				track:Play()
			end
		end
	end

	local function takeCoat(w: Worker)
		local npc = FrontRules.first(coatQ)
		if npc == nil then
			return
		end
		FrontRules.leave(coatQ, npc)
		local coat = FrontRules.hang(rail, npc, F.Rail.TicketWrap)
		if coat ~= nil then
			coats.show(coat)
		end
		ctx.done(w.player, Verb.TakeCoat)
	end

	local function returnCoat(w: Worker)
		for _, coat in FrontRules.hung(rail) do
			if gone(coat.owner) then
				FrontRules.lift(rail, coat.ticket)
				coats.hide(coat.ticket)
				goneAt[coat.owner], leaving[coat.owner] = nil, nil
				ctx.done(w.player, Verb.ReturnCoat)
				return
			end
		end
	end

	local function waveIn(w: Worker)
		local npc = FrontRules.first(waveQ)
		if npc == nil then
			return
		end
		FrontRules.leave(waveQ, npc)
		nod(npc)
		ctx.done(w.player, Verb.WaveIn)
	end

	local function welcome(w: Worker)
		if FrontRules.first(welcomeQ) == nil then
			return
		end
		FrontRules.leave(welcomeQ, FrontRules.first(welcomeQ))
		PlayerBody.bow(w.player, Kit.Npc.Anim.Bow, ctx.say)
		local speech = hooks.speech
		if speech ~= nil and w.player.Character ~= nil then
			speech.say(w.player.Character, nil, F.Lines.Welcome)
		end
		ctx.done(w.player, Verb.Welcome)
	end

	-- the jobs that reach another owner's module (HOLD BACK, SEAT VIP, POUR TOWER) are FrontSeams'
	local seams = FrontSeams.new({ Kit = Kit, W = W, say = ctx.say, hooks = hooks, done = ctx.done })
	local function seamed(offer: string): (Worker) -> ()
		return function(w: Worker)
			seams.press(w.player, offer)
		end
	end

	local handlers: { [string]: (Worker) -> () } = {
		[Offer.TakeCoat] = takeCoat,
		[Offer.ReturnCoat] = returnCoat,
		[Offer.WaveIn] = waveIn,
		[Offer.Welcome] = welcome,
		[Offer.HoldBack] = seamed(Offer.HoldBack),
		[Offer.SeatVip] = seamed(Offer.SeatVip),
		[Offer.PourTower] = seamed(Offer.PourTower),
	}

	local function ready(): { [string]: boolean }
		local out: { [string]: boolean } = {}
		out[Offer.TakeCoat] = FrontRules.first(coatQ) ~= nil
		out[Offer.WaveIn] = FrontRules.first(waveQ) ~= nil
		out[Offer.Welcome] = FrontRules.first(welcomeQ) ~= nil
		for _, coat in FrontRules.hung(rail) do
			if gone(coat.owner) then
				out[Offer.ReturnCoat] = true
			end
		end
		return out
	end

	local function offers(w: Worker): { FrontRules.Offer }
		local at: { [string]: any } = {}
		if w.counter == nil and FrontRules.fronts(w.verbs) then
			ctx.say(
				"counter:" .. w.chip.id,
				"DalbitWork.FrontJobs: " .. w.chip.id .. " has no post stand, so it is offered no prompt"
			)
		end
		for offer in handlers do
			at[offer] = w.counter
		end
		local waiting = ready()
		local extra = seams.view(w.player, w.counter)
		for offer, isReady in extra.ready do
			waiting[offer], at[offer] = isReady, extra.at[offer]
		end
		return FrontRules.offers({ verbs = w.verbs, ready = waiting, at = at })
	end

	local function press(w: Worker, id: unknown, verb: unknown, reach: (at: Vector3) -> boolean): boolean?
		for _, o in offers(w) do
			if o.id == id and o.verb == verb then
				if not reach(o.at :: Vector3) then
					return false
				end
				handlers[o.verb](w)
				return true
			end
		end
		return if handlers[verb :: string] ~= nil then false else nil
	end

	-- a colleague of the same role, working, welcomes the new one with a line over its head
	local function colleague(w: Worker)
		local speech = hooks.speech
		if speech == nil or w.entry == nil then
			return
		end
		local held = ctx.held()
		for _, e in ctx.roster do
			if e.role == w.entry.role and e.name ~= w.entry.name and held[e.name] ~= true then
				local m = workspace:FindFirstChild(e.name, true)
				if m ~= nil and m:IsA("Model") then
					speech.say(m, nil, F.Lines.Colleague)
					return
				end
			end
		end
	end

	local function start(w: Worker)
		workers[w.player] = w
		gates[w.player] = {}
		seams.start(w.player, w.verbs)
		openCounter()
		task.spawn(colleague, w)
	end

	local function stop(player: Player)
		workers[player], gates[player] = nil, nil
		seams.stop(player)
		for npc, p in claimed do
			if p == player then
				claimed[npc] = nil
			end
		end
		openCounter()
		if workerWith(Offer.WaveIn) == nil then
			table.clear(waveQ.ids)
			table.clear(waveQ.since)
		end
		if workerWith(Offer.TakeCoat) == nil then
			table.clear(coatQ.ids)
			table.clear(coatQ.since)
		end
		if barWorker() == nil then
			table.clear(orderQ.ids)
			table.clear(orderQ.since)
		end
	end

	-- guests on the ledge now: players and the club's bodies (Kit.Npc.CrowdFolder), but the VIP hosts themselves
	local function onLedge(): { any }
		local out: { any } = {}
		if ledgeRect == nil then
			return out
		end
		local rect = ledgeRect
		local function consider(id: any, root: BasePart?)
			if root ~= nil and FrontRules.inRect(rect, root.Position.X, -root.Position.Z) then
				table.insert(out, id)
			end
		end
		for _, player in Players:GetPlayers() do
			local w = workers[player]
			if w == nil or w.verbs[Offer.Welcome] ~= true then
				consider(player, PlayerBody.rootOf(player))
			end
		end
		local crowd = workspace:FindFirstChild(Kit.Npc.CrowdFolder)
		if crowd ~= nil then
			for _, m in crowd:GetChildren() do
				consider(m, if m:IsA("Model") then m.PrimaryPart else nil)
			end
		end
		return out
	end

	local function stepLedge(now: number)
		if workerWith(Offer.Welcome) == nil then
			ledge.known, ledge.welcomed, ledge.seeded = {}, {}, false
			return
		end
		-- the first look only seeds: those already on the ledge are not newcomers
		for id in ledge.welcomed do
			if gone(id) then
				ledge.welcomed[id] = nil
			end
		end
		for _, id in FrontRules.newcomers(ledge.known, onLedge()) do
			-- the first time only: a guest stepping off and back is not welcomed again
			if ledge.seeded and ledge.welcomed[id] ~= true and spend(Offer.Welcome, Gate.Welcome, now) then
				ledge.welcomed[id] = true
				FrontRules.join(welcomeQ, id, now)
			end
		end
		ledge.seeded = true
		for _, id in FrontRules.expired(welcomeQ, now, F.AutoSeconds) do
			FrontRules.leave(welcomeQ, id)
		end
	end

	-- a coat whose owner has gone: a player's at once, an NPC's the attendant's to return, else the house's
	local function stepRail(now: number)
		local attended = workerWith(Offer.ReturnCoat) ~= nil
		for _, coat in FrontRules.hung(rail) do
			if gone(coat.owner) then
				goneAt[coat.owner] = goneAt[coat.owner] or now
				local byHouse = not attended or now - goneAt[coat.owner] >= W.CoverSeconds
				if typeof(coat.owner) == "Instance" or byHouse then
					FrontRules.lift(rail, coat.ticket)
					coats.hide(coat.ticket)
					goneAt[coat.owner], leaving[coat.owner] = nil, nil
				end
			end
		end
	end

	local function step(now: number)
		stepLedge(now)
		stepRail(now)
		stepFloor(now)
	end

	-- a RISER pressed on a deck zone: a DROP job for its DJ when it lands on a phrase start of the zone's track
	local function onPad(zone: string, pressAt: unknown)
		local club = hooks.club
		local trackKey, trackStart = ctx.music(zone)
		if type(pressAt) ~= "number" or trackKey == nil or trackStart == nil or club == nil or club.beatOf == nil then
			return
		end
		local beat = club.beatOf(trackKey)
		if beat == nil then
			return
		end
		local tolerance = F.DropBeats * SECONDS_PER_MINUTE / beat.bpm
		if not JobRules.dropLanded(beat.phrases, pressAt - trackStart, W.Decks.PadSeconds, tolerance) then
			return
		end
		for player, w in workers do
			if
				w.chip.deck == zone
				and w.verbs[Verb.Decks] == true
				and FrontRules.allow(lastDrop[player], pressAt, F.Gap[Gate.Drop])
			then
				lastDrop[player] = pressAt
				ctx.done(player, Verb.Drop)
			end
		end
	end

	local function bindSync(sync: Instance)
		for _, chip in W.Chips do
			local zone = chip.deck
			if zone ~= nil then
				local name = W.Decks.PadAttribute .. zone .. F.PadSeparator .. F.DropPad
				ctx.scope:add(sync:GetAttributeChangedSignal(name):Connect(function()
					if DeckRules.handed(chip.line == true, ctx.handed ~= nil and ctx.handed()) then
						return -- the DJ line's mixer pays its own JOBs: the hall's DROP is off
					end
					onPad(zone, sync:GetAttribute(name))
				end))
			end
		end
	end

	local function attach(club: ClubFront)
		hooks.club = club
		club.arrive = arrive
		club.leaving = function(npc: any)
			if FrontRules.coatOf(rail, npc) ~= nil then
				leaving[npc] = true
			end
		end
	end

	local function destroy()
		local club = hooks.club
		if club ~= nil then
			club.arrive, club.leaving = nil, nil
		end
	end

	return {
		hooks = hooks,
		attach = attach,
		bindSync = bindSync,
		destroy = destroy,
		start = start,
		stop = stop,
		step = step,
		offers = offers,
		press = press,
		claimOrder = function(player: Player): string?
			local w = workers[player]
			if w == nil or w.chip.id ~= F.BarChip then
				return nil
			end
			for _, p in claimed do
				if p == player then
					return nil
				end
			end
			for _, npc in orderQ.ids do
				local holder: Player? = claimed[npc]
				if holder == nil then
					claimed[npc], claimedAt[npc] = player, os.clock()
					return drinkOf[npc]
				end
			end
			return nil
		end,
		served = function(player: Player)
			for npc, p in claimed do
				if p == player then
					FrontRules.leave(orderQ, npc)
				end
			end
		end,
		release = function(player: Player)
			for npc, p in claimed do
				if p == player then
					claimed[npc] = nil
				end
			end
		end,
	}
end

return FrontJobs
