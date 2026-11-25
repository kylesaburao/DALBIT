--!strict
-- A venue's LED strips and bars with no ClubRig script (brief 46 item 36): RigStadium's parts for ClubRigLed.show,
-- ECLIPSE's one LED path. Thin Roblox glue, with no state beyond each handle's. It holds one ClubRigFixtures.Wall per
-- LED fixture, its panels the parts present now, as they stream in and out:
--   - every instance tagged VenueNames.Tag.Fixture whose VenueNames.Attr.Venue is the venue's, wherever it stands: a run
--     model's parts, or a tagged part itself, each by StadiumStrips.Names' ShowDomain (the wall's key) and ShowSample
--     (its column, 1 to cols). A part with neither isn't a sample and is left alone;
--   - every part named BuildNames.Rig.Lens whose parent's name is in deps.bars' samples, through deps.watch;
--   - every part of each model whose name is in deps.reveals' samples, a child of the Stadium section (the child named
--     StadiumRigNames.StadiumSection of deps.rig's section's parent). Those models carry no tag or sample attribute and
--     stream whole, so the section's children are watched, and the root's for the section itself;
--   - with deps.underside, the rings' underside lines: every part of a chunk of the rig's Frame named
--     StadiumRigNames.RingLinesChunk (or with its ChunkSep and number), a child of deps.rig's section. They carry no tag or
--     attribute, and their chunk streams whole, on its own, so the Frame is watched through a RigWatch of its own. Each is
--     an extra panel on the wall of the rig's own side strip nearest it, at that strip's sample (UndersideMap, fed every
--     part takePart binds under deps.rig), so it shows that strip's level and tint. A line waits, as built, for its first
--     strip, and moves when a nearer strip first binds; a strip streaming out leaves its lines where they are. The Frame's
--     other chunks (the column-corner strips) are left alone.
--   StadiumStrips.new(deps) -> Strips
--     deps.venueId  the venue's id; deps.rig the rig model
--     deps.walls    its LED fixtures (RoomLed.Fixture: key, cols), each a wall of 1 row
--     deps.bars     its lit bars (RoomBus.Bars), nil with none; their key names one of deps.walls
--     deps.reveals  its platform reveals in the same shape, nil with none; each part of a model takes its sample
--     deps.underside  whether to take the rings' underside lines (above); nil or false leaves them as built
--     deps.watch    the session's RigWatch over deps.rig, which the bars read
--     deps.look     ClubRigLed's values
--     deps.accents  each room accent's colour, deps.colorSteps the tint's steps (StepTint)
--     deps.white    the wall keys whose panels keep their built colour (brief 56 item 53: the stadium's runs, Tower white);
--                   their level still follows the show. nil: none
--     deps.scope    takes every connection (each run's own in a scope of its own, cleaned as the run leaves)
--     deps.warn     Roblox's warn. Warned once each: the first part whose domain has no fixture; a part with bad
--                   attributes (per part name or domain); a bars or reveals key with no fixture; a rig with no section,
--                   for the lines; and, at the first write, the fixtures with no part yet (no Stadium section is one such
--                   case) and no underside line yet (not streamed in, or the generator's chunk name changed)
--   StadiumStrips.write(s, led, share, accent, t, steady, level, hits?, pattern?, tints?)
--     ClubRigLed.show over the walls: pattern, StadiumLedPatterns' ring runs' levels by key, on the walls it holds, led the
--     room's levels by key on the rest (RigStadium passes pattern with led only when led is flat over the ring runs); a
--     wall neither holds shows its own pattern and lift. t the song
--     time, steady ClubRigLed's, level the session's VenueLevel, never off. Then each panel's colour by StepTint: share of the way
--     toward accent (the colour key VenueColours.stripTint gives), share nil giving the built colour. A panel's colour is written only on a step
--     change. hits (VenueLevel.strips, each strip's own hit by wall key; nil: none, level as it is) lift
--     the strips: led's own levels, which ClubRigLed shows in place of the pattern, each wall's held at least its hit times
--     look.ledPeak (led's lists are RoomLed's, filled again each frame), and the walls' own pattern's level, one level for
--     every wall in ClubRigLed, through VenueLevel.lifted at look.ledKnee by the largest hit (VenueLevel.most). pattern's levels are shown as given: the
--     ring patterns take a drop's hit themselves, through their flash limit. The two are joined in a map the handle reuses,
--     never in led's lists. No allocation but a colour's first making and the joined map's first keys
--     A wall held by breathe is left out of the levels and the colours: the breath has it. tints (the pattern slot's,
--     CoordVenueLamps.ledTints: a colour key by wall key and column) take a panel of a wall they hold, at its column, all
--     the way toward that key in place of accent and share; a column they leave out takes accent and share
--   StadiumStrips.breathe(s, keys, level): between shows (brief 56 item 57) every wall whose key is in keys is held out of
--     write and its panels shown at level, a share of their built light (0 dark to 1 as built): Transparency built +
--     (1 - built) * (1 - level), their Color left as it stands (a white wall's is its built one). The caller passes a
--     stepped level (breathLevel), and the parts are written only when it changes or a breath starts; a part bound while
--     held takes the level at once. Allocates only for a keys table other than the last one
--   StadiumStrips.breathLevel(t, breath) -> number: the breath's level at clock t, pure: breath.Low + (breath.High -
--     breath.Low) * (1 - cos(2 pi t / breath.Period)) / 2, stepped to breath.Steps steps of the swing (Kit.StadiumBreath)
--   StadiumStrips.breathing(s) -> boolean: whether breathe holds any wall
--   StadiumStrips.endBreath(s): the held walls' parts back at their built Transparency and the walls back in write
--   StadiumStrips.rest(s): every bound part back at the Transparency and Color it had when bound, and the breath ended. A
--     part that leaves goes back too, so one that returns is bound at its built values
--   StadiumStrips.counts(s) -> (parts, runs): the parts bound and the tagged runs held
--   StadiumStrips.Names: the part attributes' names, mirroring SeoulNames.Attr (server-only; stadium_render_leds checks them)
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumStrips. Mirror of studio/club/client/StadiumStrips.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_leds.luau (its header has the sources).
local CollectionService = game:GetService("CollectionService")

local ClubRigLed = require("./ClubRigLed")
local ClubWarn = require("./ClubWarn")
local RoomBus = require("./RoomBus")
local RigWatch = require("./RigWatch")
local RoomLed = require("./RoomLed")
local StadiumRigNames = require("./StadiumRigNames")
local VenueLevel = require("./VenueLevel")
local StepTint = require("./StepTint")
local UndersideMap = require("./UndersideMap")
local VenueNames = require("./VenueNames")
local BuildNames = require("../DalbitShared/BuildNames")
local Scope = require("../DalbitShared/Scope")

type Wall = ClubRigLed.Wall

local MODULE = "StadiumStrips"
local WALL_ROWS = 1
-- a tint's whole way toward its colour (the pattern slot's own tints)
local TINT_FULL = 1
local LENS = BuildNames.Rig.Lens
local LINES_CHUNK = StadiumRigNames.RingLinesChunk
local LINES_OVERFLOW = LINES_CHUNK .. StadiumRigNames.ChunkSep

export type Deps = {
	venueId: string,
	rig: Model,
	walls: { RoomLed.Fixture },
	bars: RoomBus.Bars?,
	reveals: RoomBus.Bars?,
	underside: boolean?,
	watch: RigWatch.Watch,
	look: ClubRigLed.Look,
	accents: { [string]: Color3 },
	colorSteps: number,
	white: { [string]: boolean }?,
	scope: Scope.Scope,
	warn: (message: string) -> (),
}
-- a tagged run: its connections and the parts bound through it
type Run = { scope: Scope.Scope, parts: { [BasePart]: boolean } }
-- a bound part: its wall, its panel's index there, its built Transparency, its tint (with its built Color) and the run
-- it came through (nil: a bar or an underside line)
type Bound = { wall: Wall, index: number, built: number, tint: StepTint.Entry, run: Run? }
export type Strips = {
	deps: Deps,
	walls: { Wall },
	byKey: { [string]: Wall },
	bound: { [BasePart]: Bound },
	runs: { [Instance]: Run },
	lines: UndersideMap.Map<BasePart>?,
	warnOnce: ClubWarn.Warner,
	unknownSaid: boolean,
	written: boolean,
	joined: { [string]: { number } },
	-- the breath: the keys it holds (nil: none), the walls write shows (all, or holdShown while held) and the level last
	-- written (nil: none yet); holdKeys and holdShown, the last keys held and the walls but theirs, kept for the next breath
	held: { [string]: boolean }?,
	shown: { Wall },
	breathAt: number?,
	holdKeys: { [string]: boolean }?,
	holdShown: { Wall },
}
-- the between-show breath's values (Kit.StadiumBreath)
export type Breath = { Low: number, High: number, Period: number, Steps: number }

local StadiumStrips = {}

local NAMES = table.freeze({ ShowDomain = "ShowDomain", ShowSample = "ShowSample" })
StadiumStrips.Names = NAMES

local TURN = 2 * math.pi -- a full turn, in radians

-- a part's Transparency at a share of its built light
local function breathT(built: number, level: number): number
	return built + (1 - built) * (1 - level)
end

local function attach(s: Strips, part: BasePart, wall: Wall, col: number, run: Run?)
	if s.bound[part] ~= nil then
		return
	end
	table.insert(wall.panels, { part = part, col = col, row = WALL_ROWS })
	s.bound[part] = {
		wall = wall,
		index = #wall.panels,
		built = part.Transparency,
		tint = StepTint.new(part.Color),
		run = run,
	}
	if run ~= nil then
		run.parts[part] = true
	end
	local held, at = s.held, s.breathAt
	if held ~= nil and at ~= nil and held[wall.key] == true then
		part.Transparency = breathT(part.Transparency, at)
	end
end

-- the part back at its built values
local function restore(part: BasePart, b: Bound)
	part.Transparency = b.built
	local col = StepTint.handBack(b.tint)
	if col ~= nil then
		part.Color = col
	end
end

local function drop(s: Strips, part: BasePart)
	local b = s.bound[part]
	if b == nil then
		return
	end
	local panels, index = b.wall.panels, b.index
	local last = table.remove(panels)
	if last ~= nil and last.part ~= part then
		panels[index] = last
		s.bound[last.part].index = index
	end
	restore(part, b)
	s.bound[part] = nil
	if b.run ~= nil then
		b.run.parts[part] = nil
	end
end

-- the wall a sample's part belongs on, or nil, warned once, when its domain has no fixture
local function wallOf(s: Strips, domain: string): Wall?
	local wall = s.byKey[domain]
	if wall == nil and not s.unknownSaid then
		s.unknownSaid = true
		s.deps.warn(
			MODULE
				.. " ("
				.. s.deps.venueId
				.. "): a run's domain has no LED fixture; such parts stay as built: "
				.. domain
		)
	end
	return wall
end

-- the run's parts and connections over its model: take for each descendant, drop for each part leaving
local function watchRun(s: Strips, inst: Instance, run: Run, take: (d: Instance) -> ())
	for _, d in inst:GetDescendants() do
		take(d)
	end
	run.scope:add(inst.DescendantAdded:Connect(take))
	run.scope:add(inst.DescendantRemoving:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			drop(s, d)
		end
	end))
end

-- the instance as a sample of the run's domain, if it is one
local function takePart(s: Strips, inst: Instance, run: Run)
	if not inst:IsA("BasePart") then
		return
	end
	local domain, sample = inst:GetAttribute(NAMES.ShowDomain), inst:GetAttribute(NAMES.ShowSample)
	if domain == nil and sample == nil then
		return
	end
	if type(domain) ~= "string" or type(sample) ~= "number" then
		s.warnOnce("a run's part has bad ShowDomain or ShowSample attributes; it stays as built", inst.Name)
		return
	end
	local wall = wallOf(s, domain)
	if wall == nil then
		return
	end
	if sample % 1 ~= 0 or sample < 1 or sample > wall.cols then
		s.warnOnce("a run's part has a ShowSample outside its domain; it stays as built", domain)
		return
	end
	attach(s, inst, wall, sample, run)
	local lines = s.lines
	if lines ~= nil and inst:IsDescendantOf(s.deps.rig) then
		local at = inst.CFrame.Position
		UndersideMap.addSide(lines, domain, sample, at.X, at.Z)
	end
end

local function takeRun(s: Strips, inst: Instance)
	if s.runs[inst] ~= nil or inst:GetAttribute(VenueNames.Attr.Venue) ~= s.deps.venueId then
		return
	end
	local run: Run = { scope = Scope.new(), parts = {} }
	s.runs[inst] = run
	takePart(s, inst, run)
	if inst:IsA("BasePart") then
		return
	end
	watchRun(s, inst, run, function(d: Instance)
		takePart(s, d, run)
	end)
end

local function dropRun(s: Strips, inst: Instance)
	local run = s.runs[inst]
	if run == nil then
		return
	end
	s.runs[inst] = nil
	run.scope:clean()
	for part in table.clone(run.parts) do
		drop(s, part)
	end
end

-- the instance as a bar's lens, if it is one
local function takeLens(s: Strips, bars: RoomBus.Bars, wall: Wall, inst: Instance)
	if inst.Name ~= LENS or not inst:IsA("BasePart") then
		return
	end
	local parent = inst.Parent
	local sample = if parent ~= nil then bars.samples[parent.Name] else nil
	if sample ~= nil then
		attach(s, inst, wall, sample, nil)
	end
end

local function watchBars(s: Strips, bars: RoomBus.Bars)
	local wall = s.byKey[bars.key]
	if wall == nil then
		s.warnOnce("the bars' key has no LED fixture; the bars stay as built", bars.key)
		return
	end
	RigWatch.add(s.deps.watch, function(d: Instance)
		takeLens(s, bars, wall, d)
	end, function(d: Instance)
		if d:IsA("BasePart") then
			local b = s.bound[d]
			if b ~= nil and b.run == nil then
				drop(s, d)
			end
		end
	end)
end

-- the model as a reveal, if it is one: a run of its own, every part at its sample
local function takeReveal(s: Strips, reveals: RoomBus.Bars, wall: Wall, inst: Instance)
	local sample = reveals.samples[inst.Name]
	if sample == nil or s.runs[inst] ~= nil then
		return
	end
	local run: Run = { scope = Scope.new(), parts = {} }
	s.runs[inst] = run
	watchRun(s, inst, run, function(d: Instance)
		if d:IsA("BasePart") then
			attach(s, d, wall, sample, run)
		end
	end)
end

-- the Stadium section's reveals, present and as they stream
local function watchSection(s: Strips, reveals: RoomBus.Bars, wall: Wall, section: Instance)
	local scope = s.deps.scope
	for _, child in section:GetChildren() do
		takeReveal(s, reveals, wall, child)
	end
	scope:add(section.ChildAdded:Connect(function(child: Instance)
		takeReveal(s, reveals, wall, child)
	end))
	scope:add(section.ChildRemoved:Connect(function(child: Instance)
		dropRun(s, child)
	end))
end

-- found(child) with the parent's child of this name, now or as it arrives
local function watchReveals(s: Strips, reveals: RoomBus.Bars)
	local wall = s.byKey[reveals.key]
	if wall == nil then
		s.warnOnce("the reveals' key has no LED fixture; the reveals stay as built", reveals.key)
		return
	end
	local home = s.deps.rig.Parent
	local root = if home ~= nil then home.Parent else nil
	if root == nil then
		s.warnOnce("the rig's section has no root, so no Stadium section; the reveals stay as built", s.deps.venueId)
		return
	end
	RigWatch.whenChild(s.deps.scope, root, StadiumRigNames.StadiumSection, function(section: Instance)
		watchSection(s, reveals, wall, section)
	end)
end

-- whether a model of the Frame is a chunk of underside lines (the generator's names, StadiumRigNames')
local function isLinesChunk(model: Instance?): boolean
	if model == nil then
		return false
	end
	local name = model.Name
	return name == LINES_CHUNK or string.sub(name, 1, #LINES_OVERFLOW) == LINES_OVERFLOW
end

-- the line on its sample's wall: put back, then bound there
local function seatLine(s: Strips, part: BasePart, key: string, col: number)
	drop(s, part)
	local wall = s.byKey[key]
	if wall ~= nil then
		attach(s, part, wall, col, nil)
	end
end

-- the rig's Frame: its chunks' parts, present and as they stream
local function watchFrame(s: Strips, lines: UndersideMap.Map<BasePart>, frame: Instance)
	RigWatch.add(RigWatch.new(frame, s.deps.scope), function(d: Instance)
		if d:IsA("BasePart") and isLinesChunk(d.Parent) then
			local at = d.CFrame.Position
			UndersideMap.addLine(lines, d, at.X, at.Z)
		end
	end, function(d: Instance)
		if d:IsA("BasePart") and lines.lines[d] ~= nil then
			UndersideMap.removeLine(lines, d)
			drop(s, d)
		end
	end)
end

local function watchLines(s: Strips, lines: UndersideMap.Map<BasePart>)
	local home = s.deps.rig.Parent
	if home == nil then
		s.warnOnce("the rig has no section, so no Frame; the rings' underside lines stay as built", s.deps.venueId)
		return
	end
	RigWatch.whenChild(s.deps.scope, home, StadiumRigNames.FrameModel, function(frame: Instance)
		watchFrame(s, lines, frame)
	end)
end

-- every run's connections off; the parts stay bound, for rest
local function cleanRuns(s: Strips)
	for inst in s.runs do
		s.runs[inst].scope:clean()
	end
end

function StadiumStrips.new(deps: Deps): Strips
	local walls: { Wall } = {}
	local byKey: { [string]: Wall } = {}
	for i, f in deps.walls do
		local wall: Wall = { key = f.key, cols = f.cols, rows = WALL_ROWS, panels = {}, light = nil }
		walls[i] = wall
		byKey[f.key] = wall
	end
	local s: Strips = {
		deps = deps,
		walls = walls,
		byKey = byKey,
		bound = {},
		runs = {},
		lines = nil,
		warnOnce = ClubWarn.new(MODULE, deps.warn),
		unknownSaid = false,
		written = false,
		joined = {},
		held = nil,
		shown = walls,
		breathAt = nil,
		holdKeys = nil,
		holdShown = walls,
	}
	if deps.underside == true then
		s.lines = UndersideMap.new(function(part: BasePart, key: string, col: number)
			seatLine(s, part, key, col)
		end)
	end
	local scope, tag = deps.scope, VenueNames.Tag.Fixture
	for _, inst in CollectionService:GetTagged(tag) do
		takeRun(s, inst)
	end
	scope:add(CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
		takeRun(s, inst)
	end))
	scope:add(CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		dropRun(s, inst)
	end))
	scope:add(function()
		cleanRuns(s)
	end)
	if deps.bars ~= nil then
		watchBars(s, deps.bars)
	end
	if deps.reveals ~= nil then
		watchReveals(s, deps.reveals)
	end
	local lines = s.lines
	if lines ~= nil then
		watchLines(s, lines)
	end
	return s
end

-- the fixtures with no part yet, said once at the first write (how many, and the first), and no underside line yet
local function warnEmpty(s: Strips)
	local empty, first = 0, ""
	for _, wall in s.walls do
		if #wall.panels == 0 then
			empty += 1
			first = if empty == 1 then wall.key else first
		end
	end
	if empty > 0 then
		s.warnOnce(
			string.format(
				"%d of %d LED fixtures have no part yet (not streamed in, or built with none)",
				empty,
				#s.walls
			),
			first
		)
	end
	local lines = s.lines
	if lines ~= nil and UndersideMap.lineCount(lines) == 0 then
		s.warnOnce("no ring underside line yet (not streamed in, or no such chunk under the Frame)", LINES_CHUNK)
	end
end

-- whether a wall keeps its built colour: white only, or held by the breath
local function keepsColour(s: Strips, key: string): boolean
	local white, held = s.deps.white, s.held
	return (white ~= nil and white[key] == true) or (held ~= nil and held[key] == true)
end

-- every panel's colour this frame (the header's)
local function writeColours(s: Strips, share: number?, accent: string?, tints: { [string]: { string } }?)
	local bound, steps, colours = s.bound, s.deps.colorSteps, s.deps.accents
	for _, wall in s.walls do
		if not keepsColour(s, wall.key) then
			local own = if tints ~= nil then tints[wall.key] else nil
			for _, q in wall.panels do
				local key = if own ~= nil then own[q.col] else nil
				local col = if key ~= nil
					then StepTint.next(bound[q.part].tint, key, TINT_FULL, steps, colours)
					else StepTint.next(bound[q.part].tint, accent, share, steps, colours)
				if col ~= nil then
					q.part.Color = col
				end
			end
		end
	end
