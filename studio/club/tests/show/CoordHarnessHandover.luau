--!strict
-- CoordHarnessHandover: the heads' dark-change check at pattern and stage handovers and at a session's start, for the
-- coord_harness_eclipse_handover suite and the stadium's coord_harness_stadium_*handover suites (brief 85 round 2). Not a
-- suite. Pure: each suite reads its venue's frames (what a player sees) into Samples and passes them in, with the lines
-- to judge.
-- The spec's rule (docs/detail-notes/85-coordinated-firing/INDEX.md item 6, and each pattern README's "Head looks and
-- head moves"): "Heads hold named positions and change them on bar lines. ... A change every head makes together by one
-- rule is a lit sweep timed in beats that lands on the bar line, with no dark time ... Only a change between unrelated
-- looks at a section line is made dark, in the time that move needs." So from a line until the incoming pattern's first
-- drawn move, a head that is lit on two consecutive frames holds its aim; it may move only while dark.
--   CoordHarnessHandover.changes(samples) -> { number }   each sample time where the rig's pattern or stage differs from
--     the sample before (the first sample's is not one: a session's start is the suite's own line)
--   CoordHarnessHandover.judge(samples, lines) -> { LineResult }   per line, every pair of consecutive samples whose
--     later one is at or after line.t and before line.toT (the straddling pair included): each head lit on both samples
--     (level above 0, a direction on both) turns its beam's direction by at most line.tolDeg; a turn over it is a lit
--     move. A pair belongs to the latest line at or before its later sample
--   CoordHarnessHandover.rate(limits) -> number   the fastest a head's beam turns under its manifest limits, degrees a
--     second (pan and tilt velocities combined; a pan turns the beam by at most its own angle): the bound a drawn lit
--     sweep keeps
--   CoordHarnessHandover.litTurn(samples, fromT, toT) -> number   the largest per-frame turn of any lit head with its
--     later sample in [fromT, toT), degrees (the controls': a reader blind to motion sees none)
--   CoordHarnessHandover.ok(results) -> boolean   no line saw a lit move, and some pair was judged (a line whose heads
--     are dark throughout judges none)
--   CoordHarnessHandover.text(result) -> string   one line's evidence
export type Sample = {
	t: number,
	pattern: string?,
	stage: number,
	-- per head, by the suite's census order: its player-visible level and its beam's unit world direction (nil: unseen)
	level: { number },
	dir: { [number]: { number } },
}
export type Line = { t: number, toT: number, tolDeg: number, name: string }
export type Move = { t: number, head: number, deg: number, levels: { number } }
export type LineResult = { line: Line, judged: number, moves: { Move }, worst: Move? }

local CoordHarnessHandover = {}

local function angle(a: { number }, b: { number }): number
	local dot = math.clamp(a[1] * b[1] + a[2] * b[2] + a[3] * b[3], -1, 1)
	return math.deg(math.acos(dot))
end

-- each head lit on both samples, with its turn between them
local function eachLit(a: Sample, b: Sample, f: (k: number, deg: number) -> ())
	for k, la in a.level do
		local lb, da, db = b.level[k], a.dir[k], b.dir[k]
		if la > 0 and lb ~= nil and lb > 0 and da ~= nil and db ~= nil then
			f(k, angle(da, db))
		end
	end
end

function CoordHarnessHandover.changes(samples: { Sample }): { number }
	local out: { number } = {}
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if a.pattern ~= b.pattern or a.stage ~= b.stage then
			table.insert(out, b.t)
		end
	end
	return out
end

-- the latest line at or before t (nil: none)
local function governing(t: number, lines: { Line }): number?
	local best: number? = nil
	for i, line in lines do
		if line.t <= t and (best == nil or line.t >= lines[best].t) then
			best = i
		end
	end
	return best
end

function CoordHarnessHandover.judge(samples: { Sample }, lines: { Line }): { LineResult }
	local out: { LineResult } = {}
	for i, line in lines do
		out[i] = { line = line, judged = 0, moves = {}, worst = nil }
	end
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		local g = governing(b.t, lines)
		if g ~= nil and b.t < lines[g].toT then
			local r = out[g]
			eachLit(a, b, function(k: number, deg: number)
				r.judged += 1
				if deg > r.line.tolDeg then
					local m = { t = b.t, head = k, deg = deg, levels = { a.level[k], b.level[k] } }
					table.insert(r.moves, m)
					local w = r.worst
					if w == nil or deg > w.deg then
						r.worst = m
					end
				end
			end)
		end
	end
	return out
end

function CoordHarnessHandover.rate(limits: { panVelocity: number, tiltVelocity: number }): number
	return math.deg(math.sqrt(limits.panVelocity ^ 2 + limits.tiltVelocity ^ 2))
end

function CoordHarnessHandover.litTurn(samples: { Sample }, fromT: number, toT: number): number
	local most = 0
	for i = 2, #samples do
		local a, b = samples[i - 1], samples[i]
		if b.t >= fromT and b.t < toT then
			eachLit(a, b, function(_k: number, deg: number)
				most = math.max(most, deg)
			end)
		end
	end
	return most
end

function CoordHarnessHandover.ok(results: { LineResult }): boolean
	local judged = 0
	for _, r in results do
		if #r.moves > 0 then
			return false
		end
		judged += r.judged
	end
	return judged > 0
end

function CoordHarnessHandover.text(r: LineResult): string
	local heads: { [number]: boolean } = {}
	local count = 0
	for _, m in r.moves do
		if not heads[m.head] then
			heads[m.head], count = true, count + 1
		end
	end
	local w = r.worst
	local worst = if w ~= nil
		then string.format(
			"; worst %.1f degrees in a frame, head %d at %.3f s, levels %.2f to %.2f",
			w.deg,
			w.head,
			w.t,
			w.levels[1],
			w.levels[2]
		)
		else ""
	return string.format(
		"%s %.3f s to %.3f s (tolerance %.2f degrees a frame): %d lit head pairs judged, %d lit moves on %d heads%s",
		r.line.name,
		r.line.t,
		r.line.toT,
		r.line.tolDeg,
		r.judged,
		#r.moves,
		count,
		worst
	)
end

return table.freeze(CoordHarnessHandover)
