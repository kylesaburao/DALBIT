-- The key-lock spike's recorder (docs/detail-notes/61/dj-workflow.md, "The key-lock spike, before the build").
-- Run in TestPlace4 during Play with execute_luau, datamodel Client, once per track: set KEY below to a Kit.Sound.Assets
-- key (a hall track, "DjSmoothHorizon", then a party track, "DjPartyMesmerize"). Returns "started" at once; the run is
-- SETTLE plus RECORD_SECONDS long. Then run keylock_spike_result.client.luau (same datamodel) to read the verdict.
-- It builds nothing in the world and saves nothing. No AudioDeviceOutput, so nothing is heard, yet the analyzers read
-- the full level. All shifters share SHIFTER_WINDOW. MODE picks the run:
--   "keylock" (default) the real use. A reference AudioPlayer at speed 1 feeds a plain analyzer and a Pitch-1 control
--     shifter; then, per SPEEDS entry s, one AudioPlayer at PlaybackSpeed s is fanned out to a plain analyzer (no
--     shifter) and, through an AudioPitchShifter at Pitch 1/s (key lock), a locked analyzer, so the pair can't skew.
--     All players are started on the same frame from TimePosition 0.
--   "pitch" one AudioPlayer at speed 1, a plain analyzer and one shifter per PITCHES entry (a transposition).
-- Every Heartbeat after the settle, until RECORD_SECONDS of the reference player's TimePosition have passed, it
-- appends per analyzer rms, peak and the bass, mid and high band levels to preallocated arrays, plus each player's
-- TimePosition (its song time) and dt.
-- Bands follow docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau: GetSpectrum's n elements are RMS levels
-- evenly spaced from 0 Hz to SPECTRUM_TOP_HZ, element i is read at its centre (i - 0.5) * width, and a band's level is
-- the root of the sum of squares of the bins whose centre lies in [lo, hi). A frame with an empty spectrum leaves the
-- band entries at NO_BANDS (-1: unknown, never 0).
-- Dropouts: a frame where a pair's tested rms is 0 while its plain rms is above 0, counted per pair.
-- Shared state across execute_luau calls: a BindableFunction named DATA_NAME under the local player's PlayerScripts.
-- Its OnInvoke (set here) returns the data table (Roblox copies it per call), and the callback outlives this call; the
-- data stays after the instances are destroyed, and a rerun replaces it. Data layout: see the `data` table below.
local MODE = "keylock"
local KEY = "DjSmoothHorizon"
local DATA_NAME = "KeylockSpikeData"
local MODE_KEYLOCK = "keylock"
local MODE_PITCH = "pitch"
local PITCHES = table.freeze({ 1, 1 / 1.08, 1 / 0.92 })
local SPEEDS = table.freeze({ 1.08, 0.92 })
local SHIFTER_WINDOW = Enum.AudioWindowSize.Medium
local ANALYZER_WINDOW = Enum.AudioWindowSize.Large -- the most bins, so the narrow bass band spans several
local SETTLE = 3 -- seconds of TimePosition played before recording starts
local RECORD_SECONDS = 60
local LOAD_WAIT = 30
local POLL = 0.2
local SPECTRUM_TOP_HZ = 24000
local NO_BANDS = -1
local FRAMES_ALLOC = 60 * 240 -- preallocated frames: RECORD_SECONDS at up to 240 fps
local BANDS = table.freeze({
	table.freeze({ lo = 20, hi = 250 }),
	table.freeze({ lo = 250, hi = 4000 }),
	table.freeze({ lo = 4000, hi = 16000 }),
})
local FIELDS = table.freeze({ "rms", "peak", "bass", "mid", "high" })

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")) :: any
local entry = Kit.Sound.Assets[KEY]
assert(entry ~= nil, "no Kit.Sound.Assets." .. KEY)

assert(MODE == MODE_KEYLOCK or MODE == MODE_PITCH, "keylock_spike_start: unknown MODE " .. tostring(MODE))

local function blank(): { [string]: { number } }
	local a = {}
	for _, field in FIELDS do
		a[field] = table.create(FRAMES_ALLOC, 0)
	end
	return a
end