end

-- every level in led at least its wall's hit times peak
local function raise(led: { [string]: { number } }, hits: { [string]: number }, peak: number)
	for key, list in led do
		local hit = hits[key]
		local floor = if hit ~= nil then hit * peak else 0
		for i, value in list do
			if value < floor then
				list[i] = floor
			end
		end
	end
end

-- the levels shown: pattern's on the walls it holds, led's on the rest, in the handle's reused map when both are given
local function levelsShown(
	s: Strips,
	led: { [string]: { number } }?,
	pattern: { [string]: { number } }?
): { [string]: { number } }?
	if led == nil then
		return pattern
	elseif pattern == nil then
		return led
	end
	local joined = s.joined
	table.clear(joined)
	for key, list in led do
		joined[key] = list
	end
	for key, list in pattern do
		joined[key] = list
	end
	return joined
end

function StadiumStrips.write(
	s: Strips,
	led: { [string]: { number } }?,
	share: number?,
	accent: string?,
	t: number,
	steady: boolean,
	level: number,
	hits: { [string]: number }?,
	pattern: { [string]: { number } }?,
	tints: { [string]: { string } }?
)
	if not s.written then
		s.written = true
		warnEmpty(s)
	end
	local look = s.deps.look
	local shown = level
	if hits ~= nil then
		shown = VenueLevel.lifted(level, VenueLevel.most(hits), look.ledKnee)
		if led ~= nil then
			raise(led, hits, look.ledPeak)
		end
	end
	ClubRigLed.show(s.shown, look, t, false, steady, shown, levelsShown(s, led, pattern))
	writeColours(s, share, accent, tints)
