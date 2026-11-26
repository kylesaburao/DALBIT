--!strict
-- StadiumStrips (studio/club/client/StadiumStrips.luau) and RigWatch (studio/club/client/RigWatch.luau) under instance
-- streaming (brief 85 fix round, cause e): a fake DataModel that streams a rig's LED runs and bars in late and out and in
-- again, in Roblox's two signal modes (Immediate, and Deferred: a handler hears only what fired after it connected). It
-- checks, for the tagged runs (VenueNames.Tag.Fixture) inside the rig model, as Hanmadang's LedStrip runs stand, and the
-- bars' lenses the rig's RigWatch finds:
--   a run present at new binds every sampled part on its wall's column, and a run of another venue binds nothing;
--   a session started by the rig's own arrival, in the same Deferred batch as its runs, binds them (GetTagged at new);
--   runs and bars streamed in after new bind, whether a run arrives whole or empty with its parts after it;
--   a run streamed out drops its parts, puts each back at its built Transparency, and no write reaches it while out;
--   the same instances streamed back in bind again, and new instances in their place bind with no old part held;
--   the bars' lenses streaming out drop and back in bind.
-- Each check names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_strips_stream.luau studio/club/client/StadiumStrips.luau studio/club/client/RigWatch.luau
-- The runner passes StadiumStrips' and RigWatch's sources in as `...`; both run under this test's fake globals (game's
-- CollectionService and the instances), with ClubRigLed a stand-in whose show writes each held panel once. It prints one
-- line per check and the totals; it exits with an error when a check fails.
local stripsSource, watchSource = ...
local BuildNames = require("../../services/ReplicatedStorage/DalbitShared/BuildNames")
local ClubWarn = require("../client/ClubWarn")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local StadiumRigNames = require("../client/StadiumRigNames")
local StepTint = require("../client/StepTint")
local UndersideMap = require("../client/UndersideMap")
local VenueLevel = require("../client/VenueLevel")
local VenueNames = require("../client/VenueNames")

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- the fake instances are as dynamic as the Roblox API the modules read
type Fake = any

local VENUE = "stadium"
local OTHER_VENUE = "elsewhere"
local TAG = VenueNames.Tag.Fixture
local ATTR_VENUE = VenueNames.Attr.Venue
local LENS = BuildNames.Rig.Lens
local BUILT_T = 0.25 -- every fake part's built Transparency
local WRITTEN_T = 0.5 -- the stand-in show's write

-- the fake world: its root, the signal mode, the Deferred queue and the writes that reached a part out of the world
-- (restoring: a drop's own hand-back of a part leaving, which writes it as it goes; data: each fake's record)
local world = {
	deferred = false,
	queue = {} :: { () -> () },
	strayWrites = 0,
	restoring = false,
	root = nil :: Fake,
	data = {} :: { [Fake]: Fake },
}

-- a signal: Immediate runs its handlers at once; Deferred queues the handlers connected now, for flush
local function signal(): Fake
	local conns: { Fake } = {}
	local sig: Fake = {}
	function sig.Connect(_: Fake, fn: (...any) -> ()): Fake
		local conn: Fake = { fn = fn, live = true }
		function conn.Disconnect(c: Fake)
			c.live = false
		end
		table.insert(conns, conn)
		return conn
	end
	function sig.fire(...: any)
		local args = table.pack(...)
		for _, conn in table.clone(conns) do
			if world.deferred then
				table.insert(world.queue, function()
					if conn.live then
						conn.fn(table.unpack(args, 1, args.n))
					end
				end)
			elseif conn.live then
				conn.fn(table.unpack(args, 1, args.n))
			end
		end
	end
	return sig
end

local function flush()
	while #world.queue > 0 do
		local run = table.remove(world.queue, 1)
		if run ~= nil then
			run()
		end
	end
end

-- CollectionService: the tag's added and removed signals
local tagSignals: { [string]: { added: Fake, removed: Fake } } = {}
local function tagSignal(tag: string): { added: Fake, removed: Fake }
	local s = tagSignals[tag]
	if s == nil then
		s = { added = signal(), removed = signal() }
		tagSignals[tag] = s
	end
	return s
end

local CLASSES = table.freeze({ Part = { Part = true, BasePart = true, Instance = true } })
local PART_PROPS = table.freeze({ Transparency = true, Color = true })

local inWorld: (o: Fake) -> boolean
local descendants: (o: Fake, out: { Fake }) -> { Fake }

