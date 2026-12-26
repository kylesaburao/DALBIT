-- The celebrity visits' runtime (phase 6b2, docs/detail-notes/6b-design.md decisions 48-53, 57, 69-72; 6b2
-- interfaces 5, 6, 8-11): the visits in the house and waiting to come in, the night's quiet visits, the STAFF VISIT
-- row's start and send-home, the photocards a player holds this session, and the meetings' toasts. It touches no
-- Roblox service itself: Celeb (the ModuleScript the place requires) builds one with the real events and adapters,
-- and the offline tests build one with stubs. The house (ServerScriptService.DalbitNpcs.Life) brings a waiting visit
-- in as a party, hands back a handle on it (entered) and says when it is gone; this runtime keeps the celebrity rules.
--
--   CelebRuntime.new(deps)        -- a runtime. deps: cfg (Kit.Celeb), rules (CelebRules), looks (CelebLookData),
--                                 -- partyMax (Kit.Npc.PartyMax), rng (Random's NextNumber and NextInteger), seed (the
--                                 -- night draw's), events { CardGranted, ToastedWith } (each with Fire), toast
--                                 -- (origin, members, opts) -> handle or nil (builder2's Toast.start, nil where it is
--                                 -- absent), held { put(character, item, kind), clear(character, kind) } (builder2's
--                                 -- held item; put builds the card in the hand), and optionally prompts
--                                 -- { offer(model, starId, opts) } (the star prompts' maker: opts { seated, open },
--                                 -- open false takes them off), kitchen { claim(key, taker, now) -> claim or nil }
--                                 -- (builder2's Kitchen.claimPlate, 6b2 interfaces 13: a claim { seconds (the
--                                 -- ticket's plate seconds), finish() (Service.finish), unclaim() }; without it no
--                                 -- star goes into the kitchen), now() (seconds, the kitchen's clock too; os.clock
--                                 -- where absent), warn(message) and guestSet { start(body, star, opts), stop(star, loan), showing(star, loan), revoke(loan) }
--                                 -- (the club's GuestSet, 56 and 72, 6b2 interfaces 15: the set star's own body lent
--                                 -- to the club at its hand-over point; showing nil where there is no club)
-- A runtime R:
--   R.visit(key)                  -- the STAFF row (70): key a star's id, a group's key or cfg.Random. Returns (ok,
--                                 -- reason), reason a CelebRules.REASON: Started (a visit waits to come in) or
--                                 -- SentHome (it was in or waiting), ok true; Full (Overlap parties in already, not
--                                 -- counting those sent home or leaving) or Unknown (no chip has that key), ok false
--   R.sendHome(key)               -- every visit of that act (or with that star) goes home: true when one did
--   R.grant(player, starId, opts) -- the session's card: player attribute cfg.CardPrefix .. starId set, CardGranted
--                                 -- fired with (player, starId) the first time, never with opts.restore (interfaces 9)
--   R.hold(player, starId)        -- that star's card in the character's hand (HeldItem the id, HeldKind cfg.Held.card);
--                                 -- nil puts a held card away (interfaces 10); true when done. Fires nothing
--   R.forget(player)               -- release a departing player's prompt cooldowns
--   R.interact(player, starId, action) -- a player's prompt on a star in the house (52): "Wave" (it waves back),
--                                 -- "Photo" (it holds PhotoPose cfg.PhotoHold seconds), "Autograph" (it signs: the
--                                 -- player's card granted, then held) or "Toast" (only a player its party's
--                                 -- playersNear names: builder2's toast at its tableKey with the star and the player,
--                                 -- ToastedWith per star id). Returns the action, or "Soon" (the same player and star
--                                 -- within cfg.Prompts.Gap), "Refused" (a toast from elsewhere) or "Gone"
--   R.visiting()                  -- the STAFF chips' keys of the named acts in or waiting, not sent home, in order
--   R.waitingKeys()               -- the STAFF chips' keys of the visits not yet brought in and not sent home (waiting
--                                 -- for a table): a star's act, cfg.Random for a VIP, each once, in order
--   R.leftLift(visit, now)        -- the house: the visit's party is out of its lift (the fans' delay starts)
--   R.fansDue(visit, now)         -- whether its fans come up now: lobbyDelay since it left the lift
--   R.active()                    -- the visits in the house or waiting, in order
--   R.waiting()                   -- those waiting to come in: each { act, stars, size, seated, itinerary, zones,
--                                 -- members, lobby, lobbyDelay, home }
--   R.entered(visit, handle)      -- the house brought it in (its party's handle, below)
--   R.gone(visit)                 -- its party left the house
--   R.follow(visit, i, centre, heading) -- guard i's diamond point (plan) off the leader at centre heading heading
--   R.stands(visit, seatPoints)   -- { [member index] = { at, face } } (plan) for the members with no seat at the
--                                 -- table whose seats stand at seatPoints (plan)
--   R.sidestep(post, star, player) -- a guard's playful step into the way (52; CelebRules.sidestep with cfg): the plan
--                                 -- point it steps to, or nil
--   R.backOff(at, face, back)     -- a fan's step back (CelebRules.backOff): the plan point, or nil
--   R.fans()                      -- the visits whose fans and photographer stand in the lobby and have not been held back
--                                 -- (the security's HOLD BACK): each { visit, models (their bodies, never a player's) }
--   R.holdBack(visit, back, hold) -- those bodies step back (the handle's stepBack: back studs, hold seconds, then to their
--                                 -- places) once per visit: the number that stepped, 0 when the visit has none standing
--                                 -- or was held back already
--   R.step(night)                 -- one pass: night { number, fraction (0..1, nil by day) } or nil (no sky): the
--                                 -- night's visits when due (CelebRules.night, at most Overlap in), the meetings, the
--                                 -- chefs' kitchen visits, the guest sets, and the stars' prompts offered (deps.prompts;
--                                 -- none on a star whose body the club has)
-- The chef (74; cfg.Kitchen): once a visit's party is seated, CelebRules.kitchenVisit draws once whether one of its
-- stars (a kitchenChance's) goes into the kitchen, wherever its table is. After cfg.Kitchen.settle seconds seated he
-- walks to the kitchen's door (from a lower-floor table up the monolithic stair: the house walks him across floors on
-- the navmesh), his bodyguards following and holding there; in to nod at the line; to the pass, where each pass deps.kitchen.claim tries his
-- table's key for up to cfg.Kitchen.wait seconds. With a claim he plates (his pose, its plate seconds), then finishes
-- it; with none he nods. Then out by the door and back to his seat, the same way. His party no longer seated (it moves on or
-- leaves), the visit sent home or gone, or his body gone ends it where it is, a claimed plate given back (unclaim); a
-- walk that does not get there sends him back to his seat.
-- A member (visit.members, CelebRules.cast's): { role, star, look, guard, work (cfg.Work[role]), walkAnim
-- (cfg.WalkAnims[role]) }; a lobby member: { role, look, post ("Photo" for the photographer, else "Lobby"), work }.
-- A handle (the house's): seated() (at its table), walking() (on its way somewhere), leaving() (on its way out of the
-- house: its slot under Overlap is free), leaderAt() (plan point or nil),
-- seatPoints() (its table's seats, plan, or nil), tableKey() (its table's GrillKey, else its seat group's key),
-- stars() ({ { id, model } }), playersNear() (the players seated at its table or the next: decision 52),
-- play(name, starId?) (an animation over that star, or all its stars), pose(starId, name, seconds) (that star
-- replays name for seconds; 0 stops it), and for the chef and the guest set: away(starId, spot, floor, holds, opts)
-- (the star walks on the navmesh from its seat or where it stands to spot { at, face } (plan) on floor, from any floor,
-- its party staying where it is; false when that star is not in the house; with holds, { { at, face } }, its
-- bodyguards follow it and stand on them; opts { claim (a Claims key held for the party till it is back), venue (the
-- venue the walk goes into, its doors held) }), arrived(starId) (that walk: nil while walking, true there, false when
-- it did not get there or was replaced), back(starId) (the star rejoins its party: to its seat, or its club dancing,
-- or with its party's own walk where that moved on meanwhile; the bodyguards that followed it follow it back to their
-- stands), and optionally lobby() (the bodies of its fans and photographer standing in the lobby, a list of Models; nil
-- or empty where none stands) and stepBack(back, hold) (those bodies step back studs and return after hold seconds,
-- returning how many stepped), and optionally inClub() (its party staying in its ECLIPSE leg) and lend(starId, loan) (the star's body, the
-- house's NPC, handed to the club: the house leaves it alone and holds its party's stay till back(starId));
-- play(name, starId, weight) plays at weight (0..1).
local CelebRuntime = {}

local STAR = "Star"
local CHEF = "Chef:" -- with the star's id: the chef's taker key on the service queue (Service's staff), his alone

function CelebRuntime.new(deps)
	local cfg, rules = deps.cfg, deps.rules
	local ACTION, REASON = rules.ACTION, rules.REASON
	local R = {}
	local visits = {} -- every visit in the house or waiting, in order
	local toasted = {} -- the pairs of acts that have toasted (CelebRules.toastKey), while both are in
	local night = { number = nil, plan = nil, fired = {} }
	local pressed = {} -- player -> starId -> the time of their last press on that star
	local now = deps.now or os.clock

	function R.active()
		return table.clone(visits)
	end

	function R.waiting()
		local out = {}
		for _, v in visits do
			if not v.handle and not v.home then
				table.insert(out, v)
			end
		end
		return out
	end

	-- how the visit's table is chosen (Seating.choose's opts): a whole group whose cfg.Groups entry takes a room pair
	-- may take a private room's two tables together, or one table holding at least partyMax with the rest standing
	local function seatingFor(who, seated: number)
		local group = cfg.Groups[who.act]
		if group and who.whole and group.roomPair then
			return { pairs = true, least = math.min(seated, deps.partyMax) }
		end
		return nil
	end

	-- a visit for who, waiting to come in
	local function start(who)
		local party = rules.party(who, cfg, deps.rng)
		local route = rules.route(who, cfg, deps.rng)
		local cast = rules.cast(who, party, deps.looks, cfg, deps.partyMax)
		for _, m in cast.members do
			m.work = cfg.Work[m.role]
			m.walkAnim = cfg.WalkAnims[m.role]
		end
		for _, m in cast.lobby do
			m.post = if m.role == "Photographer" then "Photo" else "Lobby"
			m.work = cfg.Work[m.role]
		end
		local guards, leads = 0, 0
		for _, m in cast.members do
			if m.guard then
				guards += 1
			elseif m.role == STAR or m.role == cfg.Vip.role then
				leads += 1
			end
		end
		local v = {
			act = who.act,
			kind = who.kind,
			stars = table.clone(party.stars),
			size = party.size,
			seated = cast.seated,
			itinerary = route.itinerary,
			zones = route.zones,
			members = cast.members,
			lobby = cast.lobby,
			lobbyDelay = cfg.LobbyDelay,
			home = false,
			handle = nil,
			since = now(),
			guards = guards,
			leads = leads,
			seating = seatingFor(who, cast.seated),
		}
		table.insert(visits, v)
		return v
	end

	local function chipFor(key: string)
		for _, chip in cfg.StaffChips do
			if (key == cfg.Random and not chip.star and not chip.group) or chip.star == key or chip.group == key then
				return chip
			end
		end
		if cfg.Stars[key] then
			return { star = key }
		end
		return nil
	end

	-- the guest set's (56, 72; 6b2 interfaces 15) end where a visit goes home or is gone: a set the club has is stopped
	-- (it walks the body out and gives it back), the rail group's members walk back to their parties
	local function railBack(s)
		for id, r in s.rail do
			if r.spot and r.visit.handle and table.find(visits, r.visit) then
				r.visit.handle.back(id)
			end
		end
		table.clear(s.rail)
	end
	local function stopSet(v)
		local s = v.set
		if s and s.phase == "Lent" and deps.guestSet then
			deps.guestSet.stop(s.star, s.loan)
		end
		if s then
			railBack(s)
		end
	end

	function R.sendHome(key: string): boolean
		local any = false
		for i = #visits, 1, -1 do
			local v = visits[i]
			if v.act == key or table.find(v.stars, key) then
				v.home = true
				any = true
				stopSet(v)
				if not v.handle then
					table.remove(visits, i)
				end
			end
		end
		return any
	end

	function R.visit(key: string): (boolean, string)
		local chip = chipFor(key)
		if chip == nil then
			return false, REASON.Unknown
		end
		local res = rules.press(chip, visits, cfg, deps.rng)
		if res.action == ACTION.Start then
			start(res.who)
			return true, REASON.Started
		elseif res.action == ACTION.Home then
			R.sendHome(res.party.act)
			return true, REASON.SentHome
		end
		return false, REASON.Full
	end

	function R.grant(player, starId: string, opts): boolean
		assert(cfg.Stars[starId], "Celeb.grant: no star " .. tostring(starId))
		local name = cfg.CardPrefix .. starId
		local had = player:GetAttribute(name) == true
		player:SetAttribute(name, true)
		if rules.fires(had, opts) then
			deps.events.CardGranted:Fire(player, starId)
		end
		return true
	end

	function R.hold(player, starId: string?): boolean
		local character = player.Character
		if not character then
			return false
		end
		if starId == nil then
			deps.held.clear(character, cfg.Held.card)
			return true
		end
		assert(cfg.Stars[starId], "Celeb.hold: no star " .. tostring(starId))
		deps.held.put(character, starId, cfg.Held.card)
		return true
	end

	function R.entered(v, handle)
		v.handle = handle
	end

	-- the chef's trip over where it is: a claimed plate given back to the pass
	local function chefEnd(c)
		if c.claim then
			local claim = c.claim
			c.claim = nil
			claim.unclaim()
		end
		c.phase = "Done"
	end

	function R.gone(v)
		local set = v.set
		if set and set.loan ~= nil then
			set.loan.revoke()
			railBack(set)
		elseif set then
			set.phase = "Done"
		end
		local i = table.find(visits, v)
		if i then
			table.remove(visits, i)
		end
		if v.chef then
			chefEnd(v.chef)
		end
		-- its toasts are forgotten, so the pair may toast again on a later visit
		for key in toasted do
			local a, b = table.unpack(string.split(key, "|"))
			if a == v.act or b == v.act then
				toasted[key] = nil
			end
		end
	end

	function R.follow(v, i: number, centre: { number }, heading: { number }): { number }
		local followers = #v.members - v.guards - v.leads
		local f = rules.formation(centre, heading, math.max(1, v.leads), v.guards, followers, cfg)
		return f.guards[i].at
	end

	function R.stands(v, seatPoints: { { number } }): { [number]: { at: { number }, face: { number } } }
		local rect = rules.tableRect(seatPoints, cfg.SeatInset)
		local guards, extras = {}, {}
		-- the table's seats bound who sits: past them the rest stand (a whole group at one table)
		for k = math.min(v.seated, #seatPoints) + 1, #v.members do
			table.insert(if v.members[k].guard then guards else extras, k)
		end
		local s = rules.tableStands(rect, #guards, #extras, cfg)
		local out = {}
		for j, k in guards do
			out[k] = s.guards[j]
		end
		for j, k in extras do
			out[k] = s.extras[j]
		end
		return out
	end

	-- a toast (57, 72; 52): the visits' stars and the players' characters, through builder2's toast at key; where it
	-- is absent the visits' stars play the toast themselves. Each player in it is ToastedWith each star there
	-- (interfaces 11)
	local function toastWith(withVisits, players, key)
		local members, origin, stars = {}, nil, {}
		for _, v in withVisits do
			for _, s in v.handle.stars() do
				table.insert(members, s.model)
				origin = origin or s.model
				table.insert(stars, s.id)
			end
		end
		for _, player in players do
			if player.Character then
				table.insert(members, player.Character)
			end
		end
		-- the animation by its id (Toast.start's opts.anim); the clink is the toast's own (its bound default)
		local handle = origin and deps.toast(origin, members, { anim = cfg.ToastId, key = key })
		if not handle then
			for _, v in withVisits do
				v.handle.play(cfg.ToastAnim)
			end
		end
		for _, player in players do
			for _, id in stars do
				deps.events.ToastedWith:Fire(player, id)
			end
		end
	end

	-- the meeting's toast (57, 72): the passer's and the seated party's stars, and the players seated at the seated
	-- party's table or the next (52), at that table's key
	local function toast(passer, seated)
		toastWith({ passer, seated }, seated.handle.playersNear(), seated.handle.tableKey())
	end

	local function meetings()
		local seatedOnes = {}
		for _, v in visits do
			if v.handle and v.handle.seated() then
				local pts = v.handle.seatPoints()
				if pts and #pts > 0 then
					table.insert(seatedOnes, { act = v.act, table = rules.tableRect(pts, cfg.SeatInset), visit = v })
				end
			end
		end
		for _, v in visits do
			local at = v.handle and v.handle.walking() and v.handle.leaderAt()
			if at then
				local other, key = rules.meeting({ act = v.act, at = at }, seatedOnes, toasted, cfg)
				if other then
					toasted[key :: string] = true
					toast(v, other.visit)
				end
			end
		end
	end

	-- the night's visits: drawn once per night number, each started when its time in the night comes, while fewer
	-- than Overlap are in and its act is not in already (a visit of it sent home doesn't count; a missed one is not
	-- tried again)
	local function schedule(n)
		if not n or n.number == nil then
			return
		end
		if n.number ~= night.number then
			night.number = n.number
			night.plan = rules.night(deps.seed, n.number, cfg)
			night.fired = {}
		end
		if not n.fraction then
			return
		end
		for _, i in rules.due(night.plan, n.fraction, night.fired) do
			night.fired[i] = true
			local who = night.plan[i].who
			local busy = false
			for _, v in visits do
				busy = busy or (who.kind == STAR and v.act == who.act and v.home ~= true)
			end
			if not busy and rules.canStart(visits, cfg) then
				start(who)
			end
		end
	end

	-- a visit still waiting for a table after cfg.WaitLimit gives up: it is sent home as R.sendHome does a waiting
	-- visit, and is gone
	local function expire()
		local t = now()
		for i = #visits, 1, -1 do
			local v = visits[i]
			if rules.gaveUp(v, t, cfg) then
				v.home = true
				stopSet(v)
				table.remove(visits, i)
			end
		end
	end

	-- the visit in the house with that star, and the star's model
	local function visitOf(starId: string)
		for _, v in visits do
			if v.handle and not v.home then
				for _, s in v.handle.stars() do
					if s.id == starId then
						return v, s.model
					end
				end
			end
		end
		return nil, nil
	end

	function R.forget(player)
		pressed[player] = nil
	end

	function R.interact(player, starId: string, action: string): string
		local P = cfg.Prompts
		assert(P[action] and table.find(P.order, action), "Celeb.interact: no action " .. tostring(action))
		local v = visitOf(starId)
		if not v then
			return "Gone"
		end
		local t = now()
		local mine = pressed[player] or {}
		pressed[player] = mine
		if mine[starId] and t - mine[starId] < P.Gap then
			return "Soon"
		end
		local anim = P[action].anim
		if action == "Toast" then
			if not (v.handle.seated() and table.find(v.handle.playersNear(), player)) then
				return "Refused"
			end
			mine[starId] = t
			toastWith({ v }, { player }, v.handle.tableKey())
			return action
		end
		mine[starId] = t
		if action == "Photo" then
			v.handle.pose(starId, anim, cfg.PhotoHold)
		else
			v.handle.play(anim, starId)
		end
		if action == "Autograph" then
			R.grant(player, starId)
			R.hold(player, starId)
		end
		return action
	end

	function R.visiting(): { string }
		local out = {}
		for _, v in visits do
			if v.kind == STAR and not v.home and not table.find(out, v.act) then
				table.insert(out, v.act)
			end
		end
		return out
	end

	function R.waitingKeys(): { string }
		local out = {}
		for _, v in visits do
			if v.handle == nil and not v.home then
				local key = if v.kind == STAR then v.act else cfg.Random
				if not table.find(out, key) then
					table.insert(out, key)
				end
			end
		end
		return out
	end

	function R.sidestep(post: { number }, star: { number }, player: { number }): { number }?
		return rules.sidestep(post, star, player, cfg)
	end

	function R.backOff(at: { number }, face: { number }, back: number): { number }?
		return rules.backOff(at, face, back)
	end

	function R.fans()
		local out = {}
		for _, v in visits do
			local h = v.handle
			if h ~= nil and h.lobby ~= nil and v.heldBack ~= true and not v.home then
				local models = h.lobby()
				if #models > 0 then
					table.insert(out, { visit = v, models = models })
				end
			end
		end
		return out
	end

	function R.holdBack(v, back: number, hold: number): number
		local h = v.handle
		if h == nil or h.stepBack == nil or v.heldBack == true then
			return 0
		end
		v.heldBack = true
		return h.stepBack(back, hold)
	end

	function R.leftLift(v, t: number)
		v.outAt = v.outAt or t
	end

	function R.fansDue(v, t: number): boolean
		return v.outAt ~= nil and t >= v.outAt + v.lobbyDelay
	end

	-- the stars' prompts: offered on every star of a visit in the house, TOAST shown while its party is seated; taken
	-- off a visit sent home
	local function offer()
		local prompts = deps.prompts
		if not prompts then
			return
		end
		for _, v in visits do
			if v.handle then
				local seated = v.handle.seated()
				for _, s in v.handle.stars() do
					-- none on a body the club has (the guest set's star at the booth)
					local lent = v.set and v.set.phase == "Lent" and v.set.star == s.id
					prompts.offer(s.model, s.id, { seated = seated, open = not v.home and not lent })
				end
			end
		end
	end

	-- the chef's trip (74): v.chef is nil till his party is seated, then false (no trip this visit) or
	-- { star, phase, since, claim, seconds }. Phases: Settle, Door, Line (walks), Nod, Pass (a walk), Wait, Plate,
	-- Nodded, Exit (a walk), Done
	local WALKS = { Door = true, Line = true, Pass = true, Exit = true }

	local function chefBack(v, c)
		chefEnd(c)
		v.handle.back(c.star)
	end

	-- a walk's leg: on to phase, or back to his seat when the house could not send him
	local function leg(v, c, phase, spot, holds, t)
		local K = cfg.Kitchen
		if v.handle.away(c.star, spot, K.floor, holds) then
			c.phase, c.since = phase, t
		else
			chefBack(v, c)
		end
	end

	local function nod(v, c, phase, t)
		local N = cfg.Kitchen.nod
		v.handle.play(N.anim, c.star, N.weight)
		c.phase, c.since = phase, t
	end

	local function tryClaim(v, c, t)
		local K = cfg.Kitchen
		local claim = deps.kitchen.claim(v.handle.tableKey(), CHEF .. c.star, t)
		if claim then
			c.claim, c.seconds, c.phase, c.since = claim, claim.seconds, "Plate", t
			v.handle.pose(c.star, K.plateAnim, claim.seconds)
		elseif t - c.since >= K.wait then
			nod(v, c, "Nodded", t)
		end
	end

	local function chefStep(v, t)
		local K, h, c = cfg.Kitchen, v.handle, v.chef
		if c == false or (c and c.phase == "Done") then
			return
		end
		if not h.seated() or v.home then
			if c then
				if c.phase == "Plate" then
					h.pose(c.star, K.plateAnim, 0)
				end
				chefEnd(c)
			end
			return
		end
		if c == nil then
			local star = h.away and rules.kitchenVisit(v.stars, cfg, deps.rng)
			v.chef = if star then { star = star, phase = "Settle", since = t } else false
			return
		end
		local here = false
		for _, s in h.stars() do
			here = here or s.id == c.star
		end
		if not here then
			chefEnd(c)
			return
		end
		local ph = c.phase
		if ph == "Settle" then
			if t - c.since >= K.settle then
				-- from his table's floor, whichever; one the house could not send (not in the house) stays seated
				if h.away(c.star, K.door, K.floor, K.holds) then
					c.phase, c.since = "Door", t
				else
					c.phase = "Done"
				end
			end
		elseif WALKS[ph] then
			local there = h.arrived(c.star)
			if there == nil then
				return
			elseif there == false or ph == "Exit" then
				chefBack(v, c)
			elseif ph == "Door" then
				leg(v, c, "Line", K.line, nil, t)
			elseif ph == "Line" then
				nod(v, c, "Nod", t)
			elseif ph == "Pass" then
				c.phase, c.since = "Wait", t
				tryClaim(v, c, t)
			end
		elseif ph == "Nod" then
			if t - c.since >= K.nod.hold then
				leg(v, c, "Pass", K.pass, nil, t)
			end
		elseif ph == "Wait" then
			tryClaim(v, c, t)
		elseif ph == "Plate" then
			if t - c.since >= c.seconds then
				local claim = c.claim
				c.claim = nil
				claim.finish()
				leg(v, c, "Exit", K.door, nil, t)
			end
		elseif ph == "Nodded" then
			if t - c.since >= K.nod.hold then
				leg(v, c, "Exit", K.door, nil, t)
			end
		end
	end

	local function chefs()
		if not deps.kitchen then
			return
		end
		local t = now()
		for _, v in table.clone(visits) do
			if v.handle then
				chefStep(v, t)
			end
		end
	end

	-- the guest set (56, 72; 6b2 interfaces 15), one body per star: v.set is nil till the visit's set star
	-- (rules.setStar) has its party staying in its ECLIPSE leg, then false (no set this visit) or { star, phase, rail }.
	-- Phases: Front (the star walking to the club's hand-over point, cfg.GuestSet.front), Lent (its body lent to the
	-- club, deps.guestSet.start(body, star): the club walks it to the booth, plays and walks it back), Done. While the
	-- club has it, the rail group's members (the star's guestSet.rail) of the visits staying in the house (seated or in
	-- the club) and not sent home walk to the rail spots (cfg.GuestSet.rail, one each, claimed as railKey .. i) and play
	-- one of cfg.GuestSet.moves every cfg.GuestSet.gap seconds there; rail[id] = { visit, spot, phase (Walk, There or
	-- Done), at }. Once the club calls returned the star rejoins its party (back: its stay, or the
	-- party's leave), and the members theirs
	local function staying(w)
		local h = w.handle
		return h.seated() or (h.inClub ~= nil and h.inClub())
	end

	local function railStep(v, s, t)
		local G = cfg.GuestSet
		local rail = cfg.Stars[s.star].guestSet.rail
		local used = {}
		for id, r in s.rail do
			local w = r.visit
			if not table.find(visits, w) then
				s.rail[id] = nil
			elseif r.spot and (w.home or not staying(w)) then
				w.handle.back(id)
				s.rail[id] = nil
			elseif r.phase == "Walk" then
				local there = w.handle.arrived(id)
				if there then
					r.phase, r.at = "There", t + deps.rng:NextNumber(G.gap[1], G.gap[2])
				elseif there == false then
					w.handle.back(id)
					r.phase = "Done"
				end
			elseif r.phase == "There" and t >= r.at then
				w.handle.play(G.moves[deps.rng:NextInteger(1, #G.moves)], id)
				r.at = t + deps.rng:NextNumber(G.gap[1], G.gap[2])
			end
			if s.rail[id] and r.spot then
				used[r.spot] = true
			end
		end
		for _, w in visits do
			if w ~= v and w.handle and w.handle.away and not w.home and staying(w) then
				for _, id in w.stars do
					local star = cfg.Stars[id]
					if star and star.group == rail and not s.rail[id] then
						local spot
						for i in G.rail do
							if not used[i] then
								spot = i
								break
							end
						end
						if not spot then
							return -- every rail spot taken
						end
						local opts = { claim = G.railKey .. spot, venue = G.venue }
						if w.handle.away(id, G.rail[spot], G.floor, nil, opts) then
							s.rail[id] = { visit = w, spot = spot, phase = "Walk" }
							used[spot] = true
						else
							s.rail[id] = { visit = w, phase = "Done" } -- the house could not send it: not again
						end
					end
				end
			end
		end
	end

	-- One table travels with the loan through the house, the adapter and the club's board.
	-- Only its completion can hand control back. A refused start never left the house.
	local function lend(s, h, gs)
		local loan = { warned = false }
		s.loan = loan
		local function returned()
			if s.loan ~= loan then
				return
			end
			s.phase, s.loan = "Done", nil
			railBack(s)
			h.back(s.star, loan)
		end
		loan.returned = returned
		function loan.revoke(): boolean
			if s.loan == loan and gs.revoke(loan) ~= true and not loan.warned then
				loan.warned = true
				deps.warn("CelebRuntime: club did not release " .. s.star)
			end
			return s.loan ~= loan
		end
		local body = h.lend(s.star, loan)
		if body == nil then
			s.phase, s.loan = "Done", nil
			h.back(s.star)
		elseif gs.start(body, s.star, loan) == true then
			s.phase = "Lent"
		else
			returned()
		end
	end

	local function setStep(v, t)
		local s, h, gs = v.set, v.handle, deps.guestSet
		if s == false or (s and s.phase == "Done") then
			return
		end
		if s == nil then
			local star = rules.setStar(v.stars, cfg)
			if not (star and h.inClub and h.lend and h.away) then
				v.set = false
				return
			end
			-- its ECLIPSE leg, and a club to lend the body to (showing nil: no club)
			if v.home or not h.inClub() or gs.showing(star) == nil then
				return
			end
			v.set = if h.away(star, cfg.GuestSet.front, cfg.GuestSet.floor)
				then { star = star, phase = "Front", rail = {} }
				else false
			return
		end
		if s.phase == "Front" then
			if v.home or not h.inClub() then
				h.back(s.star) -- its party moved on: with it
				s.phase = "Done"
				return
			end
			local there = h.arrived(s.star)
			if there == nil then
				return
			end
			if there then
				lend(s, h, gs)
			else
				h.back(s.star)
				s.phase = "Done"
			end
		elseif s.phase == "Lent" then
			if v.home then
				railBack(s)
			else
				railStep(v, s, t)
			end
		end
	end

	local function sets()
		if not deps.guestSet then
			return
		end
		local t = now()
		for _, v in table.clone(visits) do
			if v.handle then
				setStep(v, t)
			end
		end
	end

	function R.step(n)
		expire()
		schedule(n)
		meetings()
		chefs()
		sets()
		offer()
	end

	return R
end

return CelebRuntime
