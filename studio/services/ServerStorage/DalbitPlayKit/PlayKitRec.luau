--!strict
-- The PlayKit recorder (brief 70 item 2, tool 7): a bounded sampler a Play-test agent starts in one call and reads back
-- in another, in place of a polling loop it writes each run. A recorder is a Folder under the run folder
-- (PlayKitRun; open the run first with PlayKit.open) holding one StringValue per sample (its JSON), and a spawned
-- thread that takes a sample every PlayKitRecRules.INTERVAL seconds until PlayKitRecRules.MAX_SAMPLES (then it reads
-- Full) or until its Folder leaves the tree, which is how stop and PlayKit.close() end it (the Folder is recorded for
-- undo). Play only; server only. One recorder per id.
-- In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRec).start({ { path = "Workspace.Door", props = { "CFrame" }, attrs = { "Open" } } }, "door")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRec).read("door")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitRec).stop("door")
--   PlayKitRec.start(spec, id?) -> string   starts a recorder at once, never waiting: JSON { status = "started", id, interval,
--                                   max }. spec is a list of { path, attrs?, props? }, path dotted from the DataModel
--                                   (PlayKitRecRules.validateSpec); id defaults to PlayKitRecRules.NAMES.DefaultId. Errors
--                                   on an invalid spec, with no run open, or when the id is already recording (stop it)
--   PlayKitRec.read(id?, opts?) -> string   JSON { id, status, total, first, interval, samples }: status Running or Full,
--                                   total the samples taken, samples the page from opts.offset (samples skipped, 0) of up to
--                                   opts.limit (PlayKitRecRules.page), each { t, v }: t seconds since the start, v the
--                                   values keyed path@attr and path.property (an absent instance or member has no key).
--                                   { id, found = false } for an id not recording. opts.maxChars as the other entries
--   PlayKitRec.stop(id?) -> string          ends the recorder and removes its samples: JSON { id, stopped, total }
-- Test: the rules are tests/playkit_rec_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRec. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRec.luau.

local HttpService = game:GetService("HttpService")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")
local PlayKitRecRules = require("./PlayKitRecRules")
local PlayKitRun = require("./PlayKitRun")
local PlayKitUndo = require("./PlayKitUndo")

export type ReadOptions = { offset: number?, limit: number?, maxChars: number? }

local NAMES = PlayKitRecRules.NAMES

local PlayKitRec = {}

local function folderOf(id: string): Folder?
	local run = PlayKitRun.get()
	local found = if run ~= nil then run:FindFirstChild(NAMES.FolderPrefix .. id) else nil
	if found ~= nil and found:IsA("Folder") then
		return found
	end
	return nil
end

-- the instance at a dotted path from the DataModel, nil when any part is absent
local function resolve(path: string): Instance?
	local node: Instance? = game
	for _, part in PlayKitRecRules.splitPath(path) do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	return node
end

-- an attribute or property's value; nil when the instance or member is absent (a property name is only known at run time)
local function read(path: string, kind: string, name: string): any
	local node = resolve(path)
	if node == nil then
		return nil
	end
	if kind == NAMES.Kind.Attr then
		return node:GetAttribute(name)
	end
	local ok, value = pcall(function()
		local dynamic: any = node
		return dynamic[name]
	end)
	return if ok then value else nil
end

local function sampler(folder: Folder, spec: { PlayKitRecRules.Target })
	local started = os.clock()
	local count = 0
	while true do
		local step = PlayKitRecRules.tick(count, folder.Parent ~= nil)
		if step == NAMES.Tick.Gone then
			return
		elseif step == NAMES.Tick.Full then
			folder:SetAttribute(NAMES.StatusAttr, NAMES.Status.Full)
			return
		end
		count += 1
		local sample = Instance.new("StringValue")
		sample.Name = tostring(count)
		sample.Value = PlayKitJson.encode(
			PlayKitRecRules.shape(os.clock() - started, PlayKitRecRules.values(spec, read)),
			{ maxChars = PlayKitRecRules.SAMPLE_MAX_CHARS }
		)
		sample.Parent = folder
		folder:SetAttribute(NAMES.CountAttr, count)
		task.wait(PlayKitRecRules.INTERVAL)
	end
end

function PlayKitRec.start(spec: { PlayKitRecRules.Target }, id: string?): string
	PlayKitGuard.assertPlay()
	local ok, why = PlayKitRecRules.validateSpec(spec)
	if not ok then
		error("PlayKitRec.start: " .. tostring(why), 2)
	end
	local run = PlayKitRun.get()
	if run == nil then
		error("PlayKitRec.start: no run is open; call PlayKit.open() first", 2)
	end
	local name = if id ~= nil then id else NAMES.DefaultId
	if folderOf(name) ~= nil then
		error("PlayKitRec.start: " .. name .. " is already recording; stop it first", 2)
	end
	local folder = Instance.new("Folder")
	folder.Name = NAMES.FolderPrefix .. name
	folder:SetAttribute(NAMES.CountAttr, 0)
	folder:SetAttribute(NAMES.StatusAttr, NAMES.Status.Running)
	PlayKitUndo.record(PlayKitNames.UndoKind.Destroy, { target = folder })
	folder.Parent = run
	task.spawn(sampler, folder, spec)
	return PlayKitJson.encode({
		status = "started",
		id = name,
		interval = PlayKitRecRules.INTERVAL,
		max = PlayKitRecRules.MAX_SAMPLES,
	})
end

function PlayKitRec.read(id: string?, opts: ReadOptions?): string
	PlayKitGuard.assertPlay()
	local name = if id ~= nil then id else NAMES.DefaultId
	local folder = folderOf(name)
	local maxChars = if opts ~= nil then opts.maxChars else nil
	if folder == nil then
		return PlayKitJson.encode({ id = name, found = false }, { maxChars = maxChars })
	end
	local total = folder:GetAttribute(NAMES.CountAttr)
	local count = if type(total) == "number" then total else 0
	local first, last =
		PlayKitRecRules.page(count, if opts ~= nil then opts.offset else nil, if opts ~= nil then opts.limit else nil)
	local samples = {}
	for index = first, last do
		local stored = folder:FindFirstChild(tostring(index))
		if stored ~= nil and stored:IsA("StringValue") then
			local decoded, value = pcall(HttpService.JSONDecode, HttpService, stored.Value)
			table.insert(samples, if decoded then value else stored.Value)
		end
	end
	return PlayKitJson.encode({
		id = name,
		status = folder:GetAttribute(NAMES.StatusAttr),
		total = count,
		first = first,
		interval = PlayKitRecRules.INTERVAL,
		samples = samples,
	}, { maxChars = maxChars })
end

function PlayKitRec.stop(id: string?): string
	PlayKitGuard.assertPlay()
	local name = if id ~= nil then id else NAMES.DefaultId
	local folder = folderOf(name)
	if folder == nil then
		return PlayKitJson.encode({ id = name, stopped = false })
	end
	local total = folder:GetAttribute(NAMES.CountAttr)
	folder:Destroy()
	return PlayKitJson.encode({ id = name, stopped = true, total = if type(total) == "number" then total else 0 })
end

return table.freeze(PlayKitRec)
