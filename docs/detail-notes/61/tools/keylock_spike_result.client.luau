-- The key-lock spike's verdict (docs/detail-notes/61/dj-workflow.md, "The key-lock spike, before the build").
-- Run in TestPlace4 during Play with execute_luau, datamodel Client, in the same Client datamodel as, and after,
-- keylock_spike_start.client.luau. It reads the arrays through the BindableFunction DATA_NAME under the local player's
-- PlayerScripts and returns a short string; while the recording is unfinished it returns "running <n> frames".
-- Per shifted pitch it reports:
--   delay  the lag in frames (0..MAX_LAG) that maximises the Pearson correlation of the RMS envelope against the plain
--          copy's, and that many frames of mean dt in ms;
--   rms    the dB difference of the shifted copy's mean RMS from the plain copy's;
--   b/m/h  the worst WINDOW_SECONDS-window dB difference of mean band level (bass, mid, high), shifted against plain;
--   drop   the dropout frame count, raw (a shifted rms of 0 while the plain rms is above 0), no threshold.
-- Then PASS or FAIL per the doc: the lags equal within one frame across the pitches, rms within RMS_DB, bands within
-- BAND_DB. Dropouts print without a verdict. A window with a band mean below FLOOR in either copy is compared at FLOOR.
local DATA_NAME = "KeylockSpikeData"
local MAX_LAG = 30
local WINDOW_SECONDS = 5
local RMS_DB = 1
local BAND_DB = 2
local FLOOR = 1e-6
local MS = 1000

local Players = game:GetService("Players")
local scripts = Players.LocalPlayer:WaitForChild("PlayerScripts")
local share = scripts:FindFirstChild(DATA_NAME)
if share == nil then
	return "no data: run keylock_spike_start first"
end
local data = (share :: BindableFunction):Invoke()
local n: number = data.frames
if not data.done then
	return string.format("running %d frames", n)
end
if n < MAX_LAG * 2 then
	return string.format("too few frames: %d (%s)", n, data.note)
end

local function mean(a: { number }, from: number, to: number): number
	local sum = 0
	for i = from, to do
		sum += a[i]
	end
	return sum / (to - from + 1)
end

local function dB(num: number, den: number): number
	return 20 * math.log10(math.max(num, FLOOR) / math.max(den, FLOOR))
end

-- the lag (frames, 0..MAX_LAG) at which b[i + lag] best follows a[i], by Pearson correlation
local function bestLag(a: { number }, b: { number }): number
	local best, bestR = 0, -math.huge
	for lag = 0, MAX_LAG do
		local count = n - lag
		local ma, mb = mean(a, 1, count), mean(b, 1 + lag, n)
		local sab, saa, sbb = 0, 0, 0
		for i = 1, count do
			local x, y = a[i] - ma, b[i + lag] - mb
			sab += x * y
			saa += x * x
			sbb += y * y
		end
		local r = if saa > 0 and sbb > 0 then sab / math.sqrt(saa * sbb) else 0
		if r > bestR then
			best, bestR = lag, r
		end
	end
	return best
end

-- the largest |dB| over non-overlapping WINDOW_SECONDS windows of the recording, frames with a known band only
local function worstWindow(plain: { number }, shifted: { number }): number
	local worst = 0
	local first = 1
	while first <= n do
		local window = math.floor(data.t[first] / WINDOW_SECONDS)
		local last = first
		while last < n and math.floor(data.t[last + 1] / WINDOW_SECONDS) == window do
			last += 1
		end
		local sp, ss, count = 0, 0, 0
		for i = first, last do
			if plain[i] >= 0 and shifted[i] >= 0 then
				sp += plain[i]
				ss += shifted[i]
				count += 1
			end
		end
		if count > 0 then
			worst = math.max(worst, math.abs(dB(ss / count, sp / count)))
		end
		first = last + 1
	end
	return worst
end

local meanDt = mean(data.dt, 1, n)
local plain = data.analyzers[1]
local lines = { string.format("%s frames %d dt %.2fms %s", data.key, n, meanDt * MS, data.note) }
local lags: { number } = {}
local pass = true
for k, pitch in data.pitches do
	local s = data.analyzers[1 + k]
	local lag = bestLag(plain.rms, s.rms)
	local rmsDb = dB(mean(s.rms, 1, n), mean(plain.rms, 1, n))
	local b = worstWindow(plain.bass, s.bass)
	local m = worstWindow(plain.mid, s.mid)
	local h = worstWindow(plain.high, s.high)
	table.insert(lags, lag)
	pass = pass and math.abs(rmsDb) <= RMS_DB and b <= BAND_DB and m <= BAND_DB and h <= BAND_DB
	table.insert(
		lines,
		string.format(
			"p%.3f lag %df %dms rms %+.2fdB b%.1f m%.1f h%.1f drop %d",
			pitch,
			lag,
			math.round(lag * meanDt * MS),
			rmsDb,
			b,
			m,
			h,
			data.dropouts[k]
		)
	)
end
pass = pass and math.max(table.unpack(lags)) - math.min(table.unpack(lags)) <= 1
table.insert(lines, if pass then "PASS" else "FAIL")
return table.concat(lines, "\n")
