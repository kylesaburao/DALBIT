--!strict
-- JobPress: a clocked-in player's presses on the station prompts and the PASS card, each checked here: the offer is
-- current, the root is within StationReach + ReachSlack of its point, the step is the next. The player is the taker key on
-- FoodBus.kitchen.q (6b's one Service queue): a press takes, steps, finishes and releases there, and Kitchen.update (Life's)
-- moves a ticket on after a finish as after any taker's, so a player's job needs no Life code. ModuleScript at
-- ServerScriptService.DalbitWork.JobPress.
--
--   JobPress.request(env, player, verb, a, b) -> boolean   a press of WorkNames.Request's Do, Hold, Match, Call, Mix or Close;
--                          true when the view may have changed
--
-- The tools (brief 61 item 88; mech-design.md section 2): a press on an offer with a target (JobRules.offers) needs a work
-- Tool out (ctx.heldTool, WorkGear.held: the server reads it, never the client's word), and the offer's tool when it names
-- one (WorkGearRules.toolOk); a Hold is checked as its Step. A held step's closing Do (holdAt set, on the cook's current
-- step) is graded with any tool or none, since its hold began with the step's tool: switching or stowing the tool
-- mid-hold is its release (brief 61 item 150); refused out of reach, it still ends the hold, ungraded. MATCH needs the CLOTH. A refusal takes, loses and locks
-- nothing (the client plays its own soft tick). An offer with no target (the bars, tableside, the front roles) is pressed
-- with any tool or none.
-- The presses (offer verbs): Cook (COOK at the ticket rail: the oldest Cook job in the entry's zones, its method by
-- JobRules.cookMethod), Step (a cook step at its station; the last finishes the Cook), Run in two presses (TRAY on a
-- matched tray at the pass: that ticket's Lift job taken and its boards held, StaffBus.carry; then TRAY on the service
-- car's rack at the lift on 151, Plan.SVC_LIFT, StaffBus.liftLoad's point: the Lift job finished with Kit.Npc.Anim's
-- LiftLoad, and the set goes back for the rack's load by TrayCarry's rule; an offer with no ticket takes and finishes at
-- once), Carry (TAKE TRAY at the entry's pickup: the oldest ready Carry in its zones whose table has a place,
-- of the offer's target's kind (JobRules.carryFrom; an offer with no target takes only a bar lane's), a lower tray
-- taken off the car by StaffBus.unload; then
-- StaffBus.carry holds the set, a lower tray's once it is off the rack), Deliver (at the ticket's table: the Carry
-- finished once StaffBus.setDown has laid the set with Kit.Npc.Anim's TraySetDown; Food lays the tray), Mix (at the bar's counter: the lane's Plate job taken and the mixer opened with its drink, or
-- the mixer opened for free mixing with none), Greet (at the host desk: StaffBus.greet; with an arrival the player bows,
-- the line goes up over their head as the house's host). The PASS card (decision 9): Match takes and finishes a Ready
-- ticket's Plate job when the plate is its own (a wrong one takes nothing); Call, from any worker with any work tool out
-- in reach of the ticket rail, rings the bell at any time (brief 61 item 150.2) and marks a tray called for CallGlow
-- seconds only when it is the player's own last MATCH still on the pass (Plating or Plated in the kitchen's lane;
-- JOB-R1-6): any other ticket id, or none, is a ring and nothing more. Mix (the mixer's SHAKE, STIR or POUR): with a lane's job, JobRules.mix's look is
-- kept on the ticket's payload under Bar.LookKey and the Plate finished; without one, free mixing names the recipe
-- (JobRules.named) and finishes nothing. Every finish of a ticket's job tells the TEAM bonus (ctx.team.hand) whose hand it
-- was. THE LINE's LineHooks hear a Cook job taken with a method (began, its dish the basket item the method was chosen for), each Step press of the current step before it advances (step:
-- false keeps the step; a press of any other step is not asked), the last step's finish (finished: the mark kept on the ticket's payload under LineRules.payloadKey(), a payload made for an NPC party's ticket) and every
-- exit of the held Cook job (stopped: JobPress.drop). The player's record keeps stepAt (the server time the current step
-- began) and holdAt (its hold's begin, cleared by the step's Do) for the props; Hold (the hold-begin of the current Step offer, checked as a Do press,
-- advancing nothing) tells holdBegan. Every hold the server ends tells LineHooks: graded, through step (the closing Do in
-- reach), or ungraded, through holdEnded (the closing Do out of reach, or the job dropped with a hold on). A GRILL FOR GUESTS visit (TablesidePress: Grill, Take and GrillDone offers) is held in
-- the player's record; its exits all pass JobPress.drop, which tells TablesideHooks.stopped, and a paid finish counts as the
-- Grill verb's job. No press can block, move or touch another player.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LineRules = require(ReplicatedStorage.DalbitLine.LineRules)
local JobRules = require(ReplicatedStorage.DalbitWork.JobRules)
local WorkGearNames = require(ReplicatedStorage.DalbitWork.WorkGearNames)
local WorkGearRules = require(ReplicatedStorage.DalbitWork.WorkGearRules)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local JobOffers = require("./JobOffers")
local JobTypes = require("./JobTypes")
local LineHooks = require("./LineHooks")
local LinePress = require("./LinePress")
local PlayerBody = require("./PlayerBody")
local TablesideHooks = require("./TablesideHooks")
local TablesidePress = require("./TablesidePress")
local WorkPaths = require("./WorkPaths")