-- an instance: a part when class is "Part", else a container
local function new(class: string, name: string, attrs: { [string]: any }?, tags: { string }?): Fake
	local d: Fake = {
		ClassName = class,
		Name = name,
		Parent = nil,
		children = {},
		attrs = attrs or {},
		tags = tags or {},
		Transparency = BUILT_T,
		Color = { tag = "built" },
		CFrame = { Position = { X = 0, Y = 0, Z = 0 } },
		DescendantAdded = signal(),
		DescendantRemoving = signal(),
		ChildAdded = signal(),
		ChildRemoved = signal(),
	}
	local o: Fake = {}
	local methods: Fake = {}
	function methods.IsA(_: Fake, c: string): boolean
		local set = CLASSES[class]
		return c == class or (set ~= nil and set[c] == true)
	end
	function methods.GetAttribute(_: Fake, k: string): any
		return d.attrs[k]
	end
	function methods.GetChildren(_: Fake): { Fake }
		return table.clone(d.children)
	end
	function methods.GetDescendants(self: Fake): { Fake }
		return descendants(self, {})
	end
	function methods.FindFirstChild(_: Fake, n: string): Fake
		for _, c in d.children do
			if c.Name == n then
				return c
			end
		end
		return nil
	end
	function methods.IsDescendantOf(_: Fake, a: Fake): boolean
		local p = d.Parent
		while p ~= nil do
			if p == a then
				return true
			end
			p = p.Parent
		end
		return false
	end
	setmetatable(o, {
		__index = function(_, k)
			local m = methods[k]
			if m ~= nil then
				return m
			end
			return d[k]
		end,
		__newindex = function(_, k, v)
			if PART_PROPS[k] == true and not inWorld(o) and not world.restoring then
				world.strayWrites += 1
			end
			d[k] = v
		end,
	})
	world.data[o] = d
	return o
end

local function dataOf(o: Fake): Fake
	return world.data[o]
end

function descendants(o: Fake, out: { Fake }): { Fake }
	for _, c in dataOf(o).children do
		table.insert(out, c)
		descendants(c, out)
	end
	return out
end

function inWorld(o: Fake): boolean
	local p: Fake = o
	while p ~= nil do
		if p == world.root then
			return true
		end
		p = dataOf(p).Parent
	end
	return false
end

-- o and its descendants
local function subtree(o: Fake): { Fake }
	local list = { o }
	descendants(o, list)
	return list
end

-- each ancestor of o, nearest first
local function ancestors(o: Fake): { Fake }
	local out = {}
	local p = dataOf(o).Parent
	while p ~= nil do
		table.insert(out, p)
		p = dataOf(p).Parent
	end
	return out
end

-- parents o under parent (nil: out of the world), with Roblox's signals: DescendantRemoving before it leaves, then
-- ChildRemoved and the tags' removed; ChildAdded, DescendantAdded and the tags' added as it arrives
local function parent(o: Fake, to: Fake?)
	local d = dataOf(o)
	local old = d.Parent
	local wasIn = inWorld(o)
	if old ~= nil then
		for _, a in ancestors(o) do
			for _, x in subtree(o) do
				dataOf(a).DescendantRemoving.fire(x)
			end
		end
		local kids = dataOf(old).children
		table.remove(kids, table.find(kids, o))
		d.Parent = nil
		dataOf(old).ChildRemoved.fire(o)
		if wasIn then
			for _, x in subtree(o) do
				for _, tag in dataOf(x).tags do
					tagSignal(tag).removed.fire(x)
				end
			end
		end
	end
	if to ~= nil then
		d.Parent = to
		table.insert(dataOf(to).children, o)
		dataOf(to).ChildAdded.fire(o)
		for _, a in ancestors(o) do
			for _, x in subtree(o) do
				dataOf(a).DescendantAdded.fire(x)
			end
		end
		if inWorld(o) then
			for _, x in subtree(o) do
				for _, tag in dataOf(x).tags do
					tagSignal(tag).added.fire(x)
				end
			end
		end
	end
end

local collection: Fake = {}
function collection.GetTagged(_: Fake, tag: string): { Fake }
	local out = {}
	for _, x in descendants(world.root, {}) do
		if table.find(dataOf(x).tags, tag) ~= nil then
			table.insert(out, x)
		end
	end
	return out
end
function collection.GetInstanceAddedSignal(_: Fake, tag: string): Fake
	return tagSignal(tag).added
end
function collection.GetInstanceRemovedSignal(_: Fake, tag: string): Fake
	return tagSignal(tag).removed
end
local game: Fake = {
	GetService = function(_: Fake, name: string): Fake
		assert(name == "CollectionService", "stadium_strips_stream: unexpected service " .. name)
		return collection
	end,
}

-- ClubRigLed's stand-in: show writes each held panel's part once
local clubRigLed = {
	show = function(walls: { Fake })
		for _, wall in walls do
			for _, q in wall.panels do
				q.part.Transparency = WRITTEN_T
			end
		end
	end,
}

