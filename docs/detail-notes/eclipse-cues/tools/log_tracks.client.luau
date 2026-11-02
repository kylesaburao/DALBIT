-- The loudness and band logger (docs/ops/adding-music.md, "Log it"; the method is cues.md's "How it was measured").
-- Run in TestPlace2 during Play with execute_luau, datamodel Client, after log_relay.server.luau has returned
-- "true 200". KEYS lists the Kit.Sound.Assets keys to log, all at once in parallel; empty, it logs every track ECLIPSE
-- plays (its Kit.Sound.Playlists list and its Kit.Sound.Party list, from the relay's Eclipse attribute). Each key's
-- asset id and volume come from Kit through the relay's attributes (the analyzer reads the level after the player's
-- Volume, so it must be the track's own).
-- Each track gets an AudioPlayer wired to an AudioAnalyzer and to nothing else: no AudioDeviceOutput, so nothing is
-- heard, yet the analyzer reads the full level (a Volume of 0 would read 0). The analyzer's spectrum is on, at the
-- largest WindowSize so the bass band spans several bins (GetSpectrum is empty on the server and while the spectrum
-- is off, so this runs on the client). Every Heartbeat appends a row "t,rms,peak,bass,mid,high,wall" (TimePosition,
-- RmsLevel, PeakLevel, the three band levels, seconds since the start) to the track's batch, sent through the relay
-- to recv.py as <key>.csv.
-- Bands: GetSpectrum's elements are RMS levels evenly spaced from 0 Hz to SPECTRUM_TOP_HZ, so with n elements a bin is
-- SPECTRUM_TOP_HZ / n wide and element i (from 1) is read at its centre, (i - 0.5) times the width. A band's level is
-- the root of the sum of the squares of the bins whose centre falls in [lo, hi). The bins are worked out from the
-- array's length when a track's first non-empty spectrum arrives (and again if the length changes), printing "bins
-- <key> <n> width <Hz>" with each band's bin count. A row whose spectrum is empty writes the three band fields empty
-- (unknown, never 0).
-- A track ends when its TimePosition reaches its length (within BIN), falls back after it has advanced (a player can
-- reset it to 0 at the end; that row is not logged) or the player stops after it has advanced. Returns at once; the
-- run takes the longest track's length plus the load. The output (get_console_output) prints each track's IsReady and
-- TimeLength once loaded (cues.md's length), its "bins" line once it plays, "done <key> ..." as each ends and "ALL
-- DONE" at the end; then stop Play.
local KEYS = {}
local BATCH = 600 -- rows a post: about 5 s at Heartbeat's rate
local LOAD_WAIT = 30 -- seconds to wait for every track to load
local BIN = 0.05 -- seconds: pick.py's bin (its BIN), the analysis' resolution
local SPECTRUM_TOP_HZ = 24000 -- the top of GetSpectrum's range, from the AudioAnalyzer reference
local WINDOW = Enum.AudioWindowSize.Large -- the largest window: the most bins, so the narrow bass band has several
-- The bands, in row order: the usual split of dance music into kick and bass, the body (vocals, synths, snares) and
-- the air (hats, cymbals); the high band stops below the top octave, where the tracks carry little but noise.
local BANDS = table.freeze({
	table.freeze({ name = "bass", lo = 20, hi = 250 }),
	table.freeze({ name = "mid", lo = 250, hi = 4000 }),
	table.freeze({ name = "high", lo = 4000, hi = 16000 }),
})
local HEADER = "t,rms,peak,bass,mid,high,wall\n"
local ROW = "%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f\n"
local ROW_NO_BANDS = "%.3f,%.4f,%.4f,,,,%.3f\n" -- an empty spectrum: the band fields stay empty

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local relay = ReplicatedStorage:WaitForChild("CueRelay", 5)
assert(relay, "no CueRelay: run log_relay.server.luau first")
if #KEYS == 0 then
	KEYS = string.split(relay:GetAttribute("Eclipse"), ",")
end

local old = workspace:FindFirstChild("CueLog")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "CueLog"
folder.Parent = workspace
local logs = {}
for _, key in KEYS do
	local id, volume = relay:GetAttribute("Asset_" .. key), relay:GetAttribute("Volume_" .. key)
	assert(id and volume, key .. ": not on a list of Kit.Sound.Playlists or Kit.Sound.Party at TestPlace2's commit")
	local player = Instance.new("AudioPlayer")
	player.Asset = "rbxassetid://" .. id
	player.Volume = volume
	player.Looping = false
	player.Parent = folder
	local analyzer = Instance.new("AudioAnalyzer")
	analyzer.SpectrumEnabled = true
	analyzer.WindowSize = WINDOW
	analyzer.Parent = folder
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = analyzer
	wire.Parent = folder
	table.insert(logs, {
		key = key,
		player = player,
		analyzer = analyzer,
		buf = {},
		done = false,
		reached = 0,
		bins = 0, -- the spectrum length the ranges are for; 0 until the first non-empty spectrum
		ranges = {}, -- per band, { first, last } element indices (last < first when no centre falls in it)
	})
end

local function flush(log)
	if #log.buf > 0 then
		relay:FireServer(log.key .. ".csv", table.concat(log.buf))
		log.buf = {}
	end
end

-- each band's element range for an n-element spectrum, and its "bins" line
local function setRanges(log, n)
	local width = SPECTRUM_TOP_HZ / n
	local counts = {}
	for b, band in BANDS do
		-- element i's centre (i - 0.5) * width lies in [lo, hi) for i in [lo / width + 0.5, hi / width + 0.5)
		local first = math.ceil(band.lo / width + 0.5)
		local last = math.ceil(band.hi / width + 0.5) - 1
		first, last = math.max(first, 1), math.min(last, n)
		log.ranges[b] = { first, last }
		table.insert(counts, string.format("%s %d", band.name, math.max(0, last - first + 1)))
	end
	log.bins = n
	print("bins", log.key, n, "width", width, table.concat(counts, " "))
end

-- the band's level: the root of the sum of the squares of its elements
local function bandLevel(spectrum, range)
	local sum = 0
	for i = range[1], range[2] do
		local v = spectrum[i]
		sum += v * v
	end
	return math.sqrt(sum)
end

local function row(log, t, wall)
	local a = log.analyzer
	local spectrum = a:GetSpectrum()
	local n = #spectrum
	if n == 0 then
		return string.format(ROW_NO_BANDS, t, a.RmsLevel, a.PeakLevel, wall)
	end
	if n ~= log.bins then
		setRanges(log, n)
	end
	local r = log.ranges
	return string.format(
		ROW,
		t,
		a.RmsLevel,
		a.PeakLevel,
		bandLevel(spectrum, r[1]),
		bandLevel(spectrum, r[2]),
		bandLevel(spectrum, r[3]),
		wall
	)
end

task.spawn(function()
	local start = os.clock()
	while os.clock() - start < LOAD_WAIT do
		local ready = true
		for _, log in logs do
			ready = ready and log.player.IsReady
		end
		if ready then
			break
		end
		task.wait(0.2)
	end
	for _, log in logs do
		print("loaded", log.key, log.player.IsReady, "TimeLength", log.player.TimeLength)
		log.length = log.player.TimeLength
		relay:FireServer(log.key .. ".csv", HEADER)
	end
	local wall0 = os.clock()
	for _, log in logs do
		log.player:Play()
	end
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local wall, all = os.clock() - wall0, true
		for _, log in logs do
			if not log.done then
				all = false
				local t = log.player.TimePosition
				local fellBack = t < log.reached - BIN
				if not fellBack then
					log.reached = math.max(log.reached, t)
					table.insert(log.buf, row(log, t, wall))
					if #log.buf >= BATCH then
						flush(log)
					end
				end
				-- the end: within a bin of its length, fallen back, or stopped, after it has advanced
				if fellBack or t >= log.length - BIN or (not log.player.IsPlaying and log.reached > 0) then
					log.done = true
					flush(log)
					print("done", log.key, log.reached, wall)
				end
			end
		end
		if all then
			conn:Disconnect()
			print("ALL DONE")
		end
	end)
end)
return "started"