local Kind, Verb, Offer, Request = WorkNames.Kind, WorkNames.Verb, WorkNames.Offer, WorkNames.Request
local Target = WorkGearNames.Target
local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
-- ctx.say's reasons (each said once)
local SAY = table.freeze({
	NoHeldTool = "noHeldTool",
	NoCarry = "noCarry",
	NoSetDown = "noSetDown",
	SetDown = "setDown",
})

local JobPress = {}

local function inReach(env: JobTypes.Env, player: Player, at: Vector3?): boolean
	local root = PlayerBody.rootOf(player)
	local W = env.ctx.W
	return at ~= nil and root ~= nil and (root.Position - at).Magnitude <= W.StationReach + W.ReachSlack
end

local function setLine(p: JobTypes.PlayerJob, line: string)
	p.line, p.lineAt = line, os.clock()
end

function JobPress.canTake(p: JobTypes.PlayerJob): boolean
	return p.job == nil and p.mix == nil
end

local function take(
	env: JobTypes.Env,
	p: JobTypes.PlayerJob,
	q: { jobs: { JobTypes.Job } },
	kind: string,
	opts: { ticket: number?, can: ((JobTypes.Job) -> boolean)? }?
): JobTypes.Job?
	if not JobPress.canTake(p) then
		return nil
	end
	local ctx = env.ctx
	local zones = p.zones or {}
	local job = ctx.Service.takeAs(q, p.player, p.role, zones, os.clock(), ctx.Kit.Npc, JobRules.skip(kind, opts))
	if job ~= nil then
		p.job, p.ticket, p.steppedAt, p.result = job, job.ticket, os.clock(), nil
	end
	return job
end

-- the player's hold ended with no grade: holdAt cleared and LineHooks told (a graded end is LineHooks.step's)
local function endHold(p: JobTypes.PlayerJob)
	if p.holdAt ~= nil then
		p.holdAt = nil
		LineHooks.holdEnded(p.player, workspace:GetServerTimeNow())
	end
end

local function drop(p: JobTypes.PlayerJob, line: string?)
	endHold(p)
	if p.cook ~= nil then
		LineHooks.stopped(p.player) -- a held Cook job leaves the hand by this path (finish, stale, gone, dropped)
	end
	if p.grill ~= nil then
		TablesideHooks.stopped(p.player, p.grill.key) -- a held visit leaves the hand by this path too
	end
	p.job, p.ticket, p.cook, p.mix, p.grill = nil, nil, nil, nil, nil
	p.stepAt = nil
	if line ~= nil then
		setLine(p, line)
	end
