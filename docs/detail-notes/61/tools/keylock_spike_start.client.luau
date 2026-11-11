-- The key-lock spike's recorder (docs/detail-notes/61/dj-workflow.md, "The key-lock spike, before the build").
-- Run in TestPlace4 during Play with execute_luau, datamodel Client, once per track: set KEY below to a Kit.Sound.Assets
-- key (a hall track, "DjSmoothHorizon", then a party track, "DjPartyMesmerize"). Returns "started" at once; the run is
-- SETTLE plus RECORD_SECONDS long. Then run keylock_spike_result.client.luau (same datamodel) to read the verdict.
-- It builds nothing in the world and saves nothing: ONE AudioPlayer (PlaybackSpeed 1; only Pitch varies) is wired to a
-- plain AudioAnalyzer and to one AudioPitchShifter per PITCHES entry, each shifter into its own AudioAnalyzer. No
-- AudioDeviceOutput, so nothing is heard, yet the analyzers read the full level. All shifters share SHIFTER_WINDOW.
-- Every Heartbeat after the settle, for RECORD_SECONDS of the player's TimePosition, it appends per analyzer rms, peak
-- and the bass, mid and high band levels to preallocated arrays, plus the frame's TimePosition and dt.
-- Bands follow docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau: GetSpectrum's n elements are RMS levels
-- evenly spaced from 0 Hz to SPECTRUM_TOP_HZ, element i is read at its centre (i - 0.5) * width, and a band's level is
-- the root of the sum of squares of the bins whose centre lies in [lo, hi). A frame with an empty spectrum leaves the
-- band entries at NO_BANDS (-1: unknown, never 0).
-- Dropouts: a frame where a shifted copy's rms is 0 while the plain copy's is above 0, counted per shifted copy.
-- Shared state across execute_luau calls: a BindableFunction named DATA_NAME under the local player's PlayerScripts.
-- Its OnInvoke (set here) returns the data table (Roblox copies it per call), and the callback outlives this call; the
-- data stays after the instances are destroyed, and a rerun replaces it. Data layout: see the `data` table below.
local KEY = "DjSmoothHorizon"
local DATA_NAME = "KeylockSpikeData"
local PITCHES = table.freeze({ 1, 1 / 1.08, 1 / 0.92 })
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

local function blank(): { [string]: { number } }
	local a = {}
	for _, field in FIELDS do
		a[field] = table.create(FRAMES_ALLOC, 0)
	end
	return a
end

-- index 1 is the plain copy, index 1 + k the copy shifted by pitches[k]
local data = {
	key = KEY,
	pitches = PITCHES,
	frames = 0,
	done = false,
	note = "",
	t = table.create(FRAMES_ALLOC, 0),
	dt = table.create(FRAMES_ALLOC, 0),
	analyzers = { blank(), blank(), blank(), blank() },
	dropouts = { 0, 0, 0 },
	bins = 0,
}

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
local player = Instance.new("AudioPlayer")
player.Asset = "rbxassetid://" .. tostring(entry.id)
player.Volume = entry.volume
player.Looping = false
player.PlaybackSpeed = 1
player.Parent = folder

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = folder
end
local function analyzer(): AudioAnalyzer
	local a = Instance.new("AudioAnalyzer")
	a.SpectrumEnabled = true
	a.WindowSize = ANALYZER_WINDOW
	a.Parent = folder
	return a
end

local analyzers = { analyzer() }
wire(player, analyzers[1])
for _, pitch in PITCHES do
	local shifter = Instance.new("AudioPitchShifter")
	shifter.Pitch = pitch
	shifter.WindowSize = SHIFTER_WINDOW
	shifter.Bypass = false
	shifter.Parent = folder
	local a = analyzer()
	wire(player, shifter)
	wire(shifter, a)
	table.insert(analyzers, a)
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

task.spawn(function()
	local waited = 0
	while not player.IsReady and waited < LOAD_WAIT do
		task.wait(POLL)
		waited += POLL
	end
	if not player.IsReady then
		warn("keylock_spike_start:", KEY, "not ready within", LOAD_WAIT, "s")
		finish(nil, "not loaded")
		return
	end
	player:Play()
	while player.TimePosition < SETTLE and player.IsPlaying do
		task.wait(POLL)
	end
	local t0 = player.TimePosition
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt: number)
		local t = player.TimePosition
		if t - t0 >= RECORD_SECONDS or not player.IsPlaying or data.frames >= FRAMES_ALLOC then
			finish(conn, if t - t0 >= RECORD_SECONDS then "complete" else "track ended or stopped early")
			return
		end
		local frame = data.frames + 1
		data.frames = frame
		data.t[frame] = t - t0
		data.dt[frame] = dt
		for index = 1, #analyzers do
			sample(index, frame)
		end
		local plain = data.analyzers[1].rms[frame]
		for k = 1, #PITCHES do
			if data.analyzers[1 + k].rms[frame] == 0 and plain > 0 then
				data.dropouts[k] += 1
			end
		end
	end)
end)
return "started"
