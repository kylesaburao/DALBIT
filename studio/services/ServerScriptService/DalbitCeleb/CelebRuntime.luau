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
--                                 -- held item), guestSet (optional) { start(look, star, opts), stop(star) } (the club's
--                                 -- GuestSet, 56 and 72: a star with a guestSet asks for its ECLIPSE set as its visit
--                                 -- comes in, opts.model its body, opts.rail its rail group's members in the house;
--                                 -- stopped when the visit is sent home or gone)
-- A runtime R:
--   R.visit(key)                  -- the STAFF row (70): key a star's id, a group's key or "RANDOM": "Start" (a visit
--                                 -- waits to come in), "Home" (it was in or waiting: sent home), "Full" (Overlap
--                                 -- parties in already) or "Unknown"
--   R.sendHome(key)               -- every visit of that act (or with that star) goes home: true when one did
--   R.grant(player, starId, opts) -- the session's card: player attribute cfg.CardPrefix .. starId set, CardGranted
--                                 -- fired with (player, starId) the first time, never with opts.restore (interfaces 9)
--   R.hold(player, starId)        -- that star's card in the character's hand (HeldItem the id, HeldKind cfg.Held.card);
--                                 -- nil puts a held card away (interfaces 10); true when done. Fires nothing
--   R.active()                    -- the visits in the house or waiting, in order
--   R.waiting()                   -- those waiting to come in: each { act, stars, size, seated, itinerary, zones,
--                                 -- members, lobby, lobbyDelay, home }
--   R.entered(visit, handle)      -- the house brought it in (its party's handle, below)
--   R.gone(visit)                 -- its party left the house
--   R.follow(visit, i, centre, heading) -- guard i's diamond point (plan) off the leader at centre heading heading
--   R.stands(visit, seatPoints)   -- { [member index] = { at, face } } (plan) for the members with no seat at the
--                                 -- table whose seats stand at seatPoints (plan)
--   R.step(night)                 -- one pass: night { number, fraction (0..1, nil by day) } or nil (no sky): the
--                                 -- night's visits when due (CelebRules.night, at most Overlap in), and the meetings
-- A member (visit.members, CelebRules.cast's): { role, star, look, guard, work (cfg.Work[role]), walkAnim
-- (cfg.WalkAnims[role]) }; a lobby member: { role, look, post ("Photo" for the photographer, else "Lobby"), work }.
-- A handle (the house's): seated() (at its table), walking() (on its way somewhere), leaderAt() (plan point or nil),
-- seatPoints() (its table's seats, plan, or nil), tableKey(), stars() ({ { id, model } }), playersNear() (the players
-- seated at its table or the next: decision 52), play(name) (an animation over its stars).
local CelebRuntime = {}

local STAR = "Star"

function CelebRuntime.new(deps)
	local cfg, rules = deps.cfg, deps.rules
	local R = {}
	local visits = {} -- every visit in the house or waiting, in order
	local toasted = {} -- the pairs of acts that have toasted (CelebRules.toastKey), while both are in
	local night = { number = nil, plan = nil, fired = {} }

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
		local v = { act = who.act, kind = who.kind, stars = table.clone(party.stars), size = party.size,
			seated = cast.seated, itinerary = route.itinerary, zones = route.zones, members = cast.members,
			lobby = cast.lobby, lobbyDelay = cfg.LobbyDelay, home = false, handle = nil, guards = guards, leads = leads }
		table.insert(visits, v)
		return v
	end

	local function chipFor(key: string)
		for _, chip in cfg.StaffChips do
			if (key == "RANDOM" and not chip.star and not chip.group) or chip.star == key or chip.group == key then
				return chip
			end
		end
		if cfg.Stars[key] then
			return { star = key }
		end
		return nil
	end

	-- the guest set (56, 72) through deps.guestSet: each of the visit's stars with a guestSet asks for it, the club
	-- playing it once that star's body (handle.stars()) is in the club; the rail group's members (guestSet.rail) in the
	-- house and not sent home are its rail
	local function guestSet(v, handle, on: boolean)
		for _, id in v.stars do
			local star = cfg.Stars[id]
			local set = deps.guestSet and star and star.guestSet
			if set and not on then
				deps.guestSet.stop(id)
			elseif set then
				deps.guestSet.start(star.look, id, {
					model = function()
						for _, s in handle.stars() do
							if s.id == id then
								return s.model
							end
						end
						return nil
					end,
					rail = function()
						local out = {}
						for _, w in visits do
							for _, sid in (if w.handle and not w.home then w.stars else {}) do
								local s = cfg.Stars[sid]
								if s and s.group == set.rail then
									table.insert(out, { star = sid, look = s.look })
								end
							end
						end
						return out
					end,
				})
			end
		end
	end

	function R.sendHome(key: string): boolean
		local any = false
		for i = #visits, 1, -1 do
			local v = visits[i]
			if v.act == key or table.find(v.stars, key) then
				v.home = true
				any = true
				guestSet(v, v.handle, false)
				if not v.handle then
					table.remove(visits, i)
				end
			end
		end
		return any
	end

	function R.visit(key: string): string
		local chip = chipFor(key)
		if not chip then
			return "Unknown"
		end
		local res = rules.press(chip, visits, cfg, deps.rng)
		if res.action == "Start" then
			start(res.who)
		elseif res.action == "Home" then
			R.sendHome(res.party.act)
		end
		return res.action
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
		guestSet(v, handle, true)
	end

	function R.gone(v)
		guestSet(v, v.handle, false)
		local i = table.find(visits, v)
		if i then
			table.remove(visits, i)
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
		for k = v.seated + 1, #v.members do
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

	-- the meeting's toast (57, 72): the passer's and the seated party's stars, and the players seated at the seated
	-- party's table or the next (52), through builder2's toast at that table's key; where it is absent, both parties'
	-- stars play the toast themselves. Each player in it is ToastedWith each star there (interfaces 11)
	local function toast(passer, seated)
		local members, origin, stars = {}, nil, {}
		for _, v in { passer, seated } do
			for _, s in v.handle.stars() do
				table.insert(members, s.model)
				origin = origin or s.model
				table.insert(stars, s.id)
			end
		end
		local players = seated.handle.playersNear()
		for _, player in players do
			if player.Character then
				table.insert(members, player.Character)
			end
		end
		local handle = origin and deps.toast(origin, members, { anim = cfg.ToastAnim, clink = true,
			key = seated.handle.tableKey() })
		if not handle then
			passer.handle.play(cfg.ToastAnim)
			seated.handle.play(cfg.ToastAnim)
		end
		for _, player in players do
			for _, id in stars do
				deps.events.ToastedWith:Fire(player, id)
			end
		end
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
	-- than Overlap are in and its act is not in already (a missed one is not tried again)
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
				busy = busy or (who.kind == STAR and v.act == who.act)
			end
			if not busy and rules.canStart(visits, cfg) then
				start(who)
			end
		end
	end

	function R.step(n)
		schedule(n)
		meetings()
	end

	return R
end

return CelebRuntime
