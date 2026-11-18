--!strict
-- The PlayKit's audio level check (brief 70 item 2; docs/ops/gates.md "Audio checks in Play mode"): an AudioListener on
-- the camera wired to an AudioAnalyzer, whose RmsLevel is averaged over a window, and optionally a second analyzer wired
-- off a track's own AudioPlayer to normalise by its level (listener over source). The pair is made on the client,
-- sampled by a detached task and destroyed when the window ends, so no call waits and nothing stays in the place. Client
-- data model, Play only, after PlayKit.stageClient. In the Client data model:
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitAudio).level()
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitAudio).read()
--   PlayKitAudio.level(path?, seconds?) -> string   starts sampling and returns at once: JSON { status = "started",
--                                  seconds, normalised }, or { status = "busy" } while a window runs. `path` is the full
--                                  name of the track's AudioPlayer ("Workspace.<...>", from game) to normalise by, nil
--                                  for the listener's level alone; seconds is the window (PlayKitAudioRules.window)
--   PlayKitAudio.read(opts?) -> string   JSON { status, seconds, samples, mean, peak, sourceMean?, ratio?, message? }:
--                                  status is "none" before a start, then running, done or failed; mean is the listener's
--                                  RmsLevel averaged over the window, ratio the listener's mean over the source's. A
--                                  listener hears only what the place's emitters and Sounds put in range of the camera,
--                                  so the player stands where the sound is first
-- The state is attributes on the staged folder (PlayKitStaged), local to the client. Side effects: the listener,
-- analyzer(s) and wires, local instances destroyed at the end of the window. The listener hears the default interaction
-- group, as the place's own sounds do. To hear one sound alone, set the other players' Volume to 0 on the client first
-- (gates.md).
-- Test: the window and the summary are tests/playkit_audio_rules.luau's; this glue is proved by a Play run. ModuleScript
-- at ServerStorage.DalbitPlayKit.PlayKitAudio (staged to PlayerGui.DalbitPlayKitClient). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitAudio.luau.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlayKitAudioRules = require("./PlayKitAudioRules")
local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitStaged = require("./PlayKitStaged")

export type Options = { maxChars: number? }

local NAMES = table.freeze({
	Attr = table.freeze({
		Status = "AudioStatus",
		Seconds = "AudioSeconds",
		Samples = "AudioSamples",
		Mean = "AudioMean",
		Peak = "AudioPeak",
		SourceMean = "AudioSourceMean",
		Ratio = "AudioRatio",
		Message = "AudioMessage",
	}),
	Status = table.freeze({ None = "none", Running = "running", Done = "done", Failed = "failed" }),
	-- the path's separator, Roblox's own
	PathSeparator = ".",
})
local Attr = NAMES.Attr
local Status = NAMES.Status

-- the attributes a window's result sets, cleared when the next window starts
local RESULT_ATTRS: { string } = { Attr.Samples, Attr.Mean, Attr.Peak, Attr.SourceMean, Attr.Ratio, Attr.Message }

local PlayKitAudio = {}
PlayKitAudio.NAMES = NAMES

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

local function resolve(path: string): Instance
	local node: Instance = game
	for _, name in string.split(path, NAMES.PathSeparator) do
		local child = node:FindFirstChild(name)
		if child == nil then
			error("PlayKitAudio: " .. path .. " has no " .. name .. " under " .. node:GetFullName(), 3)
		end
		node = child
	end
	return node
end

-- an analyzer under `parent`, wired from `source`
local function analyze(source: Instance, parent: Instance): AudioAnalyzer
	local analyzer = Instance.new("AudioAnalyzer")
	analyzer.Parent = parent
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = analyzer
	wire.Parent = parent
	return analyzer
end

local function sampleWindow(
	folder: Instance,
	holder: Instance,
	listener: AudioAnalyzer,
	source: AudioAnalyzer?,
	seconds: number
)
	local heard: { number } = {}
	local own: { number }? = if source ~= nil then {} else nil
	local from = os.clock()
	while os.clock() - from < seconds do
		table.insert(heard, listener.RmsLevel)
		if source ~= nil and own ~= nil then
			table.insert(own, source.RmsLevel)
		end
		RunService.Heartbeat:Wait()
	end
	local summary = PlayKitAudioRules.summarise(heard, own)
	folder:SetAttribute(Attr.Samples, summary.samples)
	folder:SetAttribute(Attr.Mean, summary.mean)
	folder:SetAttribute(Attr.Peak, summary.peak)
	folder:SetAttribute(Attr.SourceMean, summary.sourceMean)
	folder:SetAttribute(Attr.Ratio, summary.ratio)
	holder:Destroy()
end

function PlayKitAudio.level(path: string?, seconds: number?): string
	PlayKitGuard.assertPlay()
	local folder = PlayKitStaged.of(script)
	if folder:GetAttribute(Attr.Status) == Status.Running then
		return reply({ status = "busy" }, nil)
	end
	local camera = Workspace.CurrentCamera
	if camera == nil then
		error("PlayKitAudio.level: the workspace has no camera", 2)
	end
	local track = if path ~= nil then resolve(path) else nil
	if track ~= nil and not track:IsA("AudioPlayer") then
		error("PlayKitAudio.level: " .. track:GetFullName() .. " is a " .. track.ClassName .. ", not an AudioPlayer", 2)
	end
	local window = PlayKitAudioRules.window(seconds)
	local holder = Instance.new("Folder")
	local listener = Instance.new("AudioListener")
	listener.Parent = holder
	local heard = analyze(listener, holder)
	local own = if track ~= nil then analyze(track, holder) else nil
	holder.Parent = camera
	for _, attr in RESULT_ATTRS do
		folder:SetAttribute(attr, nil)
	end
	folder:SetAttribute(Attr.Status, Status.Running)
	folder:SetAttribute(Attr.Seconds, window)
	task.spawn(function()
		local ok, err = pcall(function()
			sampleWindow(folder, holder, heard, own, window)
		end)
		pcall(function()
			holder:Destroy()
		end)
		folder:SetAttribute(Attr.Status, if ok then Status.Done else Status.Failed)
		if not ok then
			folder:SetAttribute(Attr.Message, tostring(err))
		end
	end)
	return reply({ status = Status.Running, seconds = window, normalised = track ~= nil }, nil)
end

function PlayKitAudio.read(opts: Options?): string
	PlayKitGuard.assertPlay()
	local folder = PlayKitStaged.of(script)
	local status = folder:GetAttribute(Attr.Status)
	return reply({
		status = if status ~= nil then status else Status.None,
		seconds = folder:GetAttribute(Attr.Seconds),
		samples = folder:GetAttribute(Attr.Samples),
		mean = folder:GetAttribute(Attr.Mean),
		peak = folder:GetAttribute(Attr.Peak),
		sourceMean = folder:GetAttribute(Attr.SourceMean),
		ratio = folder:GetAttribute(Attr.Ratio),
		message = folder:GetAttribute(Attr.Message),
	}, opts)
end

return table.freeze(PlayKitAudio)
