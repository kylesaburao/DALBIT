-- The loudness and band logger (docs/ops/adding-music.md, "Log it"; the method is cues.md's "How it was measured").
-- Run in TestPlace2 during Play with execute_luau, datamodel Client, after log_relay.server.luau has returned
-- "true 200". KEYS lists the Kit.Sound.Assets keys to log (one key re-logs that track on its own). Empty, it logs every
-- show venue's track (ECLIPSE's Kit.Sound.Playlists and Kit.Sound.Party lists first, then each other venue's club and
-- hard sets, each key once, from the relay's Listed attribute: VenueLists' order) that has no analysis yet in Show/TrackData (ReplicatedStorage.DalbitClub.Show.TrackData at TestPlace2's commit); when
-- every one has data it logs nothing and prints "nothing to log".
-- Each key's asset id and volume come from Kit through the relay's attributes (the analyzer reads the level after the
-- player's Volume, so it must be the track's own); every key is checked before the first track plays.
-- The tracks run in groups of GROUP_SIZE, in KEYS order, three at a time and never more, however many are listed, the
-- last group with the rest (the user, 2026-11-02: ten at once overloaded Studio and lost posts). A group's tracks play
-- together; the next group starts only after every track of this one has ended, the relay has answered every batch of
-- its rows, and its instances are destroyed, so at most GROUP_SIZE AudioPlayers, AudioAnalyzers and Wires exist at a
-- time.
-- Each track gets an AudioPlayer wired to an AudioAnalyzer and to nothing else: no AudioDeviceOutput, so nothing is
-- heard, yet the analyzer reads the full level (a Volume of 0 would read 0). The analyzer's spectrum is on, at the
-- largest WindowSize so the bass band spans several bins (GetSpectrum is empty on the server and while the spectrum
-- is off, so this runs on the client). Every Heartbeat appends a row "t,rms,peak,bass,mid,high,wall" (TimePosition,
-- RmsLevel, PeakLevel, the three band levels, seconds since its group started playing) to the track's buffer.
-- Posting: a track's file starts with the header (batch 0); its rows follow in numbered batches of about BATCH rows,
-- at least POST_GAP apart across the logger, through the relay to recv.py as <key>.csv. The relay posts one at a time
-- with a bounded retry and answers each batch (file name, number, ok). A batch that failed after every retry prints
-- "lost <key> <seq>"; one with no answer within ACK_IDLE of the relay's last answer prints "lost <key> <seq>
-- unanswered". Both count in the track's done line. A track with a lost batch (its log has gaps) is re-logged on its own
-- after every group has run, up to RELOG_TRIES times, its file started afresh (recv.py starts a file again at its
-- batch 0); a track still with gaps after them prints "gaps <key> <lost>".
-- Bands: GetSpectrum's elements are RMS levels evenly spaced from 0 Hz to SPECTRUM_TOP_HZ, so with n elements a bin is
-- SPECTRUM_TOP_HZ / n wide and element i (from 1) is read at its centre, (i - 0.5) times the width. A band's level is
-- the root of the sum of the squares of the bins whose centre falls in [lo, hi). The bins are worked out from the
-- array's length when a track's first non-empty spectrum arrives (and again if the length changes), printing "bins
-- <key> <n> width <Hz>" with each band's bin count. A row whose spectrum is empty writes the three band fields empty
-- (unknown, never 0).
-- A track ends when its TimePosition reaches its length (within BIN), falls back after it has advanced (a player can
-- reset it to 0 at the end; that row is not logged) or the player stops after it has advanced. A track not ready
-- within LOAD_WAIT warns and is skipped. Returns "started" at once; the run takes the sum of each group's longest
-- track plus the loads and any re-logs. The output (get_console_output) prints per track "loaded <key> true TimeLength
-- <s>" (cues.md's length), its "bins" line once it plays and "done <key> <reached> <wall> lost <n>" once its group's
-- batches are answered. Last it posts the summary DONE_FILE, one "<key> <lost>" line per track it logged with its last
-- run's lost batches (-1 for a track that never loaded), which ends the Rust registersongs tool's wait, and prints "ALL DONE"
-- once the relay has answered it. Stop Play only after "ALL DONE": stopping earlier drops the relay's queued batches.
local KEYS = {}
local GROUP_SIZE = 3 -- tracks sampled at once (the user, 2026-11-02): ten at once overloaded Studio
local RELOG_TRIES = 2 -- re-logs of a track with gaps, each on its own (the user, 2026-11-02: retries, no overload)
local BATCH = 180 -- rows a post: about 3 s at Heartbeat's rate, so each post is small
local POST_GAP = 0.5 -- seconds: the least time between two posts from this logger, so the relay's queue stays short
local LOAD_WAIT = 30 -- seconds to wait for a group's tracks to load
-- seconds without an answer from the relay before a group's unanswered batches count as lost: a refused post fails at
-- once, so this covers the relay's retry gaps many times over; a request that hangs to HttpService's own timeout on
-- every try can outlast it, and then a batch that still lands is counted lost
local ACK_IDLE = 120
local POLL = 0.2 -- seconds between checks while waiting for a load, a group's end or the relay's answers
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
-- the relay's names (log_relay.server.luau)
local RELAY_NAME = "CueRelay"
local LISTED_ATTRIBUTE = "Listed"
local ASSET_PREFIX = "Asset_"
local VOLUME_PREFIX = "Volume_"
local FILE_SUFFIX = ".csv" -- recv.py writes each post to the file its URL names
local DONE_FILE = "ALL-DONE.txt" -- the run's summary, the Rust registersongs tool's done file
local NOT_LOADED = -1 -- the summary's lost count for a track that never loaded
local FOLDER_NAME = "CueLog"
-- Show/TrackData's place in ReplicatedStorage (its header), for the default keys
local TRACK_DATA_PATH = table.freeze({ "DalbitClub", "Show", "TrackData" })
local FIND_WAIT = 5 -- seconds to wait for each step of TRACK_DATA_PATH

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local relay = ReplicatedStorage:WaitForChild(RELAY_NAME, 5) :: RemoteEvent
assert(relay ~= nil, "no CueRelay: run log_relay.server.luau first")
-- the show venues' keys that have no analysis in Show/TrackData
local function unlogged(): { string }
	local at: Instance? = ReplicatedStorage
	for _, name in TRACK_DATA_PATH do
		at = if at ~= nil then at:WaitForChild(name, FIND_WAIT) else nil
	end
	assert(
		at ~= nil and at:IsA("ModuleScript"),
		"no " .. table.concat(TRACK_DATA_PATH, ".") .. " in ReplicatedStorage: set KEYS or sync TestPlace2"
	)
	local data = require(at) :: { [string]: unknown }
	local keys = {}
	for _, key in string.split(relay:GetAttribute(LISTED_ATTRIBUTE) :: string, ",") do
		if data[key] == nil then
			table.insert(keys, key)
		end
	end
	return keys
end

if #KEYS == 0 then
	KEYS = unlogged()
	print("keys without data", #KEYS, table.concat(KEYS, " "))
	if #KEYS == 0 then
		print("nothing to log")
		return "nothing to log"
	end
end
for _, key in KEYS do
	local id, volume = relay:GetAttribute(ASSET_PREFIX .. key), relay:GetAttribute(VOLUME_PREFIX .. key)
	assert(
		id ~= nil and volume ~= nil,
		key .. ": not on a list of Kit.Sound.Playlists or Kit.Sound.Party at TestPlace2's commit"
	)
end

local old = workspace:FindFirstChild(FOLDER_NAME)
if old ~= nil then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = FOLDER_NAME
folder.Parent = workspace

local lastPost = -math.huge -- os.clock() of this logger's last post, for POST_GAP

local function send(log, body: string)
	relay:FireServer(log.file, body, log.sent)
	log.pending[log.sent] = true
	log.sent += 1
	lastPost = os.clock()
end

-- posts the track's buffered rows as one batch, if there are any and POST_GAP has passed since the last post
local function flush(log)
	if #log.buf > 0 and os.clock() - lastPost >= POST_GAP then
		send(log, table.concat(log.buf))
		log.buf = {}
	end
end

-- each band's element range for an n-element spectrum, and its "bins" line
local function setRanges(log, n: number)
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
local function bandLevel(spectrum: { number }, range: { number }): number
	local sum = 0
	for i = range[1], range[2] do
		local v = spectrum[i]
		sum += v * v
	end
	return math.sqrt(sum)
end

local function row(log, t: number, wall: number): string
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

-- one track's AudioPlayer, AudioAnalyzer and Wire, and its log state
local function makeLog(key: string)
	local player = Instance.new("AudioPlayer")
	player.Asset = "rbxassetid://" .. tostring(relay:GetAttribute(ASSET_PREFIX .. key))
	player.Volume = relay:GetAttribute(VOLUME_PREFIX .. key) :: number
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
	return {
		key = key,
		file = key .. FILE_SUFFIX,
		player = player,
		analyzer = analyzer,
		wire = wire,
		buf = {},
		done = false,
		reached = 0,
		length = 0,
		wall = 0,
		sent = 0, -- the next batch's number; batch 0 is the header
		pending = {}, -- batch number -> true until the relay answers it
		lost = 0,
		bins = 0, -- the spectrum length the ranges are for; 0 until the first non-empty spectrum
		ranges = {}, -- per band, { first, last } element indices (last < first when no centre falls in it)
		conn = nil :: RBXScriptConnection?,
	}
end

local function disconnect(log)
	if log.conn ~= nil then
		log.conn:Disconnect()
		log.conn = nil
	end
end

local function destroyLog(log)
	disconnect(log)
	log.wire:Destroy()
	log.analyzer:Destroy()
	log.player:Destroy()
end

-- waits until every track of the group is ready or LOAD_WAIT passes; returns the ready ones, warning about and
-- destroying the rest
local function loadGroup(group)
	local start = os.clock()
	while os.clock() - start < LOAD_WAIT do
		local ready = true
		for _, log in group do
			ready = ready and log.player.IsReady
		end
		if ready then
			break
		end
		task.wait(POLL)
	end
	local loaded = {}
	for _, log in group do
		if log.player.IsReady then
			print("loaded", log.key, true, "TimeLength", log.player.TimeLength)
			log.length = log.player.TimeLength
			table.insert(loaded, log)
		else
			warn("log_tracks:", log.key, "not ready within LOAD_WAIT", LOAD_WAIT, "s; skipped")
			destroyLog(log)
		end
	end
	return loaded
end

-- one Heartbeat step of a playing track; its connection is dropped once it ends
local function step(log, wall: number)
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
		log.wall = wall
		disconnect(log)
	end
end

-- true once every track of the group has ended and posted its last rows (each when POST_GAP allows)
local function groupEnded(group): boolean
	local all = true
	for _, log in group do
		if log.done then
			flush(log)
		end
		if not log.done or #log.buf > 0 then
			all = false
		end
	end
	return all
end

local function anyPending(group): boolean
	for _, log in group do
		if next(log.pending) ~= nil then
			return true
		end
	end
	return false
end

-- waits for the relay's answers to every batch of the group; a batch with no answer within ACK_IDLE of the last
-- answer counts as lost
local function awaitAnswers(group, lastAnswer: { at: number })
	while anyPending(group) and os.clock() - lastAnswer.at < ACK_IDLE do
		task.wait(POLL)
	end
	for _, log in group do
		for seq in log.pending do
			print("lost", log.key, seq, "unanswered")
			log.lost += 1
		end
		log.pending = {}
	end
end

-- logs one group's tracks together, then waits for the relay's answers and destroys their instances; sets each
-- key's lost batches in lost (NOT_LOADED for one that didn't load)
local function runGroup(keys: { string }, lost: { [string]: number })
	local group = {}
	for _, key in keys do
		table.insert(group, makeLog(key))
		lost[key] = NOT_LOADED
	end
	group = loadGroup(group)
	if #group == 0 then
		return
	end
	local byFile = {}
	for _, log in group do
		byFile[log.file] = log
	end
	local lastAnswer = { at = os.clock() }
	local answers = relay.OnClientEvent:Connect(function(file, seq, ok)
		local log = byFile[file]
		if log == nil or log.pending[seq] == nil then
			return
		end
		log.pending[seq] = nil
		lastAnswer.at = os.clock()
		if not ok then
			print("lost", log.key, seq)
			log.lost += 1
		end
	end)
	for _, log in group do
		send(log, HEADER)
	end
	local wall0 = os.clock()
	for _, log in group do
		log.player:Play()
		log.conn = RunService.Heartbeat:Connect(function()
			step(log, os.clock() - wall0)
		end)
	end
	while not groupEnded(group) do
		task.wait(POLL)
	end
	lastAnswer.at = os.clock()
	awaitAnswers(group, lastAnswer)
	answers:Disconnect()
	for _, log in group do
		print("done", log.key, log.reached, log.wall, "lost", log.lost)
		lost[log.key] = log.lost
		destroyLog(log)
	end
end

-- posts the summary DONE_FILE and waits for the relay's answer (or ACK_IDLE)
local function postSummary(lost: { [string]: number })
	local lines = {}
	for _, key in KEYS do
		table.insert(lines, string.format("%s %d\n", key, lost[key]))
	end
	local answered = false
	local answer = relay.OnClientEvent:Connect(function(file)
		if file == DONE_FILE then
			answered = true
		end
	end)
	relay:FireServer(DONE_FILE, table.concat(lines), 0)
	local start = os.clock()
	while not answered and os.clock() - start < ACK_IDLE do
		task.wait(POLL)
	end
	answer:Disconnect()
	if not answered then
		warn("log_tracks: the relay didn't answer the summary", DONE_FILE, "within ACK_IDLE", ACK_IDLE, "s")
	end
end

task.spawn(function()
	local lost: { [string]: number } = {}
	for first = 1, #KEYS, GROUP_SIZE do
		runGroup(table.move(KEYS, first, math.min(first + GROUP_SIZE - 1, #KEYS), 1, {}), lost)
	end
	-- each track with gaps again, on its own
	for _, key in KEYS do
		local tries = 0
		while lost[key] > 0 and tries < RELOG_TRIES do
			tries += 1
			print("relog", key, "try", tries, "of", RELOG_TRIES)
			runGroup({ key }, lost)
		end
		if lost[key] > 0 then
			print("gaps", key, lost[key])
		end
	end
	folder:Destroy()
	postSummary(lost)
	print("ALL DONE")
end)
return "started"