end

local function finish(env: JobTypes.Env, p: JobTypes.PlayerJob, q: { jobs: { JobTypes.Job } }, verb: string)
	-- the player's hand on the order's ticket, for the TEAM bonus (before the job leaves their hand)
	local k, ticket = env.ctx.kitchen(), p.ticket
	if k ~= nil and ticket ~= nil then
		env.ctx.team.hand(p.player, env.ctx.KitchenModule.get(k, ticket), verb)
	end
	if p.job ~= nil and table.find(q.jobs, p.job) ~= nil then
		env.ctx.Service.finish(q, p.job)
	end
	drop(p)
	env.ctx.done(p.player, verb)
end

-- the bow on the player's own body (the house's line over their head is StaffBus.greet's)
local function bow(env: JobTypes.Env, player: Player)
	PlayerBody.bow(player, env.ctx.Kit.Npc.Anim.Bow, env.ctx.say)
end

local function bell(env: JobTypes.Env)
	local rail = env.stations.station(WorkPaths.Station.Rail)
	local name = env.ctx.W.Pass.Bell
	local asset = env.ctx.Kit.Sound.Assets[name]
	if rail == nil or asset == nil then
		env.ctx.say("bell", "DalbitWork.JobPress: no rail or no bell sound, so CALL rings nothing")
		return
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = ASSET_URI .. asset.id
	s.Volume = asset.volume or 1
	s.Parent = rail
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
end

local function carryCan(env: JobTypes.Env, k: JobTypes.Kitchen): (JobTypes.Job) -> boolean
	return function(job)
		local t = if job.ticket ~= nil then env.ctx.KitchenModule.get(k, job.ticket) else nil
		return t ~= nil and env.stations.tableAt(t) ~= nil
	end
end

-- StaffBus.carry for the ticket the player now holds: the set in hand (false while a lower tray is still on the rack:
-- the next Life step takes it)
local function carryTray(env: JobTypes.Env, p: JobTypes.PlayerJob, ticket: number)
	local carry = env.ctx.StaffBus.carry
	if carry == nil then
		env.ctx.say(SAY.NoCarry, "DalbitWork.JobPress: no StaffBus.carry, so the tray is not in the player's hand")
		return
	end
	local ok, err = pcall(carry, p.player, ticket)
	if not ok then
		env.ctx.say(SAY.NoCarry, "DalbitWork.JobPress: StaffBus.carry failed: " .. tostring(err))
	end
end

-- RUN: the first press takes the offer's ticket's Lift job and holds its boards; the second, holding it, loads the car
local function pressRun(env: JobTypes.Env, p: JobTypes.PlayerJob, q: { jobs: { JobTypes.Job } }, offer: JobRules.Offer)
	if p.job ~= nil and p.job.kind == Kind.Lift then
		finish(env, p, q, Verb.Run)
		PlayerBody.bow(p.player, env.ctx.Kit.Npc.Anim.LiftLoad, env.ctx.say)
		return
	end
	if offer.ticket == nil then
		if take(env, p, q, Kind.Lift) ~= nil then
			finish(env, p, q, Verb.Run) -- an offer with no ticket: taken and loaded in one press
		end
		return
	end
	if take(env, p, q, Kind.Lift, { ticket = offer.ticket }) ~= nil then
		carryTray(env, p, offer.ticket)
	end
end

