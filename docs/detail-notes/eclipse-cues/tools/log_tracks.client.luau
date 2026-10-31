-- The loudness logger (docs/ops/adding-music.md, "Log it"; the method is cues.md's "How it was measured"). Run in
-- TestPlace during Play with execute_luau, datamodel Client, after log_relay.server.luau. KEYS lists the
-- Kit.Sound.Assets keys to log, all at once in parallel; empty, it logs every track ECLIPSE plays (its
-- Kit.Sound.Playlists list and its Kit.Sound.Party list, from the relay's Eclipse attribute). Each key's
-- asset id and volume come from Kit through the relay's attributes (the analyzer reads the level after the player's
-- Volume, so it must be the track's own).
-- Each track gets an AudioPlayer wired to an AudioAnalyzer and to nothing else: no AudioDeviceOutput, so nothing is
-- heard, yet the analyzer reads the full level (a Volume of 0 would read 0). Every Heartbeat appends a row
-- "t,rms,peak,wall" (TimePosition, RmsLevel, PeakLevel, seconds since the start) to the track's batch, sent through
-- the relay to recv.py as <key>.csv. A track ends when its TimePosition reaches its length (within BIN), falls back
-- after it has advanced (a player can reset it to 0 at the end; that row is not logged) or the player stops after it
-- has advanced. Returns at once; the run takes the longest track's length plus the load. The
-- output (get_console_output) prints each track's IsReady and TimeLength once loaded (cues.md's length), "done <key>
-- ..." as each ends and "ALL DONE" at the end; then stop Play.
local KEYS = {}
local BATCH = 600 -- rows a post: about 5 s at Heartbeat's rate
local LOAD_WAIT = 30 -- seconds to wait for every track to load
local BIN = 0.05 -- seconds: pick.py's bin (its BIN), the analysis' resolution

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
	assert(id and volume, key .. ": not on a list of Kit.Sound.Playlists or Kit.Sound.Party at TestPlace's commit")
	local player = Instance.new("AudioPlayer")
	player.Asset = "rbxassetid://" .. id
	player.Volume = volume
	player.Looping = false
	player.Parent = folder
	local analyzer = Instance.new("AudioAnalyzer")
	analyzer.Parent = folder
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = analyzer
	wire.Parent = folder
	table.insert(logs, { key = key, player = player, analyzer = analyzer, buf = {}, done = false, reached = 0 })
end

local function flush(log)
	if #log.buf > 0 then
		relay:FireServer(log.key .. ".csv", table.concat(log.buf))
		log.buf = {}
	end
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
		relay:FireServer(log.key .. ".csv", "t,rms,peak,wall\n")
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
					table.insert(log.buf, string.format("%.3f,%.4f,%.4f,%.3f\n", t, log.analyzer.RmsLevel,
						log.analyzer.PeakLevel, wall))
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
