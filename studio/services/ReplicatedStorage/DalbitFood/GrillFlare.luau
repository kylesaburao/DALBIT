--!strict
-- Flare-ups on a grill (phase 6b3-C; brief 22 item 43: "only fatty meats (pork belly, jowl, galbi), about once every
-- 2 min of grilling. Flames show over that spot and pieces there burn twice as fast. Water puts it out, or it dies
-- down after about 10 s"). Pure Luau, no requires of the game; time and rng are passed in, numbers are cfg.Flare.
--
-- Fat seconds: a grill banks the seconds a fatty piece (a class with Fatty) has been on it (fatSecs as of fatAt,
-- fatOn whether one has been on since). Grill's mutations call GrillFlare.touch after they change the pieces, so the
-- presence is constant between banks and the count is exact whatever the step spacing. While a flare burns no fat
-- seconds count: they resume when it ends.
--
-- Start: GrillFlare.step (through Grill.step) draws flareIn from cfg.Flare.Every the first time, and once fatSecs
-- reaches it starts a flare at the exact moment it did (not at the step), centred on a fatty piece drawn with rng
-- (its pos; a seed without pos makes a flare with no pos, which covers only the seed; a flare with a pos covers the
-- pieces whose pos lies within cfg.Flare.Radius, a piece without pos never), lasting cfg.Flare.Lasts.
--
-- Rates: a piece under the flare gets one boost { from, untilAt, rate = cfg.Flare.Rate }; GrillPiece.sideSeconds adds
-- (rate - 1) x the overlap of [max(from, downAt), min(now, untilAt)], so seconds stay analytic across the flare's
-- start and end, with nothing to bank at either boundary. A piece placed or flipped into a live flare gets a boost
-- from that moment; one placed or flipped elsewhere loses it. A dousing ends every boost at that moment. A cut's two
-- pieces keep the boost they shared. A piece flipped between a late step's flare start and the step itself only
-- takes the boost from its flip (the step could not see it before).
--
--   GrillFlare.touch(grill, now)           -- bank fat seconds, then note whether a fatty piece is on now
--   GrillFlare.active(grill, now)          -- the live flare, or nil
--   GrillFlare.covers(flare, piece)        -- the piece is in the flare's spot
--   GrillFlare.enter(grill, piece, now)    -- give or drop the piece's boost for where it lies now (after place/flip)
--   GrillFlare.step(grill, now, rng)       -- { Event }: FlareOut for a flare that has died, FlareStart for a new one
--   GrillFlare.douse(grill, now)           -- water: the live flare goes out now; true if there was one
local GrillPiece = require("./GrillPiece")

type Piece = GrillPiece.Piece
type GrillRecord = GrillPiece.GrillRecord
type Flare = GrillPiece.Flare
type Event = GrillPiece.Event
type Rng = GrillPiece.Rng

local EVENT = GrillPiece.EVENT

local GrillFlare = {}

local function isFatty(grill: GrillRecord, piece: Piece): boolean
	return not piece.frozen and GrillPiece.class(grill.cfg, piece.cls).Fatty
end

local function hasFatty(grill: GrillRecord): boolean
	for _, p in grill.pieces do
		if isFatty(grill, p) then
			return true
		end
	end
	return false
end

-- the moment fat seconds count from: fatAt, or the end of a flare that outlasted it
local function countFrom(grill: GrillRecord): number
	local flare = grill.flare
	if flare ~= nil then
		return math.max(grill.fatAt, flare.untilAt)
	end
	return grill.fatAt
end

function GrillFlare.touch(grill: GrillRecord, now: number)
	if grill.fatOn then
		grill.fatSecs += math.max(0, now - countFrom(grill))
	end
	grill.fatAt = math.max(grill.fatAt, now)
	grill.fatOn = hasFatty(grill)
end

function GrillFlare.active(grill: GrillRecord, now: number): Flare?
	local flare = grill.flare
	if flare ~= nil and now >= flare.from and now < flare.untilAt then
		return flare
	end
	return nil
end

function GrillFlare.covers(flare: Flare, piece: Piece): boolean
	local at, centre = piece.pos, flare.pos
	if centre == nil then
		return piece.id == flare.seed
	elseif at == nil then
		return false
	end
	local dx, dz = at.x - centre.x, at.z - centre.z
	return dx * dx + dz * dz <= flare.radius * flare.radius
end

local function boostFor(grill: GrillRecord, flare: Flare, from: number)
	return { from = from, untilAt = flare.untilAt, rate = grill.cfg.Flare.Rate }
end

function GrillFlare.enter(grill: GrillRecord, piece: Piece, now: number)
	local flare = GrillFlare.active(grill, now)
	if flare ~= nil and GrillFlare.covers(flare, piece) then
		piece.boost = boostFor(grill, flare, now)
	else
		piece.boost = nil
	end
end

local function fattyPieces(grill: GrillRecord): { Piece }
	local out = {}
	for _, p in grill.pieces do
		if isFatty(grill, p) then
			table.insert(out, p)
		end
	end
	return out
end

local function draw(grill: GrillRecord, rng: Rng): number
	local every = grill.cfg.Flare.Every
	return rng:NextNumber(every[1], every[2])
end

local function start(grill: GrillRecord, at: number, rng: Rng): Flare?
	local fatty = fattyPieces(grill)
	if #fatty == 0 then
		return nil
	end
	local seed = fatty[math.clamp(math.floor(rng:NextNumber() * #fatty) + 1, 1, #fatty)]
	local F = grill.cfg.Flare
	local flare: Flare = {
		from = at,
		untilAt = at + F.Lasts,
		pos = if seed.pos ~= nil then { x = seed.pos.x, z = seed.pos.z } else nil,
		radius = F.Radius,
		seed = seed.id,
	}
	for _, p in grill.pieces do
		if not p.frozen and GrillFlare.covers(flare, p) then
			p.boost = boostFor(grill, flare, at)
		end
	end
	return flare
end

function GrillFlare.step(grill: GrillRecord, now: number, rng: Rng): { Event }
	local events: { Event } = {}
	local flare = grill.flare
	if flare ~= nil then
		if now < flare.untilAt then
			return events
		end
		GrillFlare.touch(grill, now)
		grill.flare = nil
		table.insert(events, { kind = EVENT.FlareOut, at = flare.untilAt })
	end
	if grill.flareIn == nil then
		grill.flareIn = draw(grill, rng)
	end
	local need = grill.flareIn :: number
	if not grill.fatOn then
		return events
	end
	local from = countFrom(grill)
	local have = grill.fatSecs + math.max(0, now - from)
	if have < need then
		return events
	end
	local at = from + (need - grill.fatSecs)
	local started = start(grill, at, rng)
	grill.fatSecs, grill.fatAt = 0, now
	grill.flareIn = draw(grill, rng)
	if started ~= nil then
		grill.flare = started
		table.insert(events, { kind = EVENT.FlareStart, at = at })
		if now >= started.untilAt then
			grill.flare = nil
			table.insert(events, { kind = EVENT.FlareOut, at = started.untilAt })
		end
	end
	return events
end

function GrillFlare.douse(grill: GrillRecord, now: number): boolean
	local flare = GrillFlare.active(grill, now)
	if flare == nil then
		return false
	end
	GrillFlare.touch(grill, now)
	for _, p in grill.pieces do
		local b = p.boost
		if b ~= nil and b.from >= flare.from and b.untilAt > now then
			b.untilAt = now
		end
	end
	grill.flare = nil
	return true
end

return GrillFlare