-- TAKE TRAY: the oldest ready Carry of the offer's kind (the pass's, the rack's; a bar lane's for an offer with no target)
local function pressCarry(
	env: JobTypes.Env,
	p: JobTypes.PlayerJob,
	q: { jobs: { JobTypes.Job } },
	k: JobTypes.Kitchen,
	offer: JobRules.Offer
)
	local ctx = env.ctx
	local placed = carryCan(env, k)
	local from = if offer.target ~= nil then WorkGearRules.parseTarget(offer.target) else nil
	local zone = ctx.Kit.Food.Kitchen.Zone
	local job = take(env, p, q, Kind.Carry, {
		can = function(j: JobTypes.Job): boolean
			if not placed(j) then
				return false
			end
			local t = if j.ticket ~= nil then ctx.KitchenModule.get(k, j.ticket) else nil
			-- the untargeted prompt (from nil) takes only a Carry with no carryFrom: a bar lane's, never a kitchen tray
			return t ~= nil and JobRules.carryFrom(t, zone) == from
		end,
	})
	local t = if job ~= nil and job.ticket ~= nil then ctx.KitchenModule.get(k, job.ticket) else nil
	if t == nil then
		return
	end
	local unload = ctx.StaffBus.unload
	if t.lift == true and unload ~= nil then
		pcall(unload, t.id)
	end
	if JobRules.carryFrom(t, zone) ~= nil then
		carryTray(env, p, t.id) -- a kitchen tray; a bar lane's drink stays on its own path
	end
end

-- DELIVER: the set laid at the table while the Carry is still the player's (StaffBus.setDown must run before the ticket
-- leaves the tickets getter, or Life lets the set go as given back), then the Carry finished
local function pressDeliver(
	env: JobTypes.Env,
	p: JobTypes.PlayerJob,
	q: { jobs: { JobTypes.Job } },
	k: JobTypes.Kitchen,
	offered: number?
)
	local ctx = env.ctx
	local job, id = p.job, p.ticket
	if job == nil or id == nil or offered ~= id or job.kind ~= Kind.Carry or job.ticket ~= id then
		return
	end
	local t = ctx.KitchenModule.get(k, id)
	local function current(): boolean
		return t ~= nil
			and t.job == job
			and job.staff == p.player
			and not job.done
			and env.players[p.player] == p
			and p.job == job
			and p.ticket == id
			and ctx.kitchen() == k
			and k.q == q
			and table.find(q.jobs, job) ~= nil
			and ctx.KitchenModule.get(k, id) == t
	end
	if not current() then
		return
	end
	local diner: Player? = nil
	-- only a kitchen tray is the player's set; a bar lane's drink is laid by Food as it always is
	local ticket = if t ~= nil and JobRules.carryFrom(t, ctx.Kit.Food.Kitchen.Zone) ~= nil then p.ticket else nil
	local setDown = ctx.StaffBus.setDown
	if ticket ~= nil and setDown == nil then
		env.ctx.say(SAY.NoSetDown, "DalbitWork.JobPress: no StaffBus.setDown, so the tray is not laid by the player")
	elseif ticket ~= nil and setDown ~= nil then
		local ok, laid, receipt = pcall(setDown, p.player, ticket)
		if not ok or laid == nil then
			env.ctx.say(SAY.SetDown, "DalbitWork.JobPress: StaffBus.setDown laid no set: " .. tostring(laid))
		elseif laid and receipt and receipt.ticket == t and receipt.diner == t.owner and t.owner ~= p.player then
			diner = receipt.diner
		end
		if not current() then
			return
		end
	end
	finish(env, p, q, Verb.Carry)
	if diner and job.done and env.players[p.player] == p then
		ctx.fed(p.player, diner, id)
	end
	if ticket ~= nil and setDown ~= nil then
		PlayerBody.bow(p.player, env.ctx.Kit.Npc.Anim.TraySetDown, env.ctx.say)
	end
end

-- the tool check: an offer with a target needs a work tool out, and its own tool when it names one
local function toolPasses(env: JobTypes.Env, player: Player, target: string?, tool: string?): boolean
	if target == nil then
		return true
	end
	local heldTool = env.ctx.heldTool
	if heldTool == nil then
		env.ctx.say(SAY.NoHeldTool, "DalbitWork.JobPress: no heldTool, so every press on a world target is refused")
		return false
	end
	local held = heldTool(player)
	return held ~= nil and WorkGearRules.toolOk(tool, held)
end

