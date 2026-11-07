--!strict
-- TEMPORARY CLIENT MODULE for one released fresh Play runner. Install as ReplicatedStorage.SmokeReady45Client.
-- Source-only preparation: never run before release. Use smoke_ready_sequence.luau's exact MCP sequence.
-- Real capture is read-only except the explicitly released temporary LOCAL ReduceMotion toggle, restored by cleanup.
-- Isolated cold test clones module sources only; never clones/starts a rig, LocalScript, old PreparedData or warm-up.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local N = table.freeze({
	Club = "DalbitClub",
	Shared = "DalbitShared",
	Sound = "DalbitSound",
	Package = "PreparedNumerics",
	Show = "Show",
	Counter = "SmokeReadyCounters",
	Root = "SmokeReady45Isolated",
	Key = "StadiumBigRoomHouseD",
	Venue = "hanmadang",
})
local function module(parent: Instance, name: string): ModuleScript
	local found = parent:FindFirstChild(name)
	assert(found ~= nil and found:IsA("ModuleScript"), "SmokeReady45: missing module " .. name)
	return found
end
local function folder(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	assert(found ~= nil, "SmokeReady45: missing folder " .. name)
	return found
end
local club, shared = folder(RS, N.Club), folder(RS, N.Shared)
local Kit = require(module(shared, "Kit"))
local BuildNames = require(module(shared, "BuildNames"))
local VenueNames = require(module(club, "VenueNames"))
local VenueShows = require(module(club, "VenueShows"))
local SoundNames = require(module(folder(RS, N.Sound), "SoundNames"))
local SeoulManifest = require(module(club, "SeoulManifest"))
local VenueBeams = require(module(club, "VenueBeams"))
local ShowNames = require(module(folder(club, N.Show), "ShowNames"))
local venue = Kit.ShowVenues[N.Venue]
local plan = require(module(shared, venue.Plan))
local warnings: { string } = {}
local function warning(message: string, detail: string?)
	table.insert(warnings, message .. (if detail ~= nil then ": " .. detail else ""))
end
local beams = VenueBeams.of(venue, warning)
local manifest = VenueBeams.manifest(SeoulManifest.build(plan, Kit), beams, warning)
assert(game:GetService("RunService"):IsClient(), "SmokeReady45: run on Client")
local player = Players.LocalPlayer
local originalComfort = player:GetAttribute(Kit.House.ReduceMotion)
local originalEclipseForce = player:GetAttribute(Kit.ClubLife.Show.ForceScene)
local oldSession: any = nil -- runtime module/session values are intentionally dynamic in this temporary probe.
local isolatedRoot: Instance? = nil
local cancelled = false
local naturalConnection: RBXScriptConnection? = nil
local report: { [string]: any } = { status = "idle", warnings = warnings }
local Probe = {}

function Probe.capture(label: string): { [string]: any }
	local rigs: { Model } = {}
	for _, rig in CS:GetTagged(VenueNames.Tag.Rig) do
		if rig:IsA("Model") and rig:GetAttribute(VenueNames.Attr.Venue) == venue.Id then
			table.insert(rigs, rig)
		end
	end
	local session = VenueShows.of(venue.Id)
	local music: AudioPlayer? = nil
	for _, candidate in CS:GetTagged(Kit.Sound.PlacedTag) do
		if candidate:IsA("AudioPlayer") and candidate:GetAttribute(Kit.Sound.PlacedZoneAttribute) == venue.Zone then
			music = candidate
			break
		end
	end
	local key = if music ~= nil then music:GetAttribute(SoundNames.Attr.Track) else nil
	local track = if session ~= nil and type(key) == "string" then session.trackOf(key) else nil
	local missing: { string } = {}
	local structure, litSpots = 0, 0
	if #rigs == 1 then
		local byName: { [string]: Model } = {}
		for _, child in rigs[1]:GetDescendants() do
			if child:IsA("Model") then
				byName[child.Name] = child
			end
		end
		for _, fixture in manifest.fixtures do
			local model: Model? = byName[fixture.bindingKey]
			local pan = if model ~= nil then model:FindFirstChild(BuildNames.Rig.Pan) else nil
			local tilt = if pan ~= nil then pan:FindFirstChild(BuildNames.Rig.Tilt) else nil
			local lens = if tilt ~= nil then tilt:FindFirstChild(BuildNames.Rig.Lens, true) else nil
			if
				model ~= nil
				and pan ~= nil
				and tilt ~= nil
				and lens ~= nil
				and typeof(pan:GetAttribute(BuildNames.Motion.Pivot)) == "CFrame"
				and typeof(tilt:GetAttribute(BuildNames.Motion.Pivot)) == "CFrame"
			then
				structure += 1
				local spot = lens:FindFirstChildOfClass("SpotLight")
				if spot ~= nil and spot.Enabled then
					litSpots += 1
				end
			else
				table.insert(missing, fixture.bindingKey)
			end
		end
	end
	local value = {
		label = label,
		serverTime = workspace:GetServerTimeNow(),
		rigCount = #rigs,
		fixtureManifest = #manifest.fixtures,
		fixtureStructures = structure,
		litSpots = litSpots,
		intentCount = if track ~= nil then #track.out else 0,
		missingFixtureStructures = missing,
		sessionPresent = session ~= nil,
		sessionChanged = oldSession ~= nil and session ~= nil and oldSession ~= session,
		trackKey = key,
		position = if music ~= nil then music.TimePosition else nil,
		trackPrepared = track ~= nil,
		headsPresent = track ~= nil and track.heads ~= nil,
		roomPresent = track ~= nil and track.room ~= nil,
		reduceMotion = player:GetAttribute(Kit.House.ReduceMotion),
		-- Physical structure is evidence of available bindings, not access to StadiumRig's private bound-head count.
	}
	if session ~= nil and oldSession == nil then
		oldSession = session
	end
	return value
end

-- Arrival is an observation only. If output already exists, report it as warm; never infer a cold arrival speedup.
function Probe.naturalStart(): { [string]: any }
	assert(report.natural == nil, "SmokeReady45: natural observation already started")
	local initial = Probe.capture("natural observation start")
	local natural: { [string]: any } = {
		startedServerTime = workspace:GetServerTimeNow(),
		initiallyReady = initial.intentCount > 0,
		initial = initial,
		label = "first observed output; separate from isolated34 and not a cold-arrival benchmark",
	}
	report.natural = natural
	if natural.initiallyReady then
		natural.firstObservedServerTime = workspace:GetServerTimeNow()
		return natural
	end
	naturalConnection = RunService.Heartbeat:Connect(function()
		local session = VenueShows.of(venue.Id)
		if session == nil then
			return
		end
		for _, music in CS:GetTagged(Kit.Sound.PlacedTag) do
			if music:IsA("AudioPlayer") and music:GetAttribute(Kit.Sound.PlacedZoneAttribute) == venue.Zone then
				local key = music:GetAttribute(SoundNames.Attr.Track)
				local track = if type(key) == "string" then session.trackOf(key) else nil
				if track ~= nil and #track.out > 0 then
					natural.firstObservedServerTime = workspace:GetServerTimeNow()
					natural.firstObservedKey = key
					if naturalConnection ~= nil then
						naturalConnection:Disconnect()
						naturalConnection = nil
					end
					return
				end
			end
		end
	end)
	return natural
end

function Probe.localComfort(value: boolean): { [string]: any }
	-- ONLY after the released smoke brief selects this option; no settings remote/store is called.
	player:SetAttribute(Kit.House.ReduceMotion, value)
	return { localReduceMotion = player:GetAttribute(Kit.House.ReduceMotion), original = originalComfort }
end

-- Optional released ECLIPSE control path, not a stadium UI. The existing RaveRigCones reader owns this attribute.
function Probe.eclipseForce(scene: string?): { [string]: any }
	assert(VenueShows.of(Kit.ShowVenues.eclipse.Id) ~= nil, "SmokeReady45: ECLIPSE session not present")
	if scene ~= nil then
		local known = false
		for _, value in ShowNames.SceneId do
			if value == scene then
				known = true
			end
		end
		assert(known, "SmokeReady45: unknown forced scene")
	end
	player:SetAttribute(Kit.ClubLife.Show.ForceScene, scene)
	return {
		control = Kit.ClubLife.Show.ForceScene,
		value = player:GetAttribute(Kit.ClubLife.Show.ForceScene),
		note = "existing ECLIPSE live attribute input; no stadium UI claim",
	}
end

local function cloneModules(source: Instance, target: Instance)
	for _, child in source:GetChildren() do
		if child:IsA("ModuleScript") then
			child:Clone().Parent = target
		end
	end
end
local function wrapCounter(target: ModuleScript, exportName: string, key: string, counterRequire: string)
	local name = target.Name
	local tail = "return table.freeze(" .. name .. ")"
	local source = target.Source
	local start = string.find(source, tail, 1, true)
	assert(start ~= nil, "SmokeReady45: cannot instrument " .. name)
	local insertion = "\nlocal __counter=require("
		.. counterRequire
		.. ")\nlocal __original="
		.. name
		.. "."
		.. exportName
		.. "\n"
		.. name
		.. "."
		.. exportName
		.. "=function(...) __counter."
		.. key
		.. "+=1; return __original(...) end\n"
	target.Source = string.sub(source, 1, start - 1) .. insertion .. string.sub(source, start)
end
function Probe.isolatedStart(): { [string]: any }
	assert(report.status == "idle", "SmokeReady45: isolated test already started; do not remeasure")
	report.status = "running"
	task.spawn(function()
		local ok, reason = pcall(function()
			local cloneStarted = os.clock()
			local root = Instance.new("Folder")
			root.Name = N.Root
			isolatedRoot = root
			local cc = Instance.new("Folder")
			cc.Name = N.Club
			cc.Parent = root
			local ss = Instance.new("Folder")
			ss.Name = N.Shared
			ss.Parent = root
			cloneModules(club, cc)
			cloneModules(shared, ss)
			local show = Instance.new("Folder")
			show.Name = N.Show
			show.Parent = cc
			cloneModules(folder(club, N.Show), show)
			local package = folder(club, N.Package):Clone()
			package.Parent = cc
			local counter = Instance.new("ModuleScript")
			counter.Name = N.Counter
			counter.Source =
				"--!strict\nlocal counters: {[string]: number} = {familyPrepare=0,cueDataCalls=0,cueCompileCalls=0,transitions=0,room=0,gets=0}; return counters"
			counter.Parent = show
			for _, child in show:GetChildren() do
				if child:IsA("ModuleScript") and string.match(child.Name, "Family$") ~= nil then
					local ending = "return " .. child.Name
					local start = string.find(child.Source, ending, 1, true)
					assert(start ~= nil, "SmokeReady45: family return missing " .. child.Name)
					local before = string.sub(child.Source, 1, start - 1)
					child.Source = before
						.. "\nlocal __c=require(script.Parent."
						.. N.Counter
						.. ")\nlocal __out=table.clone("
						.. child.Name
						.. ")\n"
						.. "local __prepare=__out.prepareData; __out.prepareData=function(...) __c.familyPrepare+=1; return __prepare(...) end\n"
						.. "local __bind=__out.bind; __out.bind=function(...) local p=__bind(...); local b=table.clone(p); local data=p.prepareCue; b.prepareCue=function(...) __c.cueDataCalls+=1; return data(...) end; local f=p.compile; b.compile=function(...) __c.cueCompileCalls+=1; return f(...) end; return table.freeze(b) end\nreturn table.freeze(__out)\n"
				end
			end
			wrapCounter(module(show, "Transitions"), "compile", "transitions", "script.Parent." .. N.Counter)
			wrapCounter(module(show, "RoomShow"), "compile", "room", "script.Parent." .. N.Counter)
			root.Parent = RS
			report.cloneSeconds = os.clock() - cloneStarted
			assert(not cancelled, "SmokeReady45: cancelled before require")
			local requireStarted = os.clock()
			local API = require(module(cc, "VenueShow"))
			local Step = require(module(cc, "VenueStep"))
			local Lists = require(module(cc, "VenueLists"))
			local DataTypes = require(module(cc, "PreparedSceneData"))
			local analyses = require(module(show, "TrackData"))
			local Room = require(module(cc, venue.Room))
			local RaveShow = require(module(cc, "RaveShow"))
			local counters = require(counter)
			report.coldCodeRequireSeconds = os.clock() - requireStarted
			local registryStarted = os.clock()
			local Saved = require(module(cc, "PreparedTracks"))
			local SavedIndex = require(module(folder(cc, N.Package), "Index"))
			report.coldRegistrySeconds = os.clock() - registryStarted
			report.sourceDigest = SavedIndex.SourceDigest
			report.schemaVersion = SavedIndex.SchemaVersion
			report.inputVersion = SavedIndex.InputVersion
			local keys = Lists.keys({ [venue.Id] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, venue.Id)
			table.sort(keys) -- same sorted 34-key Hanmadang scope as the original live warm-up, now explicitly requested.
			assert(
				#keys == 34 and #manifest.fixtures == 168,
				"SmokeReady45: comparison scope is not 34 tracks/168 heads"
			)
			for _, key in keys do
				assert(SavedIndex.supported(venue.Id, key), "SmokeReady45: missing shipped key " .. key)
			end
			report.isolatedKeys = keys
			report.completed = 0
			report.requestedTracks = {}
			local envelopeStarted = os.clock()
			local loadStarted = os.clock()
			local firstData = Saved.get(venue.Id, keys[1]) -- FIRST actual key payload parse is inside this cold clock.
			report.firstColdPayloadSeconds = os.clock() - loadStarted
			report.firstColdPayloadKey = keys[1]
			assert(
				firstData ~= nil and firstData.kind == DataTypes.Kind,
				"SmokeReady45: narrow data missing/incompatible"
			)
			local setupStarted = os.clock()
			local deps = {
				venueId = venue.Id,
				show = venue.Show,
				kit = VenueBeams.kit(Kit, beams),
				manifest = manifest,
				hardTracks = Kit.Sound.Party[venue.Lists.Hard],
				tracks = analyses,
				baselineSource = function()
					return { intensity = 0 }
				end,
				speedScale = 1,
				room = Room.build(plan, Kit, warning),
				trackCues = RaveShow.showCues(venue.Show.Cues, warning),
				warn = warning,
				numerics = function(key: string)
					counters.gets += 1
					return Saved.get(venue.Id, key)
				end,
			}
			local policy = { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }
			local session = API.new(deps)
			report.sessionSetupSeconds = os.clock() - setupStarted
			local seconds: { number } = {}
			local sum = 0
			for ordinal, key in keys do
				assert(not cancelled, "SmokeReady45: isolated all34 cancelled")
				local analysis = analyses[key]
				assert(analysis ~= nil, "SmokeReady45: requested key has no registered analysis")
				assert(session.trackOf(key) == nil, "SmokeReady45: requested key was already prepared")
				local before = counters.familyPrepare
				local started = os.clock()
				assert(session.prepare(key, analysis.duration, policy), "SmokeReady45: prepare failed " .. key)
				local elapsed = os.clock() - started
				local track = session.trackOf(key)
				assert(
					track ~= nil and track.heads ~= nil and track.room ~= nil,
					"SmokeReady45: incomplete requested track " .. key
				)
				seconds[ordinal] = elapsed
				sum += elapsed
				report.requestedTracks[ordinal] = {
					key = key,
					seconds = elapsed,
					familyPrepareDelta = counters.familyPrepare - before,
					familyPrepareCount = counters.familyPrepare,
				}
				report.completed = ordinal
				if key == N.Key then
					report.requestedPrepareSeconds = elapsed
				end
				assert(counters.familyPrepare == 0, "SmokeReady45: expensive family preparation ran for " .. key)
				if ordinal < #keys then
					task.wait()
				end -- yields BETWEEN explicit requests, never inside a timing interval.
			end
			report.all34EnvelopeSeconds = os.clock() - envelopeStarted
			table.sort(seconds)
			report.all34 = {
				count = #keys,
				prepareSumSeconds = sum,
				minSeconds = seconds[1],
				medianSeconds = (seconds[#seconds / 2] + seconds[#seconds / 2 + 1]) / 2,
				maxSeconds = seconds[#seconds],
				firstPayloadPlusPrepareSeconds = report.firstColdPayloadSeconds + sum,
				afterExplicitRequests = table.clone(counters),
				scope = "artificial explicit34; production prepares only requested current track; not natural arrival",
			}
			local data = Saved.get(venue.Id, N.Key) -- already decoded/prepared by the ordered34; outside cold timing.
			assert(data ~= nil, "SmokeReady45: requested diagnostic KEY absent")
			-- The released VenueStep fix must admit BOTH unprepared current and next keys before session.frame runs.
			local stub = {
				trackOf = function()
					return nil
				end,
			}
			local gate = Step.new(stub, analyses, policy)
			Step.begin(gate, keys[1], 0, analyses[keys[1]].duration, true, nil)
			assert(
				gate.input.trackKey == keys[1],
				"SmokeReady45: current-key gate still masks an unprepared logged key"
			)
			Step.begin(gate, keys[2], 0, analyses[keys[2]].duration, true, nil)
			assert(gate.input.trackKey == keys[2], "SmokeReady45: next-key gate still masks an unprepared logged key")
			report.venueStepUnpreparedInputGates = { current = keys[1], next = keys[2], passed = true }
			local function sample(calm: boolean, forced: string?): { [string]: any }
				local frame = session.step({
					trackKey = N.Key,
					songTime = data.duration / 2,
					duration = data.duration,
					comfort = {
						flashMaxRate = if calm then venue.Show.Flash.CalmRate else policy.flashMaxRate,
						reduceMotion = calm,
					},
					jumped = true,
					scene = forced,
				})
				return { calm = calm, forced = forced, headCount = frame.headCount, roomPresent = frame.room ~= nil }
			end
			report.full = sample(false, nil)
			report.calm = sample(true, nil)
			-- API coverage only: the stadium's VenueRigSession deliberately sends no forced scene/UI command.
			report.forcedAPI = sample(false, ShowNames.SceneId.Convergence)
			report.afterForcedAPI = table.clone(counters)
			local second = API.new(deps)
			local started = os.clock()
			assert(second.prepare(N.Key, data.duration, policy), "SmokeReady45: re-entry prepare failed")
			report.freshSessionPrepareSeconds = os.clock() - started
			report.afterReentry = table.clone(counters)
			assert(counters.familyPrepare == 0, "SmokeReady45: saved input still called expensive family preparation")
			report.status = "done"
		end)
		if not ok then
			report.status = "error"
			report.error = tostring(reason)
		end
	end)
	return { status = report.status, measurement = "isolated cloned-module path; not natural arrival" }
end
function Probe.result(): { [string]: any }
	return report
end
function Probe.cleanup(): { [string]: any }
	cancelled = true
	if naturalConnection ~= nil then
		naturalConnection:Disconnect()
		naturalConnection = nil
	end
	player:SetAttribute(Kit.House.ReduceMotion, originalComfort)
	player:SetAttribute(Kit.ClubLife.Show.ForceScene, originalEclipseForce)
	if isolatedRoot ~= nil then
		isolatedRoot:Destroy()
		isolatedRoot = nil
	end
	return { cleaned = true, localPreferenceRestored = player:GetAttribute(Kit.House.ReduceMotion) == originalComfort }
end
export type API = typeof(Probe)
return table.freeze(Probe)
