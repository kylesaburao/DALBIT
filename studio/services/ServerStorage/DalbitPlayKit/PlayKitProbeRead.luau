--!strict
-- The Probe tool's reads (brief 70 item 2, tool 2): the Roblox glue the server entry (PlayKitProbe) and the client entry
-- (PlayKitProbeClient) share, so both data models read the same way. Each function returns a plain table the entry
-- encodes (PlayKitJson). Paths are dotted from game and walked with FindFirstChild, never WaitForChild: a missing
-- segment returns { missing = "<path to it>" } and never throws. One of the modules stageClient copies to the client.
--   Read.attrs(path) -> table      { path, class, attrs } the instance's attributes
--   Read.prompts(path, opts?) -> table   { path, prompts, total, offset, limit, next? } the ProximityPrompts at and under
--                                  path (each: path, enabled, action, object, max, hold, distance, inRange); distance is
--                                  to the local player's (the first player's on the server) character root
--   Read.music() -> table          { tracks } every playing-zone music player (the tags Kit.Sound.Sync.tag and
--                                  Kit.Sound.PlacedTag): path, zone, track, asset, playing, t1, t2, advancing, the time
--                                  position sampled twice PlayKitProbeNames.Default.MUSIC_GAP seconds apart (one yield)
--   Read.lift(id?, opts?) -> table { cars, total, offset, limit, next? } the lift car states (the Cars folder's
--                                  attributes); id is a car's name or its number
--   Read.cueLog() -> table         { rigs } each tagged show rig (BuildNames.Rig.Tag): path, venue, cue and the signals
--                                  ClubNames.Signal names (drop, beat, swell, burst)
--   Read.kit(path, opts?) -> table { path, value } for a scalar, Vector3 or similar at the dotted path in the published
--                                  Kit (ReplicatedStorage.DalbitShared.Kit); for a table { path, keys, total, ... } its
--                                  sorted keys, paged
-- A missing target: { path, missing }. On the client a missing target under Workspace also carries streamedOut = true
-- while StreamingEnabled is on (it may be streamed out, not absent).
-- Test: the paths, paging and sampling rules are tests/playkit_probe_rules.luau's; this glue has none offline.
-- ModuleScript at ServerStorage.DalbitPlayKit.PlayKitProbeRead. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRead.luau.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PlayKitNames = require("./PlayKitNames")
local PlayKitProbeNames = require("./PlayKitProbeNames")
local PlayKitProbeRules = require("./PlayKitProbeRules")

export type Options = { offset: number?, limit: number?, maxChars: number? }

-- a names or Kit module's table: its entries are read by the keys the owning module defines
type Names = { [string]: any }

local Class = PlayKitProbeNames.Class
local Default = PlayKitProbeNames.Default
local Service = PlayKitProbeNames.Service

local Read = {}

local function instanceChild(node: Instance, name: string): Instance?
	return node:FindFirstChild(name)
end

-- the tool's reply for a path that can't be resolved
local function missingReply(path: string, missing: string?, segments: { string }?): { [string]: any }
	local out: { [string]: any } = { path = path, missing = missing or path }
	local first = if segments ~= nil then segments[1] else nil
	if RunService:IsClient() and first == Service.Workspace and workspace.StreamingEnabled then
		out.streamedOut = true
	end
	return out
end

-- the instance at a dotted path from game, or a reply table when it can't be found
local function find(path: string): (Instance?, { [string]: any }?)
	local segments = PlayKitProbeRules.splitPath(path, Default.GAME_ROOT)
	if segments == nil then
		return nil, { path = path, missing = path }
	end
	local resolved = PlayKitProbeRules.resolve(game :: Instance, segments, instanceChild)
	if resolved.node == nil then
		return nil, missingReply(path, resolved.missing, segments)
	end
	return resolved.node, nil
end