local warnings: { string } = {}
local MODULES: { [string]: any } = {
	["./ClubRigLed"] = clubRigLed,
	["./ClubWarn"] = ClubWarn,
	["./RoomBus"] = {},
	["./RoomLed"] = {},
	["./StadiumRigNames"] = StadiumRigNames,
	["./VenueLevel"] = VenueLevel,
	["./StepTint"] = StepTint,
	["./UndersideMap"] = UndersideMap,
	["./VenueNames"] = VenueNames,
	["../DalbitShared/BuildNames"] = BuildNames,
	["../DalbitShared/Scope"] = Scope,
}
local env: Fake = setmetatable({
	game = game,
	require = function(path: string): any
		return assert(MODULES[path], "stadium_strips_stream: unexpected require " .. path)
	end,
	warn = function(message: string)
		table.insert(warnings, message)
	end,
}, {
	-- the Luau globals the two modules read
	__index = {
		assert = assert,
		error = error,
		math = math,
		next = next,
		pairs = pairs,
		setmetatable = setmetatable,
		string = string,
		table = table,
		tostring = tostring,
		type = type,
		typeof = typeof,
	},
})
local function loadModule(source: string, name: string): any
	local chunk = assert(loadstring(source, name))
	setfenv(chunk, env)
	return chunk()
end
local RigWatch: any = loadModule(watchSource, "RigWatch")
MODULES["./RigWatch"] = RigWatch
local StadiumStrips: any = loadModule(stripsSource, "StadiumStrips")
local NAMES = StadiumStrips.Names

-- the LED walls: two runs of COLS columns and the bars' wall, BARS bars
local COLS = 3
local RUNS = { "led.001", "led.002" }
local BAR_KEY = "bars"
local BARS = { "Bar1", "Bar2" }

-- a sampled part's attributes: its domain and its column
local function sampleAttrs(domain: string, col: number): { [string]: any }
	local attrs: { [string]: any } = {}
	attrs[NAMES.ShowDomain] = domain
	attrs[NAMES.ShowSample] = col
	return attrs
end

-- a run model of the venue: COLS parts, each with its domain and column
local function runModel(key: string, venue: string): Fake
	local m = new("Model", "Run_" .. key, { [ATTR_VENUE] = venue }, { TAG })
	for col = 1, COLS do
		parent(new("Part", "Strip" .. tostring(col), sampleAttrs(key, col)), m)
	end
	return m
end

-- a bar model with its lens
local function barModel(name: string): Fake
	local m = new("Model", name)
	parent(new("Part", LENS), m)
	return m
end

-- the rig's led folder: a run model per key, and the bars
local function ledFolder(venue: string): Fake
	local folder = new("Model", "led")
	for _, key in RUNS do
		parent(runModel(key, venue), folder)
	end
	for _, name in BARS do
		parent(barModel(name), folder)
	end
	return folder
end

-- a fresh world: the root and a section holding the rig (empty)
local function fresh(deferred: boolean): (Fake, Fake)
	world.deferred, world.queue, world.strayWrites = false, {}, 0
	table.clear(tagSignals)
	table.clear(warnings)
	world.root = new("Model", "Workspace")
	local section = new("Model", "Production")
	parent(section, world.root)
	local rig = new("Model", "Rig")
	parent(rig, section)
	world.deferred = deferred
	return rig, section
end

