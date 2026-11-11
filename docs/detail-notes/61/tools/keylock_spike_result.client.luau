-- The key-lock spike's verdict (docs/detail-notes/61/dj-workflow.md, "The key-lock spike, before the build").
-- Run in TestPlace4 during Play with execute_luau, datamodel Client, in the same Client datamodel as, and after,
-- keylock_spike_start.client.luau. It reads the arrays through the BindableFunction DATA_NAME under the local player's
-- PlayerScripts and returns a short string (under 1 KB); while the recording is unfinished it returns "running <n>
-- frames". The mode is the recorder's (data.mode).
-- Per compared pair (plain analyzer, tested analyzer) it reports:
--   lag    the lag in frames (0..MAX_LAG) that maximises the Pearson correlation of the tested RMS envelope against the
--          plain one's over the same frames, and that many frames of mean dt in ms;
--   drop   the dropout frame count, raw (a tested rms of 0 while the plain rms is above 0), no threshold.
-- Mode "pitch" (a transposition at speed 1) also reports per pair
--   rms    the dB difference of the tested copy's mean RMS from the plain copy's (mk is its negative);
--   b/m/h  the worst WINDOW_SECONDS-window dB difference of mean band level (bass, mid, high), tested against plain.
-- Mode "keylock" has the pairs ctl (Pitch 1 at speed 1, the control) and one per speed s (plain at s against locked at
-- s through Pitch 1/s). For each s it reports
--   mk     the make-up gain in dB the locked copy needs to match the plain copy at s: the plain mean RMS over the locked
--          mean RMS, over the same frames. GAIN is the mean of the two;
--   res    the dB difference of the locked mean RMS plus GAIN from the plain-at-s mean RMS (about 0 when one constant
--          gain fits both speeds);
--   b/m/h  the worst WINDOW_SECONDS-window dB difference, after GAIN, of the locked copy's mean band level against the
--          speed-1 plain copy's (the reference), windows of song time: a frame's song time is its player's TimePosition,
--          and the reference frame it is matched to is the one whose TimePosition is nearest (frames outside the
--          reference's recorded span are skipped).
-- PASS or FAIL per the doc: the lags equal within one frame across the pairs, rms (pitch) or res (keylock) within RMS_DB,
-- bands within BAND_DB. A window with a band mean below FLOOR in either copy is compared at FLOOR.
local DATA_NAME = "KeylockSpikeData"
local MODE_KEYLOCK = "keylock"
local MAX_LAG = 30
local WINDOW_SECONDS = 5
local RMS_DB = 1
local BAND_DB = 2
local FLOOR = 1e-6
local MS = 1000
local DB_PER_DECADE = 20
local BAND_FIELDS = table.freeze({ "bass", "mid", "high" })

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
	return DB_PER_DECADE * math.log10(math.max(num, FLOOR) / math.max(den, FLOOR))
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

-- the largest |dB| over WINDOW_SECONDS windows of song time: tested frame i (song time testSong[i]) against the plain
-- frame whose song time is nearest, tested levels scaled by gain, frames with a known band only
local function worstWindow(
	plain: { number },
	plainSong: { number },
	tested: { number },
	testSong: { number },
	gain: number
): number
	local sums: { [number]: { number } } = {}
	local j = 1
	for i = 1, n do
		local t = testSong[i]
		while j < n and math.abs(plainSong[j + 1] - t) <= math.abs(plainSong[j] - t) do
			j += 1
		end
		if t >= plainSong[1] and t <= plainSong[n] and plain[j] >= 0 and tested[i] >= 0 then
			local window = math.floor(t / WINDOW_SECONDS)
			local w = sums[window] or { 0, 0, 0 }
			w[1] += plain[j]
			w[2] += tested[i] * gain
			w[3] += 1
			sums[window] = w
		end
	end
	local worst = 0
	for _, w in sums do
		worst = math.max(worst, math.abs(dB(w[2] / w[3], w[1] / w[3])))
	end
	return worst
end

local function worstBands(plainIndex: number, testIndex: number, plainPlayer: number, testPlayer: number, gain: number)
	local out = {}
	for _, field in BAND_FIELDS do
		table.insert(
			out,
			worstWindow(
				data.analyzers[plainIndex][field],
				data.song[plainPlayer],
				data.analyzers[testIndex][field],
				data.song[testPlayer],
				gain
			)
		)
	end
	return out
end

local REFERENCE = 1 -- the speed-1 plain analyzer and its player: the bands are compared against it
local meanDt = mean(data.dt, 1, n)
local keylock = data.mode == MODE_KEYLOCK
local lines = { string.format("%s %s frames %d dt %.2fms %s", data.mode, data.key, n, meanDt * MS, data.note) }
-- pair 1 is the control in keylock mode (lag and dropouts only); the other pairs are the tested copies
local firstTested = if keylock then 2 else 1
local lags: { number } = {}
local makeups: { number } = {} -- dB the tested copy needs to match its plain copy
local sumMakeup = 0
for k, pair in data.compares do
	local plain, tested = data.analyzers[pair[1]], data.analyzers[pair[2]]
	lags[k] = bestLag(plain.rms, tested.rms)
	if k >= firstTested then
		makeups[k] = dB(mean(plain.rms, 1, n), mean(tested.rms, 1, n))
		sumMakeup += makeups[k]
	end
end
local gain = 0
if keylock then
	gain = sumMakeup / (#data.compares - firstTested + 1)
	table.insert(lines, string.format("makeup %+.2f dB", gain))
end
local gainRatio = 10 ^ (gain / DB_PER_DECADE)
local pass = true
for k, pair in data.compares do
	local text = string.format("%s lag %df %dms", data.labels[k], lags[k], math.round(lags[k] * meanDt * MS))
	if k >= firstTested then
		local residual = gain - makeups[k] -- the tested minus the plain mean RMS in dB, after the gain
		local b = worstBands(REFERENCE, pair[2], REFERENCE, data.branches[pair[2]].player, gainRatio)
		pass = pass and math.abs(residual) <= RMS_DB and b[1] <= BAND_DB and b[2] <= BAND_DB and b[3] <= BAND_DB
		text ..= string.format(
			" mk %+.2f %s %+.2f b%.1f m%.1f h%.1f",
			makeups[k],
			if keylock then "res" else "rms",
			residual,
			b[1],
			b[2],
			b[3]
		)
	end
	table.insert(lines, text .. string.format(" drop %d", data.dropouts[k]))
end
pass = pass and math.max(table.unpack(lags)) - math.min(table.unpack(lags)) <= 1
table.insert(lines, if pass then "PASS" else "FAIL")
return table.concat(lines, "\n")
