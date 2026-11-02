--!strict
-- The emote and dance remotes' per-player rate limits (Emotes.server): the acts that go through DalbitShared.Limiter
-- and each act's gap from Kit.Emotes, and the Playing reports' latest-state rule. Pure Luau, no Roblox API, so the
-- offline test (studio/player/tests/emote_limits.luau) drives it with the shared Limiter and a stand-in clock.
--   EmoteLimits.ACT.<a>          -- the Limiter's acts: Emote (a wheel emote started), Cheers (CHEERS TO ALL asked) and
--                                -- Sticks (the glowsticks toggled on)
--   EmoteLimits.gaps(E) -> gaps  -- each act's gap in seconds for Limiter.new: Emote and Cheers E.ReportGap, Sticks
--                                -- E.SticksGap (E is Kit.Emotes)
--   EmoteLimits.STEP.<s>         -- what a change does now: Apply, Wait or None
--   EmoteLimits.latest(lastAt, now, gap, waiting) -> (Step, seconds) -- a change applies at most once per gap: Apply (0)
--                                -- when it never applied (lastAt nil) or gap or more has passed since lastAt; else
--                                -- None (0) when a later look is due already (waiting), or Wait with the seconds left
--                                -- of the gap, after which the caller applies the latest change it holds then
--   EmoteLimits.playing(gap) -> Playing<K> -- each player's Playing reports of a dance (E.ReportGap): the latest one
--                                -- applies, at most once per gap; nothing is lost and a stop always wins
--     playing.report(who, report, now) -> (Report?, seconds?) -- a dance reported: the Report to apply now, or nil and
--                                -- the seconds to wait before calling due (only when no look is due yet; a report
--                                -- within the gap replaces any held one)
--     playing.due(who, now) -> Report? -- the look after the wait: the held Report to apply now (nil when none is held)
--     playing.stop(who)          -- a stop (no dance, death, a new character): the held Report is dropped and no look is
--                                -- due; the caller cancels its wait and applies the stop at once
--     playing.forget(who)        -- drops who's record (the player left)
-- Types: Act, Values, Gaps, Step, Report, Playing<K>.
-- ModuleScript at ServerScriptService.DalbitPlayer.EmoteLimits. Mirror of studio/player/EmoteLimits.luau in the
-- project folder.
local EmoteLimits = {}

export type Act = "Emote" | "Cheers" | "Sticks"
-- the Kit.Emotes values the gaps come from
export type Values = { ReportGap: number, SticksGap: number }
-- act -> seconds, the shape Limiter.new takes (DalbitShared.Limiter's Gaps)
export type Gaps = { [string]: number }
export type Step = "Apply" | "Wait" | "None"
-- a Playing report of a dance: its key and whether it offers the pair
export type Report = { key: string, pair: boolean }
export type Playing<K> = {
	report: (who: K, report: Report, now: number) -> (Report?, number?),
	due: (who: K, now: number) -> Report?,
	stop: (who: K) -> (),
	forget: (who: K) -> (),
}

EmoteLimits.ACT = table.freeze({
	Emote = "Emote" :: Act,
	Cheers = "Cheers" :: Act,
	Sticks = "Sticks" :: Act,
})
local ACT = EmoteLimits.ACT

EmoteLimits.STEP = table.freeze({
	Apply = "Apply" :: Step,
	Wait = "Wait" :: Step,
	None = "None" :: Step,
})
local STEP = EmoteLimits.STEP

function EmoteLimits.gaps(values: Values): Gaps
	local gaps: Gaps = {}
	gaps[ACT.Emote] = values.ReportGap
	gaps[ACT.Cheers] = values.ReportGap
	gaps[ACT.Sticks] = values.SticksGap
	return table.freeze(gaps)
end

function EmoteLimits.latest(lastAt: number?, now: number, gap: number, waiting: boolean): (Step, number)
	if lastAt == nil or now - lastAt >= gap then
		return STEP.Apply, 0
	elseif waiting then
		return STEP.None, 0
	end
	return STEP.Wait, lastAt + gap - now
end

-- a player's record: when a report last applied, the report held for the look, and whether a look is due
type Record = { at: number?, held: Report?, waiting: boolean }

function EmoteLimits.playing<K>(gap: number): Playing<K>
	local records: { [K]: Record } = {}
	local function recordOf(who: K): Record
		local rec = records[who]
		if rec == nil then
			rec = { at = nil, held = nil, waiting = false }
			records[who] = rec
		end
		return rec
	end
	local function report(who: K, r: Report, now: number): (Report?, number?)
		local rec = recordOf(who)
		local step, wait = EmoteLimits.latest(rec.at, now, gap, rec.waiting)
		if step == STEP.Apply then
			rec.at, rec.held = now, nil
			return r, nil
		end
		rec.held = r
		if step == STEP.Wait then
			rec.waiting = true
			return nil, wait
		end
		return nil, nil
	end
	local function due(who: K, now: number): Report?
		local rec = records[who]
		if rec == nil then
			return nil
		end
		rec.waiting = false
		local held = rec.held
		if held == nil then
			return nil
		end
		rec.at, rec.held = now, nil
		return held
	end
	local function stop(who: K)
		local rec = records[who]
		if rec ~= nil then
			rec.held, rec.waiting = nil, false
		end
	end
	local function forget(who: K)
		records[who] = nil
	end
	return table.freeze({ report = report, due = due, stop = stop, forget = forget })
end

return table.freeze(EmoteLimits)
