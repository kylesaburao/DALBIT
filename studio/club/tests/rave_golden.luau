--!strict
-- ECLIPSE's rig session as text, the dump rave_golden.sh compares across refactors (a part of the set rave.luau's header
-- names, with no checks of its own and no suite: rave.sh bundles it, and rave_golden.sh is how it runs). The mock's world
-- runs under the repo's Kit (the production Show.Families, not KIT_TODAY), so the session's RoomBus, RoomHaze and room
-- generators run from a stepped frame, with haze machines, an LED face, the DJ front light and turned poses added to the
-- world. Every run prints:
--   === RUN <row> <order>     the row and its handler order (connected: ClubRig then RaveRig; reversed)
--   <frame> <writer> <path>.<prop>=<value>, <path>@<attr>=<value>, <path>.Pose=<cframe>, <path>:Emit=<count>
--                             the writes in their order (frame -1: the scripts' start), the Rig's path shortened to Rig
--   <frame> - FLUSH n=<count> the deferred queue about to run; the writes after it in that frame are the deferred ones
--   <frame> BUS <field>=<value>
--                             the venue bus's fields after the frame, sorted, nested tables sorted too (an instance key by
--                             its path); a field that is nil has no line
-- Then === WARNINGS (per run and frame, sorted, a message's leading module name as <module>, so renaming a module changes
-- nothing while a lost or added warning shows) and === COVERAGE (one line per run: the counts of each kind of line).
-- Not in the dump: the blasts (Show.Families.Blasts); ClubBlastsWire isn't in the mock's world and is checked in Play.
-- Same frames, same text: the clock is the frame, the music's level the mock's, the show's keyed randoms keyed on the
-- track. The numbers print at %.17g.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")
local RaveRoblox = require("./RaveRoblox")
local RaveBuses = require("../client/RaveBuses")
local RaveRigNames = require("../client/RaveRigNames")
local ClubRigNames = require("../client/ClubRigNames")
local ClubLightsNames = require("../client/ClubLightsNames")
local ClubNames = require("../client/ClubNames")
local EclipseShowNames = require("../client/EclipseShowNames")
local VenueNames = require("../client/VenueNames")
local SoundNames = require("../../sound/client/SoundNames")
local BuildNames = require("../../build/BuildNames")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local Kit = suite.Kit
local CLIENT = suite.CLIENT
local state: any = RaveRoblox.state
local data = RaveRoblox.data
local methods = RaveRoblox.methods
local new = RaveRoblox.new
local path = RaveRoblox.path
local put = RaveRoblox.put
local TRACK_CLUB = mock.TRACK_CLUB
local TRACK_HARD = mock.TRACK_HARD
local DT = mock.DT

local RUN, WARNINGS, COVERAGE = "=== RUN ", "=== WARNINGS", "=== COVERAGE"
local BUS, FLUSH, MODULE_MARK = "BUS", "FLUSH", "<module>"
local CONNECTED, REVERSED = "connected", "reversed"
-- the frames a run plays. Long runs start the song: the handshake, the test map's two drops (RaveMock.TEST_MAP) and both
-- tracks' first strobe scene. Short runs join it from SHORT_FROM: the build, the second drop, its phrase and the strobes
local LONG_FRAMES = 27 * 60
local SHORT_FRAMES = 12 * 60
local SHORT_FROM = 16 * 60
-- the transitions row's segments' length, and its two seeks: back before the build, then forward past the second drop
local SEGMENT = 3 * 60
local SEEK_BACK = 14 * 60
local SEEK_FORWARD = 23 * 60
-- the emitter Size of the mock's haze (RaveRigHaze's puff grows from it)
local HAZE_SIZE = 4

export type Row = {
	name: string,
	opts: { [string]: any },
	frames: number,
	-- the frame it starts at (nil: 0)
	from: number?,
	-- runs ClubRig at rave.sh's BASE (no hook, so RaveRig's own write is DRIVE.OVER's deferred one)
	noHook: boolean?,
	-- what the row plays instead of `frames`: each segment's frames, from its frame (a seek) or on from the last
	segments: { Segment }?,
	-- before the scripts run
	prepare: ((w: any) -> ())?,
}
export type Segment = { frames: number, from: number?, act: ((w: any) -> ())? }

