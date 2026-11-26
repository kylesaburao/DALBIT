--!strict
-- CoordVenueHeads: the pattern slot's head aims (brief 85 item 5), for CoordVenue on each client. While the Heads layer
-- plays a plan with a HeadPlan, each head aims at its current look's pose (HeadLooks.pose) and changes look on the plan's
-- bar lines, as CoordResolve schedules them (LayerOut.headLook, headNext, headLandBeat, headWindow). Each change is timed
-- once by MovePlan.decide over the heads' two ends (HeadLooks.ends from the pose each head shows) under the heads'
-- manifest limits, at the tempo of the window's beats: from the decision's start beat to the landing beat each head's
-- pan and tilt follow Motion's rest-to-rest quintic (Motion.smooth5) from one end to the other, so a Sweep or Glide
-- lands lit on the bar line, a Dark move is dark from its start to its landing (the time it needs), and a Snap holds its
-- look to the line and then takes the next. The heads' owners slew to these aims under their own limits (FixturePose at
-- the stadium, ClubRig in ECLIPSE) at the full manifest caps (speed share FULL_SPEED), the caps the planner timed.
-- A lit move MovePlan can't fit its window turns dark, warned once per change (brief 85 item 16: reported, never
-- darkened silently); a head whose look is out of its reach, or with no limits, keeps the session's aim, warned once.
-- A move the beat map gives no tempo for (its window past the map's end) holds the current look, warned once.
-- Handovers (the spec's "only a change between unrelated looks at a section line is made dark, in the time that move
-- needs", docs/detail-notes/85-coordinated-firing/INDEX.md item 6): when a frame's aims turn a head's beam farther from
-- the one it showed the frame before than its caps can over the frame's time (a pattern or stage line between looks no
-- planned move joins), the heads go dark from that frame for the time the move needs at the caps (MovePlan's Dark
-- decision over every head's two ends) while each aim follows the quintic from the pose it showed to the schedule's,
-- and come up on the new aim. When the slot takes the heads (a session's start, a join mid-track, the first pattern
-- after none) the pose they show is the session's, unknown here: they go dark for the time the farthest move needs
-- (each head from the pan half a turn away and the tilt end farther from its aim) and aim at the schedule's at once.
-- With no looks (setLooks not called, or nil), no plan or no heads plan, nothing is driven and the session's aims show;
-- a planned change stays cached through such a frame (CoordVenue steps with none first each frame).
-- API:
--   CoordVenueHeads.new(fixtures, warn) -> State
--     fixtures the heads' manifest fixtures (head n the manifest's fixture n, the Heads layer's index n)
--   CoordVenueHeads.setLooks(s, looks?)
--     the venue's looks (HeadLooks.build's value over the same heads; nil: none, the session's aims)
--   CoordVenueHeads.step(s, layer?, map?, beat)
--     this frame's aims from the Heads layer (nil, inactive or without heads: none) at track beat beat on the track's
--     beat map (nil: none). Once a frame, before apply and level
--   CoordVenueHeads.apply(s, n, intent)
--     head n's aim (pan, tilt, speed) on intent when this frame drives it, and its intensity 0 while a move is dark
--   CoordVenueHeads.level(s, level) -> number
--     a head's level this frame: 0 while a move is dark, else level
--   CoordVenueHeads.overMoment(frame, momentOn, momentAge) -> boolean
--     whether the slot's heads stand over a special moment's this frame (brief 85, the director's ruling on the Play's
--     case 9): through the moment's lead (before its drop: momentOn false, its age held at 0) and through a stage the
--     Heads layer leads (BURST's hit), so RISER's black beat and BURST's white hit show; from the next stage, and through
--     the ease after it, the moment takes the heads. frame the slot's (nil: no pattern, false); the moment's own parts
--     other than the heads run whatever this says
--   s.active, s.dark: whether this frame drives the aims, and whether a move or a handover is dark now
-- Allocation: per look change and per handover (the ends and the decision), none per frame. State: each State's own.
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_venue_heads.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.CoordVenueHeads. Mirror of studio/club/client/CoordVenueHeads.luau.
local BeatMap = require("./Show/BeatMap")
local CoordNames = require("./Show/Coord/CoordNames")
local CoordResolve = require("./Show/Coord/CoordResolve")
local CoordTypes = require("./Show/Coord/CoordTypes")
local HeadLooks = require("./Show/Coord/HeadLooks")
local Motion = require("./Show/Motion")
local MovePlan = require("./Show/Coord/MovePlan")
local ShowTypes = require("./Show/ShowTypes")

type Fixture = ShowTypes.Fixture
type RestPose = ShowTypes.RestPose
type Limits = ShowTypes.Limits
type LookName = CoordNames.HeadLookName
type Looks = { [LookName]: CoordTypes.HeadLook }

local MODULE = "CoordVenueHeads"
local MOVE = CoordNames.Move
-- the share of the manifest's caps a driven head slews at: all of them, the caps MovePlan timed the move under
local FULL_SPEED = 1
-- the tempo of a move with no window is the beat before its landing
local ONE_BEAT = 1
-- a change is the one cached while its landing beat moves less than this (frame-to-frame rounding of the resolver's
-- clock), far under one beat
local SAME_LANDING = 1 / 2
local NO_REACH = "a head can't reach its look's target or has no limits; it keeps the session's aim"
local DOWNGRADED = "a lit head move doesn't fit its window at the heads' caps; it is made dark"
local NO_TEMPO = "the beat map gives no tempo at a head move's window; the heads hold their current look"
-- a head's beam may turn from the one it showed by what its caps allow over the frame's time and this much float noise
-- (radians) before the change counts as a handover
local JUMP_SLACK = 1e-6
-- the farthest a head's pan is from its aim the short way: half a turn
local HALF_TURN = math.pi

-- one look change: the plan and looks it is for, its landing, the decision and each head's two ends (none: not moved)
type Change = {
	plan: CoordTypes.HeadPlan,
	from: LookName,
	to: LookName,
	landBeat: number,
	decision: CoordTypes.MoveDecision,
	start: { [number]: RestPose },
	finish: { [number]: RestPose },
}

-- the held look's poses: the plan's look and each head's pose (none: out of reach)
type Held = { look: LookName, poses: { [number]: RestPose } }

-- a handover made dark: from its start beat to its landing, each head moves from start (nil: the session's pose,
-- unknown; the head aims at the schedule's at once) to the schedule's aim
type Cut = { startBeat: number, landBeat: number, start: { [number]: RestPose } }

export type State = {
	fixtures: { Fixture },
	warn: (message: string) -> (),
	looks: Looks?,
	active: boolean,
	dark: boolean,
	-- each head's aim this frame (shown[n] false: the session's), and the last aim shown (a move's branch hint)
	pan: { number },
	tilt: { number },
	shown: { boolean },
	change: Change?,
	held: Held?,
	warned: { [string]: boolean },
	-- the aims the last driven frame showed (lastShown[n] false: none), that frame's beat, and the beat of the frame
	-- before this one with whether it drove (CoordVenue steps twice a frame, first with no layer, on one beat)
	lastPan: { number },
	lastTilt: { number },
	lastShown: { boolean },
	frameBeat: number?,
	driven: boolean,
	prevBeat: number?,
	prevDriven: boolean,
	cut: Cut?,
}

local CoordVenueHeads = {}

function CoordVenueHeads.new(fixtures: { Fixture }, warn: (message: string) -> ()): State
	local n = #fixtures
	return {
		fixtures = fixtures,
		warn = warn,
		looks = nil,
		active = false,
		dark = false,
		pan = table.create(n, 0),
		tilt = table.create(n, 0),
		shown = table.create(n, false),
		change = nil,
		held = nil,
		warned = {},
		lastPan = table.create(n, 0),
		lastTilt = table.create(n, 0),
		lastShown = table.create(n, false),
		frameBeat = nil,
		driven = false,
		prevBeat = nil,
		prevDriven = false,
		cut = nil,
	}
end

local function warnOnce(s: State, reason: string, detail: string)
	local key = reason .. detail
	if s.warned[key] == nil then
		s.warned[key] = true
		s.warn(MODULE .. ": " .. reason .. " (" .. detail .. ")")
	end
end

function CoordVenueHeads.setLooks(s: State, looks: Looks?)
	s.looks, s.change, s.held, s.cut = looks, nil, nil, nil
end

-- head n's last shown pose, the branch a new pose turns from (nil: none yet)
local function previous(s: State, n: number): RestPose?
	return if s.shown[n] then { pan = s.pan[n], tilt = s.tilt[n] } else nil
end

local function show(s: State, n: number, pose: RestPose?)
	if pose == nil then
		s.shown[n] = false
	else
		s.pan[n], s.tilt[n], s.shown[n] = pose.pan, pose.tilt, true
	end
end

-- the poses of a held look, made once per look
local function heldOf(s: State, looks: Looks, name: LookName): Held
	local held = s.held
	if held ~= nil and held.look == name then
		return held
	end
	local poses: { [number]: RestPose } = {}
	for n, fixture in s.fixtures do
		local pose = HeadLooks.pose(looks[name], n, fixture, previous(s, n))
		if pose ~= nil then
			poses[n] = pose
		else
			warnOnce(s, NO_REACH, fixture.id .. " " .. name)
		end
	end
	local made = { look = name, poses = poses }
	s.held = made
	return made
end

-- the seconds a beat over the window's beats before landBeat on map
local function periodOf(map: BeatMap.BeatMap, landBeat: number, windowBeats: number): number?
	local beats = if windowBeats > 0 then windowBeats else ONE_BEAT
	local t0, t1 = BeatMap.timeAt(map, landBeat - beats), BeatMap.timeAt(map, landBeat)
	if t0 == nil or t1 == nil or not (t1 > t0) then
		return nil
	end
	return (t1 - t0) / beats
end

-- a change planned once: each head's ends from the pose it shows, timed by MovePlan over the heads that have both
local function plan(
	s: State,
	looks: Looks,
	layer: CoordResolve.LayerOut,
	heads: CoordTypes.HeadPlan,
	from: LookName,
	to: LookName,
	period: number
): Change
	local start: { [number]: RestPose }, finish: { [number]: RestPose } = {}, {}
	local a: { RestPose }, b: { RestPose }, limits: { Limits } = {}, {}, {}
	for n, fixture in s.fixtures do
		local p, q = HeadLooks.ends(looks[from], looks[to], n, fixture, previous(s, n))
		local l = fixture.limits
		if p ~= nil and q ~= nil and l ~= nil then
			start[n], finish[n] = p, q
			table.insert(a, p)
			table.insert(b, q)
			table.insert(limits, l)
		else
			warnOnce(s, NO_REACH, fixture.id .. " " .. from .. " " .. to)
		end
	end
	local kind: CoordNames.MoveKind = layer.headKind or heads.move.kind
	local decision = MovePlan.decide(a, b, limits, kind, layer.headWindow, layer.headLandBeat, period)
	if decision.kind == MOVE.Dark and kind ~= MOVE.Dark then
		warnOnce(s, DOWNGRADED, string.format("%s to %s, %.3f s", from, to, decision.seconds))
	end
	return {
		plan = heads,
		from = from,
		to = to,
		landBeat = layer.headLandBeat,
		decision = decision,
		start = start,
		finish = finish,
	}
end

local function sameChange(c: Change?, heads: CoordTypes.HeadPlan, from: LookName, to: LookName, land: number): boolean
	return c ~= nil and c.plan == heads and c.from == from and c.to == to and math.abs(c.landBeat - land) < SAME_LANDING
end

-- this frame's aims in a change: the from end before its start, the quintic between, dark through a dark move
local function moving(s: State, c: Change, beat: number)
	local d = c.decision
	local span = c.landBeat - d.startBeat
	local u = if span > 0 and beat > d.startBeat then (beat - d.startBeat) / span else 0
	local k = Motion.smooth5(u)
	s.dark = d.kind == MOVE.Dark and beat >= d.startBeat and beat < c.landBeat
	for n in s.fixtures do
		local p, q = c.start[n], c.finish[n]
		if p == nil or q == nil then
			s.shown[n] = false
		else
			s.pan[n], s.tilt[n], s.shown[n] = p.pan + (q.pan - p.pan) * k, p.tilt + (q.tilt - p.tilt) * k, true
		end
	end
end

-- the angle between the beams of two poses, radians: Aim.direction's (sin pan cos tilt, sin tilt, -cos pan cos tilt)
-- of each, worked here so a frame allocates nothing
local function beamAngle(pan0: number, tilt0: number, pan1: number, tilt1: number): number
	local c0, c1 = math.cos(tilt0), math.cos(tilt1)
	local dot = math.sin(pan0) * c0 * math.sin(pan1) * c1
		+ math.sin(tilt0) * math.sin(tilt1)
		+ math.cos(pan0) * c0 * math.cos(pan1) * c1
	return math.acos(math.clamp(dot, -1, 1))
end

-- whether head n's beam this frame is farther from the one it showed last than its caps can turn it over seconds (a
-- pan that turns a beam straight down, or a pose's other branch, moves no beam and is no handover)
local function jumped(s: State, n: number, seconds: number): boolean
	local l = s.fixtures[n].limits
	if l == nil or not s.shown[n] or not s.lastShown[n] then
		return false
	end
	local turn = beamAngle(s.lastPan[n], s.lastTilt[n], s.pan[n], s.tilt[n])
	return turn > math.sqrt(l.panVelocity ^ 2 + l.tiltVelocity ^ 2) * seconds + JUMP_SLACK
end

-- the farthest pose from aim a head can show: the pan half a turn away, the tilt at the end of its range farther off
local function farthest(aim: RestPose, l: Limits): RestPose
	local tilt = if math.abs(l.tiltMax - aim.tilt) > math.abs(aim.tilt - l.tiltMin) then l.tiltMax else l.tiltMin
	return { pan = aim.pan + HALF_TURN, tilt = tilt }
end

-- a dark handover from this frame: from each head's start (known: the pose it showed; unknown: the farthest) to its
-- aim now, landing when the slowest head arrives at the caps (MovePlan's Dark decision)
local function cutFrom(s: State, map: BeatMap.BeatMap, beat: number, known: boolean): Cut?
	local now = BeatMap.timeAt(map, beat)
	local period = periodOf(map, beat + ONE_BEAT, ONE_BEAT)
	if now == nil or period == nil then
		return nil
	end
	local start: { [number]: RestPose } = {}
	local a: { RestPose }, b: { RestPose }, limits: { Limits } = {}, {}, {}
	for n, fixture in s.fixtures do
		local l = fixture.limits
		if s.shown[n] and l ~= nil then
			local aim = { pan = s.pan[n], tilt = s.tilt[n] }
			local from = if known and s.lastShown[n] then { pan = s.lastPan[n], tilt = s.lastTilt[n] } else nil
			if from ~= nil then
				start[n] = from
			end
			table.insert(a, from or farthest(aim, l))
			table.insert(b, aim)
			table.insert(limits, l)
		end
	end
	if #a == 0 then
		return nil
	end
	local d = MovePlan.decide(a, b, limits, MOVE.Dark, 0, beat, period)
	local land = BeatMap.beatAt(map, now + d.seconds)
	if land == nil or not (land > beat) then
		return nil
	end
	return { startBeat = beat, landBeat = land, start = start }
end

-- the handover this frame (the header): a cut begun, kept or ended, then the aims this frame shows remembered
local function handover(s: State, map: BeatMap.BeatMap, beat: number)
	local cut = s.cut
	if cut ~= nil and not (beat >= cut.startBeat and beat < cut.landBeat) then
		cut, s.cut = nil, nil
	end
	if cut == nil then
		local prev = s.prevBeat
		local t0 = if prev ~= nil then BeatMap.timeAt(map, prev) else nil
		local t1 = BeatMap.timeAt(map, beat)
		if not s.prevDriven then
			cut = cutFrom(s, map, beat, false)
		elseif t0 ~= nil and t1 ~= nil and t1 > t0 then
			for n in s.fixtures do
				if jumped(s, n, t1 - t0) then
					cut = cutFrom(s, map, beat, true)
					break
				end
			end
		end
		s.cut = cut
	end
	if cut ~= nil then
		s.dark = true
		local k = Motion.smooth5((beat - cut.startBeat) / (cut.landBeat - cut.startBeat))
		for n, p in cut.start do
			if s.shown[n] then
				s.pan[n] = p.pan + (s.pan[n] - p.pan) * k
				s.tilt[n] = p.tilt + (s.tilt[n] - p.tilt) * k
			end
		end
	end
	s.driven = true
	for n in s.fixtures do
		s.lastPan[n], s.lastTilt[n], s.lastShown[n] = s.pan[n], s.tilt[n], s.shown[n]
	end
end

function CoordVenueHeads.step(s: State, layer: CoordResolve.LayerOut?, map: BeatMap.BeatMap?, beat: number)
	if beat ~= s.frameBeat then
		s.prevBeat, s.prevDriven = s.frameBeat, s.driven
		s.frameBeat, s.driven = beat, false
	end
	s.active, s.dark = false, false
	local looks = s.looks
	local heads = if layer ~= nil and layer.active then layer.heads else nil
	local current = if layer ~= nil then layer.headLook else nil
	if looks == nil or layer == nil or heads == nil or current == nil or map == nil then
		return
	end
	s.active = true
	local nextLook = layer.headNext
	local c = s.change
	if nextLook ~= nil and not sameChange(c, heads, current, nextLook, layer.headLandBeat) then
		local period = periodOf(map, layer.headLandBeat, layer.headWindow)
		if period ~= nil then
			c = plan(s, looks, layer, heads, current, nextLook, period)
			s.change, s.held = c, nil
		else
			warnOnce(s, NO_TEMPO, current .. " " .. nextLook)
			c = nil
		end
	end
	if nextLook ~= nil and c ~= nil then
		moving(s, c, beat)
	else
		s.change = nil
		local held = heldOf(s, looks, current)
		for n in s.fixtures do
			show(s, n, held.poses[n])
		end
	end
	handover(s, map, beat)
end

function CoordVenueHeads.apply(s: State, n: number, intent: ShowTypes.FixtureIntent)
	if not s.active then
		return
	end
	if s.shown[n] then
		intent.pan, intent.tilt, intent.speed = s.pan[n], s.tilt[n], FULL_SPEED
	end
	if s.dark then
		intent.intensity = 0
	end
end

function CoordVenueHeads.level(s: State, level: number): number
	return if s.active and s.dark then 0 else level
end

function CoordVenueHeads.overMoment(frame: CoordResolve.Frame?, momentOn: boolean, momentAge: number): boolean
	if frame == nil then
		return false
	end
	if not momentOn and momentAge <= 0 then
		return true
	end
	return momentOn and table.find(frame.lead, CoordNames.Layer.Heads) ~= nil
end

return table.freeze(CoordVenueHeads)
