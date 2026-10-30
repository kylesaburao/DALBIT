-- The staff's state machines (phase 6a): servers working the service queue, and the host greeting arrivals. Pure
-- Luau, no Roblox API: the runtime walks and animates, reports arrivals as events, and passes the time in. The rest of
-- the staff (cooks, bartenders, the hall DJ, ECLIPSE's coat check, security and VIP host) keep their posts and need
-- no machine: the runtime loops their work animations there.
--
-- A server covers some zones. At its post it takes the oldest open job in them (Service.take). An Order or a Bill
-- takes it straight to the table; a Serve first to its pickup (the kitchen pass on the main floor, the service lift
-- downstairs) for the tray, then to the table. At the table it acts for cfg.ActTime[kind] seconds, finishes the job
-- (the party gets its Served or Billed) and walks back to its post. A walk that fails gives the job back for another
-- server, and this server passes it over for cfg.JobCooldown seconds (when set), so a table it cannot reach does not
-- hold it from the newer jobs; a job whose party moved on meanwhile is abandoned on the way. A Visit (a player's table) goes straight to
-- the table like an Order and finishes with no party event.
--   AtPost -> ToPickup (Serve) -> ToTable -> Acting -> Returning -> AtPost
--
-- The host keeps a queue of arrivals (parties and, by the user's round 3, possibly players) at the host desk and
-- greets them in turn, cfg.GreetTime seconds each; a party greeted gets its Greeted.
--
--   Staff.newServer(id, zones, now)      -- zones: a set { [zone] = true }
--   Staff.update(s, q, now, cfg)         -- moves a server on by the queue and its timers; returns { party, event }
--                                        -- when it finished a party's job (send event to that party), else nil
--   Staff.handle(s, event, now, q, cfg)  -- Arrived or Failed for the server's walk; true when the state changed
--   Staff.goal(s)                        -- where the server is walking: "Pickup", "Table", "Post", or nil
--   Staff.newHost(now)
--   Staff.arrive(h, key, party)          -- queues an arrival (party: its id, or nil for a player)
--   Staff.leave(h, key)                  -- drops an arrival that went on without a greeting
--   Staff.updateHost(h, now, cfg)        -- the host's next greeting; returns { key, party } when one ends, else nil
-- Mirror of studio/npc/Staff.luau in the project folder.
local Service = require(if script then script.Parent.Service else "./Service")

local Staff = {}

export type Server = { id: any, zones: { [string]: boolean }, state: string, job: any?, since: number,
	deadline: number?, cooldown: { [any]: number } }
export type Host = { queue: { { key: any, party: number? } }, current: { key: any, party: number? }?,
	deadline: number?, state: string }

local function enter(s, state: string, now: number, timer: number?)
	s.state = state
	s.since = now
	s.deadline = timer and now + timer or nil
end

function Staff.newServer(id: any, zones: { [string]: boolean }, now: number): Server
	return { id = id, zones = zones, state = "AtPost", job = nil, since = now, deadline = nil, cooldown = {} }
end

local GOALS = table.freeze({ ToPickup = "Pickup", ToTable = "Table", Returning = "Post" })

function Staff.goal(s: Server): string?
	return GOALS[s.state]
end

-- the server drops a job that no longer exists (its party moved on) and heads back
local function abandoned(s: Server, q, now: number): boolean
	if s.job and not table.find(q.jobs, s.job) then
		s.job = nil
		enter(s, "Returning", now)
		return true
	end
	return false
end

function Staff.update(s: Server, q, now: number, cfg): { party: number, event: string }?
	if s.state == "AtPost" then
		-- the jobs this server could not reach lately are passed over until their cooldown ends
		for job, untilTime in s.cooldown do
			if now >= untilTime then
				s.cooldown[job] = nil
			end
		end
		local job = Service.take(q, s.id, s.zones, now, function(j)
			return s.cooldown[j] ~= nil
		end)
		if job then
			s.job = job
			enter(s, job.kind == "Serve" and "ToPickup" or "ToTable", now)
		end
		return nil
	end
	if (s.state == "ToPickup" or s.state == "ToTable") and abandoned(s, q, now) then
		return nil
	end
	if s.state == "Acting" and s.deadline and now >= s.deadline then
		local job = s.job
		s.job = nil
		enter(s, "Returning", now)
		local event = job and Service.finish(q, job)
		if job and event then
			return { party = job.party, event = event }
		end
	end
	return nil
end

function Staff.handle(s: Server, event: string, now: number, q, cfg): boolean
	if event == "Failed" and (s.state == "ToPickup" or s.state == "ToTable") then
		if s.job and cfg.JobCooldown then
			s.cooldown[s.job] = now + cfg.JobCooldown
		end
		Service.giveBack(q, s.id)
		s.job = nil
		enter(s, "Returning", now)
		return true
	end
	if event == "Failed" and s.state == "Returning" then
		enter(s, "AtPost", now) -- the runtime puts it back at its post
		return true
	end
	if event ~= "Arrived" then
		return false
	end
	if s.state == "ToPickup" then
		enter(s, "ToTable", now)
	elseif s.state == "ToTable" then
		enter(s, "Acting", now, cfg.ActTime[s.job.kind])
	elseif s.state == "Returning" then
		enter(s, "AtPost", now)
	else
		return false
	end
	return true
end

function Staff.newHost(now: number): Host
	return { queue = {}, current = nil, deadline = nil, state = "AtPost" }
end

function Staff.arrive(h: Host, key: any, party: number?)
	if h.current and h.current.key == key then
		return
	end
	for _, a in h.queue do
		if a.key == key then
			return
		end
	end
	table.insert(h.queue, { key = key, party = party })
end

function Staff.leave(h: Host, key: any)
	for i = #h.queue, 1, -1 do
		if h.queue[i].key == key then
			table.remove(h.queue, i)
		end
	end
end

function Staff.updateHost(h: Host, now: number, cfg): { key: any, party: number? }?
	if h.current and h.deadline and now >= h.deadline then
		local done = h.current
		h.current, h.deadline, h.state = nil, nil, "AtPost"
		return done
	end
	if not h.current and #h.queue > 0 then
		h.current = table.remove(h.queue, 1)
		h.deadline = now + cfg.GreetTime
		h.state = "Greeting"
	end
	return nil
end

return Staff
