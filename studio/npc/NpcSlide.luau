--!strict
-- A sitter's slide along a bench (brief 14 §5 item 7; brief 66 answer 25): moves a body seated on one seat of a bench
-- (SeatGroups.bench) to another along the seats between, seated the whole way. NpcWalk re-exports slide under its own
-- name. Values come from the sitter's cfg: SlideTime (seconds one seat's slide takes), SlidingAttribute (the body's mark
-- while it slides) and Tick.
--
--   NpcSlide.slide(npc, from, to, path, keep?) -- seated on from: slide along the bench to to through the seats of path (the
--                                       -- bench's, either way; nil: straight to to), seated all the way, and sit in
--                                       -- to; true when seated there, false at once if it leaves from on the way (a
--                                       -- player jumping off). npc: any { humanoid, cfg } (an NPC's record, or a
--                                       -- player's stand-in from SeatPrompts)
-- Pure, on plain numbers:
--   NpcSlide.duration(passes, slideTime) -- seconds a slide past passes seats takes: slideTime each
--   NpcSlide.queueWait(regroupWait, slideTime, passes) -- the longest a sitter waits for its bench's way: regroupWait
--                                       -- (its partymates getting there) plus every slide queued ahead of it (passes:
--                                       -- the seats each one passes, NpcSlide.through or NpcSlide.within)
--   NpcSlide.through(seat, slides)      -- taking a seat: the passes of the partymates' slides in (slides: their bench
--                                       -- paths, each from its open end to its seat) that pass seat on their way further
--                                       -- in, so go first (the seat's own sitter's, at the open end, too)
--   NpcSlide.within(path, slides)       -- leaving along path (from its open end to its seat): the passes of the
--                                       -- partymates' slides out whose seats lie on path nearer its open end, so go
--                                       -- first
--
-- The slide eases its seat weld's seat side along the seats' frames in turn (each relative to from: a straight bench's a
-- shift, a curved or joined one's a turn too) at an even pace by distance over duration(#path - 1), so it stays seated
-- and turns with the bench, then sits in to there with no frame between for the body to drop. The body carries
-- cfg.SlidingAttribute for the slide (the food's Setting claims no seat for a diner on the way).
-- Outside Roblox (the offline tests) only the pure parts run.
local RunService = if game then game:GetService("RunService") else nil

local NpcBody = require("./NpcBody")

local NpcSlide = {}

-- the instance names a slide reads: the weld a Seat makes to its sitter
local NAMES = table.freeze({ SeatWeld = "SeatWeld", Weld = "Weld" })

function NpcSlide.duration(passes: number, slideTime: number): number
	return slideTime * passes
end

function NpcSlide.queueWait(regroupWait: number, slideTime: number, passes: { number }): number
	local total = 0
	for _, n in passes do
		total += n
	end
	return regroupWait + NpcSlide.duration(total, slideTime)
end

function NpcSlide.through<T>(seat: T, slides: { { T } }): { number }
	local out = {}
	for _, path in slides do
		if path[#path] ~= seat and table.find(path, seat) ~= nil then
			table.insert(out, #path - 1)
		end
	end
	return out
end

function NpcSlide.within<T>(path: { T }, slides: { { T } }): { number }
	local out = {}
	for _, other in slides do
		local seat = other[#other]
		if seat ~= path[#path] and table.find(path, seat) ~= nil then
			table.insert(out, #other - 1)
		end
	end
	return out
end

-- the seats from from to to (path either way, or the two alone)
local function wayFrom(from: Seat, to: Seat, path: { Seat }?): { Seat }
	local way = path or { from, to }
	if way[1] ~= from then
		way = table.clone(way)
		for i = 1, #way // 2 do
			way[i], way[#way + 1 - i] = way[#way + 1 - i], way[i]
		end
	end
	return way
end

local function slideAlong(npc: any, from: Seat, to: Seat, path: { Seat }?, keep: (() -> boolean)?): boolean
	local found = from:FindFirstChild(NAMES.SeatWeld)
	if npc.humanoid.SeatPart ~= from or found == nil or not found:IsA(NAMES.Weld) then
		return false
	end
	local weld = found :: Weld
	local isPart0 = weld.Part0 == from
	local base = if isPart0 then weld.C0 else weld.C1
	local way = wayFrom(from, to, path)
	-- each seat's frame relative to from, and the distance along the way to it
	local frames, at = {}, { 0 }
	for i, s in way do
		frames[i] = from.CFrame:ToObjectSpace(s.CFrame)
		if i > 1 then
			at[i] = at[i - 1] + (s.Position - way[i - 1].Position).Magnitude
		end
	end
	local total = at[#way]
	local time = NpcSlide.duration(#way - 1, npc.cfg.SlideTime)
	local t0 = os.clock()
	while true do
		if (keep and not keep()) or npc.humanoid.SeatPart ~= from or weld.Parent == nil then
			return false
		end
		local u = if time > 0 then math.min((os.clock() - t0) / time, 1) else 1
		local d = total * (1 - math.cos(math.pi * u)) / 2
		local k = 1
		while k < #way - 1 and at[k + 1] < d do
			k += 1
		end
		local span = at[k + 1] - at[k]
		local frame = frames[k]:Lerp(frames[k + 1], if span > 0 then (d - at[k]) / span else 1) * base
		if isPart0 then
			weld.C0 = frame
		else
			weld.C1 = frame
		end
		if u >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	-- off from and into to in one step, with no frame between for the body to drop
	NpcBody.unseat(npc)
	NpcBody.sitDown(npc, to)
	-- the seat hand-off settles a tick later, as every sit's does
	task.wait(npc.cfg.Tick)
	return npc.humanoid.SeatPart == to
end

function NpcSlide.slide(npc: any, from: Seat, to: Seat, path: { Seat }?, keep: (() -> boolean)?): boolean
	local body = npc.humanoid.Parent
	local mark = npc.cfg.SlidingAttribute
	body:SetAttribute(mark, true)
	local ok, seated = pcall(slideAlong, npc, from, to, path, keep)
	body:SetAttribute(mark, nil)
	if not ok then
		error(seated, 0)
	end
	return seated
end

return NpcSlide