-- the table a names or Kit module at ReplicatedStorage.<source.folder>.<source.module> returns
local function load(source: PlayKitProbeNames.Source): Names
	local storage = game:GetService(Service.ReplicatedStorage)
	local folder = storage:FindFirstChild(source.folder)
	local module = if folder ~= nil then folder:FindFirstChild(source.module) else nil
	if module == nil or not module:IsA("ModuleScript") then
		error("PlayKitProbeRead: " .. source.folder .. "." .. source.module .. " is not in ReplicatedStorage", 3)
	end
	return require(module :: ModuleScript) :: Names
end

local function playerRoot(): BasePart?
	local player = if RunService:IsClient() then Players.LocalPlayer else Players:GetPlayers()[1]
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild(PlayKitNames.Part.Root) else nil
	if root ~= nil and root:IsA(Class.BasePart) then
		return root :: BasePart
	end
	return nil
end

local function pageFields(out: { [string]: any }, page: PlayKitProbeRules.Page<any>, listName: string)
	out[listName] = page.items
	out.total = page.total
	out.offset = page.offset
	out.limit = page.limit
	out.next = page.next
end

function Read.attrs(path: string): { [string]: any }
	local target, reply = find(path)
	if target == nil then
		return assert(reply, "find returns a reply with no instance")
	end
	return { path = path, class = target.ClassName, attrs = target:GetAttributes() }
end

