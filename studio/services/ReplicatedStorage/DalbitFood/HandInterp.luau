--!strict
-- HandInterp: other diners' hands (phase 6b3-A, sub-task A4; contract C2's replication). Pure Luau with no Roblox API, so
-- the offline tests drive it.
--   The sender: the own hand's smoothed target goes out at most SendRate a second, and only once it (or the lean) has
-- moved MinMove since the last one sent: a still hand sends nothing. The buffer: each other diner's samples, stamped
-- with their arrival time, kept in a ring of Buffer; a frame plays them Delay behind now, linearly between the two
-- samples around that time, holding the newest past the end and the oldest before the start. Neither makes anything
-- per call.
--
--   HandInterp.newSender() -> Sender
--   HandInterp.shouldSend(sender, now, x, y, z, lean, rate, minMove) -> boolean   true: send now (and it is recorded)
--   HandInterp.newBuffer(capacity) -> Buffer
--   HandInterp.push(buffer, at, x, y, z, lean)
--   HandInterp.sample(buffer, now, delay) -> ok, x, y, z, lean                      ok false: nothing received yet
--   HandInterp.clear(buffer)
-- ModuleScript at ReplicatedStorage.DalbitFood.HandInterp. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandInterp.luau.

local HandInterp = {}

export type Sender = { at: number, x: number, y: number, z: number, lean: number, sent: boolean }

export type Buffer = {
	cap: number,
	n: number,
	head: number, -- the slot the next push writes
	at: { number },
	x: { number },
	y: { number },
	z: { number },
	lean: { number },
}

function HandInterp.newSender(): Sender
	return { at = -math.huge, x = 0, y = 0, z = 0, lean = 0, sent = false }
end

function HandInterp.shouldSend(
	s: Sender,
	now: number,
	x: number,
	y: number,
	z: number,
	lean: number,
	rate: number,
	minMove: number
): boolean
	if rate <= 0 or now - s.at < 1 / rate then
		return false
	end
	if s.sent then
		local moved = math.sqrt((x - s.x) ^ 2 + (y - s.y) ^ 2 + (z - s.z) ^ 2)
		if moved < minMove and math.abs(lean - s.lean) < minMove then
			return false
		end
	end
	s.at, s.x, s.y, s.z, s.lean, s.sent = now, x, y, z, lean, true
	return true
end

function HandInterp.newBuffer(capacity: number): Buffer
	local cap = math.max(2, capacity)
	local function zeros(): { number }
		return table.create(cap, 0)
	end
	return { cap = cap, n = 0, head = 1, at = zeros(), x = zeros(), y = zeros(), z = zeros(), lean = zeros() }
end

function HandInterp.clear(b: Buffer)
	b.n, b.head = 0, 1
end

function HandInterp.push(b: Buffer, at: number, x: number, y: number, z: number, lean: number)
	local i = b.head
	b.at[i], b.x[i], b.y[i], b.z[i], b.lean[i] = at, x, y, z, lean
	b.head = i % b.cap + 1
	b.n = math.min(b.n + 1, b.cap)
end

-- the slot of the k-th oldest sample (k from 1)
local function slot(b: Buffer, k: number): number
	return (b.head - 1 - b.n + k - 1) % b.cap + 1
end

function HandInterp.sample(b: Buffer, now: number, delay: number): (boolean, number, number, number, number)
	if b.n == 0 then
		return false, 0, 0, 0, 0
	end
	local when = now - delay
	local first = slot(b, 1)
	if when <= b.at[first] then
		return true, b.x[first], b.y[first], b.z[first], b.lean[first]
	end
	for k = 2, b.n do
		local j = slot(b, k)
		if when <= b.at[j] then
			local i = slot(b, k - 1)
			local span = b.at[j] - b.at[i]
			local f = if span > 0 then (when - b.at[i]) / span else 1
			return true,
				b.x[i] + (b.x[j] - b.x[i]) * f,
				b.y[i] + (b.y[j] - b.y[i]) * f,
				b.z[i] + (b.z[j] - b.z[i]) * f,
				b.lean[i] + (b.lean[j] - b.lean[i]) * f
		end
	end
	local last = slot(b, b.n)
	return true, b.x[last], b.y[last], b.z[last], b.lean[last]
end

return table.freeze(HandInterp)