local function strips(rig: Fake): (any, Fake)
	local scope = Scope.new()
	local walls = {}
	for _, key in RUNS do
		table.insert(walls, { domainId = key, key = key, cols = COLS, rows = 1 })
	end
	table.insert(walls, { domainId = BAR_KEY, key = BAR_KEY, cols = #BARS, rows = 1 })
	local samples = {}
	for i, name in BARS do
		samples[name] = i
	end
	local s = StadiumStrips.new({
		venueId = VENUE,
		rig = rig,
		walls = walls,
		bars = { key = BAR_KEY, samples = samples },
		watch = RigWatch.new(rig, scope),
		look = { dim = 0, ledMode = 0, ledWave = 1, ledBright = 1, ledBase = 0, ledPeak = 1, ledKnee = 1 },
		accents = {},
		colorSteps = 1,
		scope = scope,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	return s, scope
end

-- every part held on wall key, by column
local function columns(s: any, key: string): { [number]: Fake }
	local out = {}
	for _, q in s.byKey[key].panels do
		out[q.col] = q.part
	end
	return out
end

local function heldAll(s: any): boolean
	for _, key in RUNS do
		local cols = columns(s, key)
		for col = 1, COLS do
			if cols[col] == nil then
				return false
			end
		end
	end
	return #s.byKey[BAR_KEY].panels == #BARS
end

local ALL_PARTS = #RUNS * COLS + #BARS

-- 1. present at new, Immediate
do
	local rig = fresh(false)
	parent(ledFolder(VENUE), rig)
	parent(runModel("led.001", OTHER_VENUE), rig)
	local s = strips(rig)
	local parts, runs = StadiumStrips.counts(s)
	check(
		parts == ALL_PARTS and runs == #RUNS and heldAll(s),
		"a rig present at new binds every run's part at its column and each bar's lens, and no other venue's run (a "
			.. "GetTagged or venue filter fault): "
			.. parts
			.. " parts, "
			.. runs
			.. " runs"
	)
end

-- 2. the session started by the rig's own arrival, in one Deferred batch with its runs
do
	local _, section = fresh(true)
	local rig = new("Model", "Rig2", nil, { VenueNames.Tag.Rig })
	parent(ledFolder(VENUE), rig)
	local s: any = nil
	tagSignal(VenueNames.Tag.Rig).added:Connect(function(arrived: Fake)
		s = strips(arrived)
	end)
	parent(rig, section)
	flush()
	local parts = if s ~= nil then StadiumStrips.counts(s) else 0
	check(
		s ~= nil and parts == ALL_PARTS and heldAll(s),
		"a session made by the rig's own arrival in a Deferred batch binds the runs that arrived with it (the runs' "
			.. "added signals fired before it connected, so only GetTagged at new finds them): "
			.. parts
			.. " parts"
	)
end

-- 3. streamed in after new: whole, then empty with the parts after, in both modes
for _, deferred in { false, true } do
	local mode = if deferred then "Deferred" else "Immediate"
	local rig = fresh(deferred)
	local s = strips(rig)
	flush()
	check(StadiumStrips.counts(s) == 0, mode .. ": an empty rig binds nothing")
	parent(ledFolder(VENUE), rig)
	flush()
	check(
		StadiumStrips.counts(s) == ALL_PARTS and heldAll(s),
		mode .. ": runs and bars streamed in whole after new bind (a bind-once-at-start fault)"
	)
	local late = new("Model", "Run_late", { [ATTR_VENUE] = VENUE }, { TAG })
	parent(late, rig)
	flush()
	local before = StadiumStrips.counts(s)
	for col = 1, COLS do
		parent(new("Part", "Late" .. tostring(col), sampleAttrs(RUNS[1], col)), late)
	end
	flush()
	check(
		StadiumStrips.counts(s) == before + COLS,
		mode .. ": a run that arrives empty binds its parts as they arrive after it (a run's DescendantAdded fault)"
	)
end

-- 4. out, and back in as the same instances or as new ones
for _, deferred in { false, true } do
	local mode = if deferred then "Deferred" else "Immediate"
	local rig = fresh(deferred)
	local folder = ledFolder(VENUE)
	parent(folder, rig)
	local s = strips(rig)
	flush()
	StadiumStrips.write(s, nil, nil, nil, 0, false, 1)
	local old = subtree(folder)
	world.restoring = true
	parent(folder, nil)
	flush()
	world.restoring = false
	local parts, runs = StadiumStrips.counts(s)
	local built = true
	for _, x in old do
		if x:IsA("BasePart") and x.Transparency ~= BUILT_T then
			built = false
		end
	end
	check(
		parts == 0 and runs == 0 and built,
		mode
			.. ": runs and bars streamed out drop every part, each back at its built Transparency (a stale-table or "
			.. "no-restore fault): "
			.. parts
			.. " parts, "
			.. runs
			.. " runs"
	)
	world.strayWrites = 0
	StadiumStrips.write(s, nil, nil, nil, 0, false, 1)
	check(world.strayWrites == 0, mode .. ": a write while they are out reaches no streamed-out part")
	parent(folder, rig)
	flush()
	check(
		StadiumStrips.counts(s) == ALL_PARTS and heldAll(s),
		mode .. ": the same instances streamed back in bind again (a bind-once or never-forgotten fault)"
	)
	world.restoring = true
	parent(folder, nil)
	flush()
	world.restoring = false
	parent(ledFolder(VENUE), rig)
	flush()
	local stale = false
	for part in s.bound do
		if table.find(old, part) ~= nil then
			stale = true
		end
	end
	world.strayWrites = 0
	StadiumStrips.write(s, nil, nil, nil, 0, false, 1)
	check(
		StadiumStrips.counts(s) == ALL_PARTS and heldAll(s) and not stale and world.strayWrites == 0,
		mode .. ": new instances streamed in their place bind, with no old part held or written"
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("stadium_strips_stream: " .. failed .. " failed")
end