-- a press on an offer that is current and in reach
local function press(
	env: JobTypes.Env,
	p: JobTypes.PlayerJob,
	q: { jobs: { JobTypes.Job } },
	k: JobTypes.Kitchen,
	offer: JobRules.Offer
)
	local ctx = env.ctx
	local W, F = ctx.W, ctx.Kit.Food
	local verb = offer.verb
	if TablesidePress.is(verb) then
		TablesidePress.press(env, p, q, offer, JobPress)
	elseif verb == Offer.Cook then
		local job = take(env, p, q, Kind.Cook)
		local t = if job ~= nil and job.ticket ~= nil then ctx.KitchenModule.get(k, job.ticket) else nil
		local method, item = nil, nil
		if t ~= nil then
			method, item = JobRules.cookMethod(t, ctx.menu, W, F)
		end
		if job ~= nil and method ~= nil then
			p.cook = JobRules.newCook(method)
			p.stepAt, p.holdAt = workspace:GetServerTimeNow(), nil
			local dish = if item ~= nil then item else JobRules.dish(t, ctx.menu)
			LineHooks.began(
				p.player,
				{ ticket = job.ticket :: number, method = method, dish = dish },
				workspace:GetServerTimeNow()
			)
		elseif job ~= nil then
			finish(env, p, q, Verb.Cook) -- nothing on it is cooked: done at the rail
		end
	elseif verb == Offer.Step then
		if p.cook ~= nil and offer.step ~= nil then
			if not JobRules.isNext(p.cook, offer.step, W) then
				return -- not the current step: the hooks are not asked and nothing advances
			end
			p.holdAt = nil -- the current step's Do ends any hold, kept or refused
			if not LineHooks.step(p.player, offer.step, workspace:GetServerTimeNow()) then
				return -- a handler refused the step: it stays current
			end
			local ok, done = JobRules.step(p.cook, offer.step, W)
			if ok then
				p.steppedAt = os.clock()
				p.stepAt, p.holdAt = workspace:GetServerTimeNow(), nil
				if done then
					local ticket = if p.ticket ~= nil then ctx.KitchenModule.get(k, p.ticket) else nil
					if ticket ~= nil then
						LinePress.stamp(p.player, ticket, LineRules.payloadKey())
					end
					finish(env, p, q, Verb.Cook)
				end
			end
		end
	elseif verb == Offer.Run then
		pressRun(env, p, q, offer)
	elseif verb == Offer.Carry then
		pressCarry(env, p, q, k, offer)
	elseif verb == Offer.Deliver then
		pressDeliver(env, p, q, k, offer.ticket)
	elseif verb == Offer.Mix then
		if p.mix ~= nil then
			return
		end
		-- an NPC guest waiting at ECLIPSE's bar is served before the kitchen's lane (FrontJobs)
		local order = if p.job == nil then ctx.front.claimOrder(p.player) else nil
		if order ~= nil then
			p.mix = { drink = order, order = true }
			return
		end
		if p.job == nil then
			take(env, p, q, Kind.Plate)
		end
		local t = if p.job ~= nil and p.ticket ~= nil then ctx.KitchenModule.get(k, p.ticket) else nil
		p.mix = { drink = if t ~= nil then (JobRules.drinkOf(t, W) or JobRules.dish(t, ctx.menu)) else nil }
	elseif verb == Offer.Greet then
		local greet = ctx.StaffBus.greet
		local size = if greet ~= nil then greet(p.player) else nil
		if size ~= nil then
			bow(env, p.player)
			ctx.done(p.player, Verb.Greet)
		else
			setLine(p, W.Client.NoGuest :: string)
		end
	end
end

local function validTaps(env: JobTypes.Env, taps: unknown): boolean
	local Bar = env.ctx.W.Bar
	if type(taps) ~= "table" then
		return false
	end
	local list = taps :: { unknown }
	if #list > Bar.MaxTaps then
		return false
	end
	for i, tap in list do
		if type(i) ~= "number" or type(tap) ~= "string" or table.find(Bar.BackBar, tap) == nil then
			return false
		end
	end
	return true
end