-- The wiring: one entry per AudioPlayer (its speed), one per analyzer (its player and shifter pitch, nil for none).
-- compares[k] = { plain analyzer, tested analyzer } is what the result compares; labels[k] names it.
local playerSpeeds: { number } = {}
local branches: { { player: number, pitch: number? } } = {}
local compares: { { number } } = {}
local labels: { string } = {}
local function addPair(player: number, pitch: number, label: string, plainIndex: number?)
	local plain = plainIndex
	if plain == nil then
		table.insert(branches, { player = player })
		plain = #branches
	end
	table.insert(branches, { player = player, pitch = pitch })
	table.insert(compares, { plain, #branches })
	table.insert(labels, label)
end
if MODE == MODE_PITCH then
	table.insert(playerSpeeds, 1)
	table.insert(branches, { player = 1 })
	for _, pitch in PITCHES do
		addPair(1, pitch, string.format("p%.3f", pitch), 1)
	end
else
	table.insert(playerSpeeds, 1)
	addPair(1, 1, "ctl", nil)
	for _, speed in SPEEDS do
		table.insert(playerSpeeds, speed)
		addPair(#playerSpeeds, 1 / speed, string.format("s%.3f", speed), nil)
	end
end

-- analyzers[i] reads branches[i]; song[p] is player p's TimePosition per frame
local data = {
	mode = MODE,
	key = KEY,
	frames = 0,
	done = false,
	note = "",
	dt = table.create(FRAMES_ALLOC, 0),
	song = {},
	speeds = playerSpeeds,
	branches = branches,
	compares = compares,
	labels = labels,
	analyzers = {},
	dropouts = table.create(#compares, 0),
	bins = 0,
}
for p = 1, #playerSpeeds do
	data.song[p] = table.create(FRAMES_ALLOC, 0)
end

local scripts = Players.LocalPlayer:WaitForChild("PlayerScripts")
local old = scripts:FindFirstChild(DATA_NAME)
if old ~= nil then
	old:Destroy()
end
local share = Instance.new("BindableFunction")
share.Name = DATA_NAME
share.OnInvoke = function()
	return data
end
share.Parent = scripts

local folder = Instance.new("Folder")
folder.Name = "KeylockSpike"
local players: { AudioPlayer } = {}
for _, speed in playerSpeeds do
	local player = Instance.new("AudioPlayer")
	player.Asset = "rbxassetid://" .. tostring(entry.id)
	player.Volume = entry.volume
	player.Looping = false
	player.PlaybackSpeed = speed
	player.Parent = folder
	table.insert(players, player)
end

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = folder
end

local analyzers: { AudioAnalyzer } = {}
for _, branch in branches do
	local a = Instance.new("AudioAnalyzer")
	a.SpectrumEnabled = true
	a.WindowSize = ANALYZER_WINDOW
	a.Parent = folder
	if branch.pitch ~= nil then
		local shifter = Instance.new("AudioPitchShifter")
		shifter.Pitch = branch.pitch
		shifter.WindowSize = SHIFTER_WINDOW
		shifter.Bypass = false
		shifter.Parent = folder
		wire(players[branch.player], shifter)
		wire(shifter, a)
	else
		wire(players[branch.player], a)
	end
	table.insert(analyzers, a)
	table.insert(data.analyzers, blank())
end
folder.Parent = workspace

local ranges: { { number } } = {}
local function setRanges(n: number)
	local width = SPECTRUM_TOP_HZ / n
	for b, band in BANDS do
		ranges[b] = { math.max(math.ceil(band.lo / width + 0.5), 1), math.min(math.ceil(band.hi / width + 0.5) - 1, n) }
	end
	data.bins = n
end

local function bandLevel(spectrum: { any }, range: { number }): number
	local sum = 0
	for i = range[1], range[2] do
		local v = spectrum[i] :: number
		sum += v * v
	end
	return math.sqrt(sum)
end

local function sample(index: number, frame: number)
	local a = analyzers[index]
	local store = data.analyzers[index]
	store.rms[frame] = a.RmsLevel
	store.peak[frame] = a.PeakLevel
	local spectrum = a:GetSpectrum()
	if #spectrum == 0 then
		for b = 1, #BANDS do
			store[FIELDS[2 + b]][frame] = NO_BANDS
		end
		return
	end
	if #spectrum ~= data.bins then
		setRanges(#spectrum)
	end
	for b = 1, #BANDS do
		store[FIELDS[2 + b]][frame] = bandLevel(spectrum, ranges[b])
	end
end

local function finish(conn: RBXScriptConnection?, note: string)
	if conn ~= nil then
		conn:Disconnect()
	end
	data.note = note
	data.done = true
	folder:Destroy()
end

local function allReady(): boolean
	for _, player in players do
		if not player.IsReady then
			return false
		end
	end
	return true
end

task.spawn(function()
	local waited = 0
	while not allReady() and waited < LOAD_WAIT do
		task.wait(POLL)
		waited += POLL
	end
	if not allReady() then
		warn("keylock_spike_start:", KEY, "not ready within", LOAD_WAIT, "s")
		finish(nil, "not loaded")
		return
	end
	-- no yield between these calls: every player starts on the same frame from 0
	for _, player in players do
		player.TimePosition = 0
		player:Play()
	end
	local ref = players[1]
	while ref.TimePosition < SETTLE and ref.IsPlaying do
		task.wait(POLL)
	end
	local t0 = ref.TimePosition
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt: number)
		local t = ref.TimePosition
		if t - t0 >= RECORD_SECONDS or not ref.IsPlaying or data.frames >= FRAMES_ALLOC then
			finish(conn, if t - t0 >= RECORD_SECONDS then "complete" else "track ended or stopped early")
			return
		end
		local frame = data.frames + 1
		data.frames = frame
		data.dt[frame] = dt
		for p, player in players do
			data.song[p][frame] = player.TimePosition
		end
		for index = 1, #analyzers do
			sample(index, frame)
		end
		for k, pair in compares do
			if data.analyzers[pair[2]].rms[frame] == 0 and data.analyzers[pair[1]].rms[frame] > 0 then
				data.dropouts[k] += 1
			end
		end
	end)
end)
return "started"