end

-- the walls write shows while keys are held: every wall but theirs, made again only for other keys
local function hold(s: Strips, keys: { [string]: boolean })
	if s.holdKeys ~= keys then
		local shown: { Wall } = {}
		for _, wall in s.walls do
			if keys[wall.key] ~= true then
				table.insert(shown, wall)
			end
		end
		s.holdKeys, s.holdShown = keys, shown
	end
	s.held, s.shown, s.breathAt = keys, s.holdShown, nil
end

function StadiumStrips.breathe(s: Strips, keys: { [string]: boolean }, level: number)
	if s.held ~= keys then
		hold(s, keys)
	end
	if s.breathAt == level then
		return
	end
	s.breathAt = level
	local bound = s.bound
	for _, wall in s.walls do
		if keys[wall.key] == true then
			for _, q in wall.panels do
				q.part.Transparency = breathT(bound[q.part].built, level)
			end
		end
	end
end

function StadiumStrips.breathLevel(t: number, breath: Breath): number
	local swing = (1 - math.cos(TURN * t / breath.Period)) / 2
	return breath.Low + (breath.High - breath.Low) * math.round(swing * breath.Steps) / breath.Steps
end

function StadiumStrips.breathing(s: Strips): boolean
	return s.held ~= nil
end

function StadiumStrips.endBreath(s: Strips)
	local held = s.held
	if held == nil then
		return
	end
	s.held, s.shown, s.breathAt = nil, s.walls, nil
	local bound = s.bound
	for _, wall in s.walls do
		if held[wall.key] == true then
			for _, q in wall.panels do
				q.part.Transparency = bound[q.part].built
			end
		end
	end
end

function StadiumStrips.rest(s: Strips)
	s.held, s.shown, s.breathAt = nil, s.walls, nil
	for part in s.bound do
		restore(part, s.bound[part])
	end
end

function StadiumStrips.counts(s: Strips): (number, number)
	local parts, runs = 0, 0
	for _ in s.bound do
		parts += 1
	end
	for _ in s.runs do
		runs += 1
	end
	return parts, runs
end

return table.freeze(StadiumStrips)