-- ---------------------------------------------------------------- canonical text
local canon: (v: any) -> string
-- a table's entries in order: number keys by number, then the rest by their text, whole entries breaking a tie
local function entries(t: any): string
	local numbers: { any } = {}
	local others: { string } = {}
	for k, v in t do
		if type(k) == "number" then
			table.insert(numbers, k)
		else
			table.insert(others, canon(k) .. "=" .. canon(v))
		end
	end
	table.sort(numbers)
	table.sort(others)
	local parts: { string } = {}
	for _, k in numbers do
		table.insert(parts, canon(k) .. "=" .. canon(t[k]))
	end
	table.move(others, 1, #others, #parts + 1, parts)
	return "{" .. table.concat(parts, ",") .. "}"
end
canon = function(v: any): string
	if type(v) == "number" then
		return string.format("%.17g", v)
	elseif type(v) == "table" then
		if data[v] ~= nil then
			return path(v)
		elseif getmetatable(v) ~= nil then
			return tostring(v)
		end
		return entries(v)
	end
	return tostring(v)
end

-- a warning with its leading module name ("Name: ..." or "Name (detail): ...") as MODULE_MARK
local function normalWarn(message: string): string
	local rest = string.match(message, "^%a[%w_]*(%s%([^)]*%):.*)$") or string.match(message, "^%a[%w_]*(:.*)$")
	return if rest ~= nil then MODULE_MARK .. rest else message
end

-- ---------------------------------------------------------------- the world
-- the bus at its defaults, whatever the last run left on the one table every world shares
local function resetBus()
	local bus: any = RaveBuses.of(VenueNames.Default)
	local fresh: any = RaveBuses.new()
	for k in table.clone(bus) do
		if fresh[k] == nil then
			bus[k] = nil
		end
	end
	for k, v in fresh do
		if type(v) == "table" and not table.isfrozen(v) then
			table.clear(bus[k])
		else
			bus[k] = v
		end
	end
end

-- what the mock's world leaves out and the session or ClubRig writes in production: a haze machine in the zone (its puffs),
-- the LED face, the DJ front light, and the pit haze's sequences a puff copies
local function furnish(w: any)
	local R = RaveRigNames.Rig
	local rig = w.rig
	new("ParticleEmitter", R.Haze, new("Part", R.Nozzle, rig.Parent), { Rate = 0, Enabled = false })
	local face = new("Model", ClubRigNames.Rig.LedFace, rig)
	local B = BuildNames.Rig
	data[face].attrs[B.Cols], data[face].attrs[B.Rows] = 2, 1
	for col = 1, 2 do
		local p = new("Part", "Panel", face)
		data[p].attrs[B.Col], data[p].attrs[B.Row] = col, 1
	end
	local dj = new("SurfaceLight", "DjFront", new("Part", "Console", rig), { Brightness = 1, Color = mock.LED_WHITE })
	new("ObjectValue", R.DjLight, w.scripts.ClubRig, { Value = dj })
	for _, box in rig.Wash:GetChildren() do
		local e = methods.FindFirstChild(box, R.Haze)
		if e ~= nil then
			local keys = setmetatable({ text = "hazeSeq", Keypoints = { { Value = HAZE_SIZE } } }, RaveRoblox.seqMeta)
			put(e, "Size", keys)
			put(
				e,
				"Color",
				setmetatable({ text = "hazeSeq", Keypoints = { { Value = mock.LED_WHITE } } }, RaveRoblox.seqMeta)
			)
		end
	end
end

-- ---------------------------------------------------------------- the matrix
local function opts(fields: { [string]: any }): { [string]: any }
	local out = table.clone(fields)
	out.kit, out.heads, out.room, out.angles = Kit, mock.FLASH_HEADS, true, true
	return out
end

-- the transitions row's steps: the level through Rave, Event, Club and Normal, the leases, the staff's
-- sweep, a seek, the set's track gone, ClubLife's values and the rig out of the place and back
local function transitions(): { Segment }
	local rigCue = BuildNames.Rig.Cue
	local function cue(value: string?)
		return function(w: any)
			data[w.rig].attrs[rigCue] = value
		end
	end
	local function track(value: string?)
		return function(w: any)
			data[w.music].attrs[SoundNames.Attr.Track] = value
		end
	end
	local function event(on: boolean)
		return function(w: any)
			data[w.sky].attrs[CLIENT.EventAttribute] = on
		end
	end
	local function calm(on: boolean)
		return function(w: any)
			data[w.lp].attrs[CLIENT.ReduceMotion] = on
		end
	end
	local function sweep(on: boolean)
		return function(w: any)
			data[w.lp].attrs[ClubLightsNames.Player.Sweep] = on
		end
	end
	local function lifeChanged(w: any)
		for _, h in data[w.life].AttributeChanged.handlers do
			if not h.off then
				h.fn()
			end
		end
	end
	local rigFolder: any = nil
	local function rigOut(w: any)
		rigFolder = w.rig.Parent
		w.rig.Parent = nil
	end
	local function rigBack(w: any)
		w.rig.Parent = rigFolder
	end
	local segments: { Segment } = {}
	local acts: { (w: any) -> () } = {
		track(TRACK_HARD),
		event(true),
		event(false),
		track(TRACK_CLUB),
		cue(ClubNames.Cue.Off),
		cue(ClubNames.Cue.Strobe),
		cue(ClubNames.Cue.Hold),
		cue(BuildNames.Rig.CueDefault),
		sweep(true),
		sweep(false),
		calm(true),
		calm(false),
		track(nil),
		track(TRACK_HARD),
		lifeChanged,
		rigOut,
		rigBack,
	}
	table.insert(segments, { frames = SEGMENT })
	for _, act in acts do
		table.insert(segments, { frames = SEGMENT, act = act })
	end
	table.insert(segments, { frames = SEGMENT, from = SEEK_BACK })
	table.insert(segments, { frames = SEGMENT, from = SEEK_FORWARD })
	return segments
end

-- a short run of a track, joining the song at SHORT_FROM
local function short(name: string, fields: { [string]: any }): Row
	return { name = name, opts = opts(fields), frames = SHORT_FRAMES, from = SHORT_FROM }
end

-- a laser with no lens and the track withheld from the show: the warnings of a rig part left out (the session's own) and
-- of a track with no data
local function withhold(w: any)
	new("Model", "Laser_3", w.rig.Lasers)
	data[w.ws].attrs[EclipseShowNames.Attr.NoData] = TRACK_CLUB
end

local function rows(): { Row }
	local noHookClub, noHookHard =
		short("no-hook-club", { track = TRACK_CLUB }), short("no-hook-hard", { track = TRACK_HARD })
	noHookClub.noHook, noHookHard.noHook = true, true
	local withheld = short("withheld", { track = TRACK_CLUB })
	withheld.prepare = withhold
	local out: { Row } = {
		{ name = "club", opts = opts({ track = TRACK_CLUB }), frames = LONG_FRAMES },
		{ name = "hard", opts = opts({ track = TRACK_HARD }), frames = LONG_FRAMES },
		{ name = "event", opts = opts({ track = TRACK_CLUB, event = true }), frames = LONG_FRAMES },
		short("calm", { track = TRACK_CLUB, calm = true }),
		short("calm-hard", { track = TRACK_HARD, calm = true }),
		short("cones-off", { track = TRACK_HARD, conesOff = true }),
		noHookClub,
		noHookHard,
		withheld,
		{ name = "transitions", opts = opts({ track = TRACK_CLUB }), frames = 0, segments = transitions() },
	}
	local cues: { string } = { BuildNames.Rig.CueDefault }
	for _, value in ClubNames.Cue do
		table.insert(cues, value :: string)
	end
	table.sort(cues)
	for _, value in cues do
		table.insert(out, short("cue-" .. value .. "-hard", { track = TRACK_HARD, cue = value }))
		table.insert(out, short("cue-" .. value .. "-club", { track = TRACK_CLUB, cue = value }))
	end
	return out
end

-- ---------------------------------------------------------------- one run
-- the counts a run's COVERAGE line prints, in this order
local KINDS = {
	"lines",
	"strobe",
	"strobeOn",
	"wash",
	"led",
	"vip",
	"haze",
	"hazeInst",
	"emit",
	"flushes",
	"deferred",
	"poses",
	"attrs",
	"warns",
}
-- the bus's fields ClubRig reads from the room, counted per run (a line while the field is non-nil)
local ROOM_FIELDS = { strobe = true, wash = true, led = true, vip = true, haze = true }

-- prints the log since the last call, its Rig path shortened, and counts its lines (those after line flushAt, when above
-- 0, the deferred ones)
local function drain(prefixPattern: string, shortName: string, counts: { [string]: number }, flushAt: number)
	local log: any = state.log
	for i, line in log do
		counts.lines += 1
		if string.find(line, ".Pose=", 1, true) then
			counts.poses += 1
		elseif string.find(line, ":Emit=", 1, true) then
			counts.emit += 1
		elseif string.find(line, "^%d+ %S+ [^=]*@") ~= nil then
			counts.attrs += 1
		elseif string.find(line, ".Wash.", 1, true) then
			counts.hazeInst += 1
		end
		if flushAt > 0 and i > flushAt then
			counts.deferred += 1
		end
	end
	if #log > 0 then
		local text = string.gsub(table.concat(log, "\n"), prefixPattern, shortName)
		print(text)
	end
	state.log = {}
end

local function run(row: Row, reversed: boolean, warnLines: { string }, coverage: { string })
	resetBus()
	local order = if reversed then REVERSED else CONNECTED
	local label = row.name .. " " .. order
	print(RUN .. label)
	local counts: { [string]: number } = {}
	for _, kind in KINDS do
		counts[kind] = 0
	end
	local w = mock.world(row.opts)
	furnish(w)
	if row.prepare ~= nil then
		row.prepare(w)
	end
	local rigPrefix = path(w.rig)
	local prefixPattern = string.gsub(rigPrefix, "%p", "%%%0")
	local shortName = data[w.rig].name
	local warnAt = 0
	local function takeWarns(f: number)
		for i = warnAt + 1, #w.warns do
			table.insert(warnLines, string.format("%s %d %s", label, f, normalWarn(w.warns[i])))
			counts.warns += 1
		end
		warnAt = #w.warns
	end
	state.frame = -1
	state.log = {}
	mock.run(w, "ClubRig", if row.noHook then suite.baseSrc else suite.rigSrc)
	mock.run(w, "RaveRig", suite.raveSrc)
	takeWarns(-1)
	drain(prefixPattern, shortName, counts, 0)

	local bus: any = RaveBuses.of(VenueNames.Default)
	local function frame(f: number)
		state.frame = f
		w.time = f * DT
		put(w.music, "TimePosition", f * DT)
		for _, a in w.analyzers do
			put(a, "RmsLevel", mock.level(f * DT))
		end
		local hs = w.rendered.handlers
		local n = #hs
		for k = 1, n do
			local h = hs[if reversed then n + 1 - k else k]
			if not h.off then
				state.writer = h.writer
				h.fn(DT)
			end
		end
		local queue = w.deferred
		w.deferred = {}
		state.writer = "-"
		local log: any = state.log
		table.insert(log, string.format("%d - %s n=%d", f, FLUSH, #queue))
		local flushAt = #log
		if #queue > 0 then
			counts.flushes += 1
		end
		for _, d in queue do
			state.writer = d.writer
			d.fn()
		end
		state.writer = "-"
		drain(prefixPattern, shortName, counts, flushAt)
		local keys: { string } = {}
		for k in bus do
			table.insert(keys, k)
		end
		table.sort(keys)
		local lines = table.create(#keys)
		for i, k in keys do
			local v = bus[k]
			lines[i] = string.format("%d %s %s=%s", f, BUS, k, canon(v))
			if ROOM_FIELDS[k] ~= nil then
				counts[k] += 1
			end
			if k == "strobe" and v == true then
				counts.strobeOn += 1
			end
		end
		print(table.concat(lines, "\n"))
		takeWarns(f)
	end

	local segments: { Segment } = row.segments or { { frames = row.frames, from = row.from } :: Segment }
	local at = 0
	for _, seg in segments do
		if seg.act ~= nil then
			seg.act(w)
		end
		if seg.from ~= nil then
			at = seg.from
		end
		for f = at, at + seg.frames - 1 do
			frame(f)
		end
		at += seg.frames
	end
	state.log = nil
	local parts = { label }
	for _, kind in KINDS do
		table.insert(parts, kind .. "=" .. counts[kind])
	end
	table.insert(coverage, table.concat(parts, " "))
end

-- ---------------------------------------------------------------- the dump
methods.Emit = function(o: any, count: any)
	local log = state.log
	if log ~= nil then
		table.insert(log, RaveRoblox.linePrefix() .. path(o) .. ":Emit=" .. RaveRoblox.fmt(count))
	end
end

local warnLines: { string }, coverage: { string } = {}, {}
mock.withPoses(function()
	for _, row in rows() do
		run(row, false, warnLines, coverage)
		run(row, true, warnLines, coverage)
	end
end)
print(WARNINGS)
table.sort(warnLines)
if #warnLines > 0 then
	print(table.concat(warnLines, "\n"))
end
print(COVERAGE)
print(table.concat(coverage, "\n"))
