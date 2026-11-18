--!strict
-- The zone playlists' load-failure backoff (README section 14, review F10-02): pure Luau, plain values, so the server's
-- Playlists applies it and the offline test (studio/sound/tests/loadretry.luau) drives it. A track that doesn't load
-- (a slow asset service or a withdrawn library track) is not dropped for the server's life: it sits out of the draw
-- until a retry time, which grows with each failure in a row (Kit.Sound.Sync.retryBase doubling up to retryMax), and a
-- load that succeeds clears its record.
--   LoadRetry.new()                          -- an empty record: key -> { fails, due }
--   LoadRetry.failed(record, cfg, key, now)  -- `key` failed to load at server time `now`: its retry time is now plus
--                                            -- the delay for its failures in a row
--   LoadRetry.loaded(record, key)            -- `key` loaded: its failures are forgotten
--   LoadRetry.ready(record, list, now)       -- a copy of `list` without the keys whose retry time is still ahead
--   LoadRetry.wait(record, now)              -- seconds until the earliest retry time (never negative), nil when no
--                                            -- key is waiting for one
-- `cfg` is { base, max } (Kit.Sound.Sync's retryBase and retryMax, seconds).
-- ModuleScript at ServerScriptService.DalbitSound.LoadRetry. Mirror of studio/sound/LoadRetry.luau in the project folder.
local LoadRetry = {}

export type Config = { base: number, max: number }
export type Record = { [string]: { fails: number, due: number } }

function LoadRetry.new(): Record
	return {}
end

function LoadRetry.failed(record: Record, cfg: Config, key: string, now: number)
	local fails = if record[key] ~= nil then record[key].fails + 1 else 1
	record[key] = { fails = fails, due = now + math.min(cfg.base * 2 ^ (fails - 1), cfg.max) }
end

function LoadRetry.loaded(record: Record, key: string)
	record[key] = nil
end

function LoadRetry.ready(record: Record, list: { string }, now: number): { string }
	local out = {}
	for _, key in list do
		local r = record[key]
		if r == nil or r.due <= now then
			table.insert(out, key)
		end
	end
	return out
end

function LoadRetry.wait(record: Record, now: number): number?
	local soonest: number? = nil
	for _, r in record do
		if soonest == nil or r.due < soonest then
			soonest = r.due
		end
	end
	return if soonest ~= nil then math.max(soonest - now, 0) else nil
end

return LoadRetry