local function promptPosition(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	if parent == nil then
		return nil
	elseif parent:IsA(Class.Attachment) then
		return (parent :: Attachment).WorldPosition
	elseif parent:IsA(Class.BasePart) then
		return (parent :: BasePart).Position
	elseif parent:IsA(Class.Model) then
		return (parent :: Model):GetPivot().Position
	end
	return nil
end

local function promptRow(prompt: ProximityPrompt, root: BasePart?): { [string]: any }
	local at = promptPosition(prompt)
	local distance = if at ~= nil and root ~= nil then (at - root.Position).Magnitude else nil
	return {
		path = prompt:GetFullName(),
		enabled = prompt.Enabled,
		action = prompt.ActionText,
		object = prompt.ObjectText,
		max = prompt.MaxActivationDistance,
		hold = prompt.HoldDuration,
		distance = distance,
		inRange = if distance ~= nil then distance <= prompt.MaxActivationDistance else nil,
	}
end

function Read.prompts(path: string, opts: Options?): { [string]: any }
	local target, reply = find(path)
	if target == nil then
		return assert(reply, "find returns a reply with no instance")
	end
	local found: { ProximityPrompt } = {}
	if target:IsA(Class.ProximityPrompt) then
		table.insert(found, target :: ProximityPrompt)
	end
	for _, item in target:GetDescendants() do
		if item:IsA(Class.ProximityPrompt) then
			table.insert(found, item :: ProximityPrompt)
		end
	end
	local root = playerRoot()
	local rows: { { [string]: any } } = {}
	for _, prompt in found do
		table.insert(rows, promptRow(prompt, root))
	end
	local out: { [string]: any } = { path = path }
	pageFields(
		out,
		PlayKitProbeRules.page(rows, if opts ~= nil then opts.offset else nil, if opts ~= nil then opts.limit else nil),
		"prompts"
	)
	return out
end

-- one music player's state: its time position and whether it plays; an AudioPlayer or a Sound
local function musicState(item: Instance): (boolean, number)
	if item:IsA(Class.AudioPlayer) then
		local player = item :: AudioPlayer
		return player.IsPlaying, player.TimePosition
	end
	local sound = item :: Sound
	return sound.IsPlaying, sound.TimePosition
end

local function musicPlayers(kit: any): { Instance }
	local seen: { [Instance]: boolean } = {}
	local players: { Instance } = {}
	for _, tag in { kit.Sound.Sync.tag, kit.Sound.PlacedTag } do
		for _, item in CollectionService:GetTagged(tag) do
			if not seen[item] and (item:IsA(Class.AudioPlayer) or item:IsA(Class.Sound)) then
				seen[item] = true
				table.insert(players, item)
			end
		end
	end
	return players
end

function Read.music(): { [string]: any }
	local kit = load(PlayKitProbeNames.Source.Kit)
	local names = load(PlayKitProbeNames.Source.Sound)
	local players = musicPlayers(kit)
	local first: { { playing: boolean, at: number } } = {}
	for i, item in players do
		local playing, at = musicState(item)
		first[i] = { playing = playing, at = at }
	end
	task.wait(Default.MUSIC_GAP)
	local tracks: { { [string]: any } } = {}
	for i, item in players do
		local playing, at = musicState(item)
		local before = first[i]
		local asset = if item:IsA(Class.AudioPlayer) then (item :: AudioPlayer).Asset else (item :: Sound).SoundId
		table.insert(tracks, {
			path = item:GetFullName(),
			zone = item:GetAttribute(names.Attr.Zone),
			track = item:GetAttribute(names.Attr.Track),
			asset = asset,
			playing = playing,
			t1 = before.at,
			t2 = at,
			advancing = PlayKitProbeRules.advancing(before.at, at, before.playing, playing),
		})
	end
	table.sort(tracks, function(a, b)
		return a.path < b.path
	end)
	return { tracks = tracks }
end

function Read.lift(id: (string | number)?, opts: Options?): { [string]: any }
	local kit = load(PlayKitProbeNames.Source.Kit)
	local names = load(PlayKitProbeNames.Source.Lifts)
	local source = PlayKitProbeNames.Source.Lifts
	local folder = game:GetService(Service.ReplicatedStorage):FindFirstChild(source.folder)
	local cars = if folder ~= nil then folder:FindFirstChild(names.Inst.Cars) else nil
	if cars == nil then
		return missingReply(source.folder .. "." .. names.Inst.Cars, nil, nil)
	end
	local list: { Instance } = {}
	if id ~= nil then
		local car = cars:FindFirstChild(PlayKitProbeRules.carName(id, kit.Lifts.CarName))
		if car == nil then
			return missingReply(PlayKitProbeRules.carName(id, kit.Lifts.CarName), nil, nil)
		end
		table.insert(list, car)
	else
		list = cars:GetChildren()
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
	end
	local rows: { { [string]: any } } = {}
	for _, car in list do
		table.insert(rows, { id = car.Name, attrs = car:GetAttributes() })
	end
	local out: { [string]: any } = {}
	pageFields(
		out,
		PlayKitProbeRules.page(rows, if opts ~= nil then opts.offset else nil, if opts ~= nil then opts.limit else nil),
		"cars"
	)
	return out
end

function Read.cueLog(): { [string]: any }
	local build = load(PlayKitProbeNames.Source.BuildNames)
	local club = load(PlayKitProbeNames.Source.Club)
	local rigs: { { [string]: any } } = {}
	for _, rig in CollectionService:GetTagged(build.Rig.Tag) do
		table.insert(rigs, {
			path = rig:GetFullName(),
			venue = rig:GetAttribute(build.Rig.Venue),
			cue = rig:GetAttribute(build.Rig.Cue),
			drop = rig:GetAttribute(club.Signal.Drop),
			beat = rig:GetAttribute(club.Signal.Beat),
			swell = rig:GetAttribute(club.Signal.Swell),
			burst = rig:GetAttribute(club.Signal.Burst),
		})
	end
	table.sort(rigs, function(a, b)
		return a.path < b.path
	end)
	return { rigs = rigs }
end

function Read.kit(path: string, opts: Options?): { [string]: any }
	local segments = PlayKitProbeRules.splitPath(path, nil)
	if segments == nil then
		return { path = path, missing = path }
	end
	local kit = load(PlayKitProbeNames.Source.Kit)
	local resolved = PlayKitProbeRules.resolve(kit, segments, PlayKitProbeRules.tableChild)
	if resolved.node == nil then
		return { path = path, missing = resolved.missing }
	end
	local value = resolved.node
	if type(value) ~= "table" then
		return { path = path, value = value }
	end
	local out: { [string]: any } = { path = path }
	local keys = PlayKitProbeRules.keysOf(value)
	pageFields(
		out,
		PlayKitProbeRules.page(keys, if opts ~= nil then opts.offset else nil, if opts ~= nil then opts.limit else nil),
		"keys"
	)
	return out
end

return table.freeze(Read)