-- whether a Do on offer closes the player's hold: a hold is on (holdAt) and the offer is the cook's current step
local function closesHold(env: JobTypes.Env, p: JobTypes.PlayerJob, offer: JobRules.Offer): boolean
	local cook, step = p.cook, offer.step
	return p.holdAt ~= nil
		and offer.verb == Offer.Step
		and cook ~= nil
		and step ~= nil
		and JobRules.isNext(cook, step, env.ctx.W)
end

local function doPress(env: JobTypes.Env, p: JobTypes.PlayerJob, offerVerb: unknown, offerId: unknown): boolean
	local front = env.ctx.front.press(p, offerId, offerVerb, function(at: Vector3): boolean
		return inReach(env, p.player, at)
	end)
	if front ~= nil then
		return front
	end
	local k, q = JobOffers.queueOf(env)
	if k == nil or q == nil then
		return false
	end
	for _, o in JobOffers.offers(env, p) do
		if o.id == offerId and o.verb == offerVerb then
			-- a held step's closing Do: its hold began with the step's tool (doHold), so it is graded wherever the tool is
			local closing = closesHold(env, p, o)
			if
				not inReach(env, p.player, o.at) or (not closing and not toolPasses(env, p.player, o.target, o.tool))
			then
				if closing then
					endHold(p) -- out of reach: the hold still ends, ungraded
				end
				return closing -- out of reach, or the wrong tool out: nothing taken
			end
			press(env, p, q, k, o)
			return true
		end
	end
	return false
end

-- the hold-begin press of a held step: validated as a Do press of the current Step offer; advances nothing
local function doHold(env: JobTypes.Env, p: JobTypes.PlayerJob, offerVerb: unknown, offerId: unknown): boolean
	if p.cook == nil then
		return false
	end
	local offers = JobOffers.offers(env, p)
	for _, o in offers do
		if o.id == offerId and o.verb == offerVerb and not toolPasses(env, p.player, o.target, o.tool) then
			return false -- the wrong tool out: the hold does not begin
		end
	end
	local step = LinePress.holdStep(offers, offerVerb, offerId, Offer.Step, function(at: Vector3?)
		return inReach(env, p.player, at)
	end)
	if step == nil then
		return false
	end
	local now = workspace:GetServerTimeNow()
	LineHooks.holdBegan(p.player, step, now)
	p.holdAt = now
	return true
end

local function doMatch(env: JobTypes.Env, p: JobTypes.PlayerJob, plateId: unknown, ticketId: unknown): boolean
	local k, q = JobOffers.queueOf(env)
	local rail = env.stations.station(WorkPaths.Station.Rail)
	if
		k == nil
		or q == nil
		or p.verbs[Verb.Plate] ~= true
		or type(plateId) ~= "number"
		or type(ticketId) ~= "number"
	then
		return false
	end
	-- MATCH is the CLOTH's (its target is the pass's plate and ticket)
	local cloth = WorkGearRules.toolFor(Request.Match)
	if not toolPasses(env, p.player, WorkGearRules.targetKey(Target.Ticket, tostring(ticketId)), cloth) then
		return false
	end
	if rail == nil or not inReach(env, p.player, rail.Position) or not JobRules.match(plateId, ticketId) then
		return false -- a wrong match takes nothing (the card flashes on the client)
	end
	local t = env.ctx.KitchenModule.get(k, ticketId)
	if t == nil or t.state ~= env.ctx.KitchenModule.STATE.Ready or t.lane ~= env.ctx.Kit.Food.Kitchen.Zone then
		return false
	end
	if take(env, p, q, Kind.Plate, { ticket = ticketId }) == nil then
		return false
	end
	p.picked = ticketId
	finish(env, p, q, Verb.Plate)
	return true
end

-- the ticket CALL marks: ticketId when it is the player's own last MATCH and its tray is still on the pass, matched
-- (Plating until the kitchen moves it on) or under the lamps (Plated), in the kitchen's lane; else nil
local function ownTrayOnPass(env: JobTypes.Env, p: JobTypes.PlayerJob, ticketId: unknown): number?
	local k, picked = env.ctx.kitchen(), p.picked
	if picked == nil or ticketId ~= picked or k == nil then
		return nil
	end
	local t = env.ctx.KitchenModule.get(k, picked)
	local states = env.ctx.KitchenModule.STATE
	local onPass = t ~= nil
		and t.lane == env.ctx.Kit.Food.Kitchen.Zone
		and (t.state == states.Plating or t.state == states.Plated)
	return if onPass then picked else nil
end

-- the bell: any worker with a work tool out (any tool: WorkGearRules.toolFor(Call)) in reach rings it at any time; the
-- player's own matched tray on the pass is called too
local function doCall(env: JobTypes.Env, p: JobTypes.PlayerJob, ticketId: unknown): boolean
	local rail = env.stations.station(WorkPaths.Station.Rail)
	local bellKey = WorkGearRules.targetKey(Target.Bell)
	if
		rail == nil
		or not inReach(env, p.player, rail.Position)
		or not toolPasses(env, p.player, bellKey, WorkGearRules.toolFor(Request.Call))
	then
		return false
	end
	local called = ownTrayOnPass(env, p, ticketId)
	if called ~= nil then
		env.called[called] = os.clock() + env.ctx.W.Pass.CallGlow
	end
	bell(env)
	return true
end

local function doMix(env: JobTypes.Env, p: JobTypes.PlayerJob, taps: unknown, method: unknown): boolean
	local W = env.ctx.W
	if
		p.mix == nil
		or not validTaps(env, taps)
		or type(method) ~= "string"
		or table.find(W.Bar.Methods, method) == nil
	then
		return false
	end
	local list = taps :: { string }
	local k, q = JobOffers.queueOf(env)
	local untilAt = os.clock() + (W.Client.LineSeconds :: number)
	local t = if q ~= nil
			and k ~= nil
			and p.job ~= nil
			and p.job.kind == Kind.Plate
			and p.ticket ~= nil
		then env.ctx.KitchenModule.get(k, p.ticket)
		else nil
	if t ~= nil and q ~= nil and p.mix.drink ~= nil then
		local drink = p.mix.drink
		local look = JobRules.mix(drink, list, method, W)
		if type(t.payload) == "table" then
			t.payload[W.Bar.LookKey] = look
		end
		local number = env.stations.numberOf(t.key)
		finish(env, p, q, Verb.Mix)
		p.result = { dish = drink, look = look, table = number, untilAt = untilAt }
	elseif p.mix.order == true and p.mix.drink ~= nil then
		-- a guest at the bar's drink: made as the kitchen's, served, and the job paid as a MIX
		local drink = p.mix.drink
		local look = JobRules.mix(drink, list, method, W)
		p.mix = nil
		if not env.ctx.front.served(p.player, drink) then
			setLine(p, W.Client.NoGuest :: string)
			return true
		end
		env.ctx.done(p.player, Verb.Mix)
		p.result = { dish = drink, look = look, untilAt = untilAt }
	else
		local dish, look = JobRules.named(list, method, W)
		p.mix = nil
		p.result = { dish = dish, look = look, untilAt = untilAt }
	end
	return true
end

function JobPress.request(env: JobTypes.Env, player: Player, verb: string, a: unknown, b: unknown): boolean
	local p = env.players[player]
	if p == nil then
		return false
	end
	if verb == Request.Do then
		return doPress(env, p, a, b)
	elseif verb == Request.Hold then
		return doHold(env, p, a, b)
	elseif verb == Request.Match then
		return doMatch(env, p, a, b)
	elseif verb == Request.Call then
		return doCall(env, p, a)
	elseif verb == Request.Mix then
		return doMix(env, p, a, b)
	elseif verb == Request.Close then
		if p.mix ~= nil and p.mix.order == true then
			env.ctx.front.release(p.player)
		end
		p.mix = nil
		return true
	end
	return false
end

JobPress.take = take
JobPress.drop = drop
JobPress.finish = finish

return JobPress
