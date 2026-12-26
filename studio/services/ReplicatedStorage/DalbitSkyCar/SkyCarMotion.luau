--!strict
-- One sky car's motion and moving parts on each client (brief 68 items 54-59; docs/detail-notes/68/runtime.md "The cars"
-- and "The path"). The car's attributes (SkyCarNames.Attr, written by the server) are followed as they change. Each frame
-- (SkyCarClient's render step, before the camera's) the car is posed and its parts set:
--   - flying (State Flying or Returning with a flight): Root placed at SkyCarPath.pose of the plan made once per
--     flight from From, To, FromClimb, ToClimb, VerticalOnly, Start and RestAt's look (the start heading: the server plans from the
--     same CFrame it writes there), at workspace:GetServerTimeNow() - Start;
--   - otherwise: Root placed at RestAt raised by SkyCarPose's hover, facing RestAt's flat look. Without RestAt the car
--     stays where the server put it, warned once;
--   - a flight's steer-round (brief 69 item 17): Root raised by SkyCarSteer.offset at the server clock, from the car's
--     Steer and SteerAt (read together when SteerAt changes; the ease before the latest kept until the latest starts),
--     the offset the server's SkyCarSteering poses its own car by;
--   - piloted (the car's Piloted attribute set, brief 69): Root is never written; physics, driven by the pilot's
--     client (SkyCarPilot), moves it, and the frame's car.cframe is Root's CFrame. The parts below are still set, on
--     every client, from look.flown (SkyCarFlown's reading of Root's AssemblyLinearVelocity, look and SkyCarProbe's
--     height past the car and its seated characters, with Kit.SkyCar.Flight's thresholds; SkyCarPose's flown targets):
--     the legs fold down as it lands, the doors open when landed or stopped low, the glows rise with speed. When
--     Piloted clears the rules above pose Root again, so the server writes RestAt (and a resting State) for the pose
--     the car is left in before it clears the pilot, or the car would snap back to its last rest; the hover held at 0
--     while piloted (SkyCarPose) keeps that first rest pose where the car was;
--   - the car is one assembly on Root (SkyCarBuild.assemble, on the server at spawn): Root is the one part written, its
--     CFrame set to the frame's pose (when it differs from what Root holds, the server's replicated pose included), and
--     every other part follows its joint, so no server update can draw the car split;
--   - the car's one SkyCarPose Levels (settled when first seen, then step) applied to the car's names
--     (SkyCarNames.Part). Each rig (a Model, a child of the car, carrying SkyCarNames.Attr.Rig* in Root's frame) is
--     moved by its Motor6D from Root (SkyCarNames.joint(rig), in the car's SkyCarNames.Joint.Folder): its C0 is the
--     built C0 (read from the joint at track; the server never changes it) times the level's move, written when the
--     level changes: each door turned about RigAxis by doorOpen times its RigOpenDeg, each pod by its signed swivels[i]
--     times its RigRangeDeg, and each leg slid along its RigAxis by legsUp times its RigTravel (level 0 is the built
--     pose: the doors shut, the legs down, the pods straight down), each by SkyCarNames' sign rule as the attributes
--     give it. The built C0 sits at the rig's RigPoint unturned (SkyCarBuild), so the turn about C0's axis is the turn
--     about RigPoint and RigAxis in Root's frame. C0, not Transform: the move is the joint's own pose, written only
--     when the level changes and never reset by anything, and C0 is what the server's built joint holds. Each door's
--     gas struts (Part.Doors[i].Struts, outside the rig, each on its own Motor6D from Root) run from StrutFrom to
--     StrutTo turned with the door (SkyCarRig): the joint's C0 re-aimed and the part re-sized (length along X) only
--     when the door's level differs from the one they were last aimed at (at track, and each frame the door moves).
--     Each seat's Belt
--     and Buckle fade with belts[i] (the recipes give a belt no rig: it shows buckled and hides unbuckled), each pod's
--     Glow with the glow and Part.Cruise[i]'s Glow with thrust[i]: level 1 is its built look (transparency
--     1 - level * (1 - built), its Light at level times its built brightness). The pad being landed on at padGlow:
--     chosen in the descent (SkyCarPadLights.nearest To, taken only when its lights' centre is nearer To than From, so
--     lights not yet streamed in never light the pad the car left; tried each frame of the descent until one is taken),
--     and let go once the glow is back at 0 after the descent, so a later car landing there has it alone.
--   - the trim (brief 69 items 36, 37, 64, 72): each lamp's Head and Tail and the landing light's Lens fade between
--     transparency 1 and their LitTransparency attribute by levels.lamps (SkyCarPose.lampTargets), their light's
--     Brightness level times its built one and Enabled above level 0, no colour written; look.lamp is read from the
--     car's attributes each frame (Owner marks a player's car, Piloted its seated pilot, Tail the plate end, a
--     scripted flight of a player car its drop-in or fly-off, the height SkyCarProbe's while piloted else the path's).
--     Each plate's Gui is Enabled while its end is lit; its Word is the Plate attribute and its Pilot the Owner's
--     DisplayName in its own case (PilotFit shrinks a long one)
--   - Start may lie ahead of the server clock (the server waits for the parked car to settle at HoverLow): until then
--     the car keeps its rest pose, with no motion.
-- A part or joint a frame would leave where it is is not written. The per-car records, the Look and the Levels are made
-- once, so the frame's own work allocates no tables; SkyCarPath.pose returns its Pose and Motion records per call (the
-- pure path's API). A part, rig or joint that is missing (the car's build lacks it), or a rig lacking its attributes, is
-- left out, warned once per car: that rig or strut stays where its joint holds it.
--   SkyCarMotion.track(model, cfg, lights, now) -> Car?   nil (warned) for a car with no Root; cfg is Kit.SkyCar
--                                                          (its Flight read for a piloted car's look)
--   SkyCarMotion.step(car, now)                            the frame's pose and parts; now is the server clock
--   car.cframe: CFrame       Root's pose this frame (the camera's car frame)
--   car.levels               the frame's SkyCarPose.Levels (the sound's levels)
--   car.look.state           the car's state
--   SkyCarMotion.arrivesAt(car) -> number?                the server clock this flight touches down at: its Start
--                                                          plus its plan's duration (SkyCarPath.duration), both from
--                                                          the car's attributes; nil while it has no flight
--   SkyCarMotion.destroy(car)                              its connections ended; its pad light back at rest; each
--                                                          rig's joint back at its built C0, so a later track reads it
-- Types: Car.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarMotion. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau.
local Players = game:GetService("Players")
local Scope = require("../DalbitShared/Scope")
local SkyCarPilotNames = require("./SkyCarPilotNames")
local SkyCarFlight = require("./SkyCarFlight")
local SkyCarFlown = require("./SkyCarFlown")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPadLights = require("./SkyCarPadLights")
local SkyCarPath = require("./SkyCarPath")
local SkyCarPose = require("./SkyCarPose")
local SkyCarProbe = require("./SkyCarProbe")
local SkyCarRig = require("./SkyCarRig")
local SkyCarSteer = require("./SkyCarSteer")
local SkyCarTypes = require("./SkyCarTypes")
local SkyCarVec = require("./SkyCarVec")

-- Kit.SkyCar with its Flight: the pure modules' Config, the flight thresholds and the probe's values
type Config = SkyCarTypes.Config & { Flight: SkyCarFlight.Config & SkyCarProbe.Config }
type CarState = SkyCarTypes.CarState
type Pad = SkyCarTypes.Pad

-- a part a level fades: its built Transparency at level 1, unseen at 0; its Light's brightness with it
-- (switches: its light's Enabled follows the level above 0)
type Fade = { part: BasePart, built: number, light: Light?, bright: number, switches: boolean }
-- a lamp: its end (SkyCarNames.thrusterEnd's) and the fades of its Head and Tail
type LampFade = { end_: number, head: Fade?, tail: Fade? }
-- a plate at an end: its Gui and the labels it shows the plate's word and the pilot's name on
type PlateGui = { end_: number, gui: SurfaceGui, word: TextLabel, pilot: TextLabel }
-- a door's gas strut: its part and Motor6D from Root, its two ends in Root's frame (to at the door's level 0), its built
-- thickness, and the door level it was last aimed at (nil: not yet aimed)
type Strut = { part: BasePart, joint: Motor6D, from: Vector3, to: Vector3, built: Vector3, aimed: number? }
-- a rig: its Motor6D from Root and that joint's built C0; per level it turns about axis by range degrees (a hinge or a
-- swivel: turns) or slides along axis by range studs; the level its C0 was last set for (nil: not yet set)
type Rig = {
	joint: Motor6D,
	built: CFrame,
	point: Vector3,
	axis: Vector3,
	range: number,
	turns: boolean,
	struts: { Strut },
	level: number?,
}

export type Car = {
	model: Model,
	root: BasePart,
	cfg: Config,
	lights: SkyCarPadLights.Lights,
	-- ends its connections: a closure over its Scope, so no Scope type crosses a module's API
	clean: () -> (),
	seats: { [number]: Seat },
	belts: { [number]: { Fade } },
	doors: { Rig },
	legs: { Rig },
	pods: { [number]: Rig },
	podGlows: { Fade },
	cruiseGlows: { [number]: Fade },
	lamps: { LampFade },
	landing: Fade?,
	plates: { PlateGui },
	-- the lamp inputs (look.lamp), made once, and the plate's texts as last set (nil: not yet set)
	lamp: SkyCarPose.Lamp,
	texts: { word: string?, pilot: string? },
	look: SkyCarPose.Look,
	levels: SkyCarPose.Levels,
	plan: SkyCarPath.Plan?,
	start: number,
	rest: CFrame?,
	cframe: CFrame,
	pad: SkyCarPadLights.Group?,
	-- this flight's touchdown points, and whether its landing pad's lights are chosen
	landFrom: Vector3?,
	landTo: Vector3?,
	padChosen: boolean,
	-- a player pilots it (the Piloted attribute set, brief 69): physics moves Root, so the frame never writes it
	piloted: boolean,
	-- a piloted car's reading (look.flown while piloted), its probe (made when first piloted) and the frame's velocity
	-- and look, made once
	flown: SkyCarFlown.Flown,
	probe: RaycastParams?,
	vel: SkyCarTypes.Vec,
	facing: SkyCarTypes.Vec,
	-- the flight's steer-round: the latest ease and the one before it (SkyCarSteer)
	steer: SkyCarSteer.Ease?,
	steerPrev: SkyCarSteer.Ease?,
	warned: { [string]: boolean },
}

local MODULE = "SkyCarMotion"
local ATTR, PART, CLASS, STATE = SkyCarNames.Attr, SkyCarNames.Part, SkyCarNames.Class, SkyCarNames.State
local JOINT = SkyCarNames.Joint
local OCCUPANT = "Occupant" -- the Seat property followed
local GUI, LABEL = SkyCarNames.Class.SurfaceGui, SkyCarNames.Class.TextLabel -- the plate's classes
local OWNER, PLATE, TAIL = SkyCarPilotNames.Attr.Owner, SkyCarPilotNames.Attr.Plate, SkyCarPilotNames.Attr.Tail
local TAIL_DEFAULT = SkyCarNames.thrusterEnd(#PART.Cruise) -- the tail end before the server writes one
-- the car states that fly a path
local FLIES: { [string]: boolean } = { [STATE.Flying] = true, [STATE.Returning] = true }
local KNOWN: { [string]: CarState } = {
	[STATE.Docked] = STATE.Docked,
	[STATE.Boarding] = STATE.Boarding,
	[STATE.Holding] = STATE.Holding,
	[STATE.Flying] = STATE.Flying,
	[STATE.Landed] = STATE.Landed,
	[STATE.Returning] = STATE.Returning,
}

local SkyCarMotion = {}

local function warnOnce(car: Car, what: string)
	if not car.warned[what] then
		car.warned[what] = true
		warn(MODULE .. ": " .. car.model:GetFullName() .. " " .. what)
	end
end

-- a piece by its whole Name, anywhere in the car (SkyCarNames.Part: every Name is unique in a car)
local function find(model: Model, name: string): Instance?
	return model:FindFirstChild(name, true)
end

local function cframeAttr(inst: Instance, name: string): CFrame?
	local v = inst:GetAttribute(name)
	return if typeof(v) == "CFrame" then v else nil
end

local function numberAttr(inst: Instance, name: string): number?
	local v = inst:GetAttribute(name)
	return if type(v) == "number" then v else nil
end

local function vectorAttr(inst: Instance, name: string): Vector3?
	local v = inst:GetAttribute(name)
	return if typeof(v) == "Vector3" then v else nil
end

-- the fade of the part named name, or nil (warned) where the car lacks it
local function fadeOf(car: Car, name: string): Fade?
	local part = find(car.model, name)
	if part == nil or not part:IsA(CLASS.BasePart) then
		warnOnce(car, "has no " .. name)
		return nil
	end
	local p = part :: BasePart
	local light = p:FindFirstChildWhichIsA(CLASS.Light) :: Light?
	return {
		part = p,
		built = p.Transparency,
		light = light,
		bright = if light ~= nil then light.Brightness else 0,
		switches = false,
	}
end

-- the fade of a lamp part built unlit: its level 1 is the transparency its LitTransparency attribute holds, its light
-- switched on above level 0
local function litFadeOf(car: Car, name: string): Fade?
	local fade = fadeOf(car, name)
	if fade == nil then
		return nil
	end
	local lit = numberAttr(fade.part, ATTR.LitTransparency)
	if lit == nil then
		warnOnce(car, name .. " has no " .. ATTR.LitTransparency)
		return nil
	end
	fade.built, fade.switches = lit, true
	return fade
end

-- the car's plates (their Guis and labels), left out (warned) where the car lacks one: a template built before the trim
local function readPlates(car: Car)
	for i, names in PART.Plates do
		local gui, word, pilot = find(car.model, names.Gui), find(car.model, names.Word), find(car.model, names.Pilot)
		if gui ~= nil and gui:IsA(GUI) and word ~= nil and word:IsA(LABEL) and pilot ~= nil and pilot:IsA(LABEL) then
			table.insert(car.plates, {
				end_ = SkyCarNames.thrusterEnd(i),
				gui = gui :: SurfaceGui,
				word = word :: TextLabel,
				pilot = pilot :: TextLabel,
			})
		else
			warnOnce(car, "has no " .. names.name .. " screen")
		end
	end
end

local function readLamps(car: Car)
	for _, names in PART.Lamps do
		table.insert(
			car.lamps,
			{ end_ = names.End, head = litFadeOf(car, names.Head), tail = litFadeOf(car, names.Tail) }
		)
	end
	local landing = PART.Landing
	car.landing = litFadeOf(car, landing.Lens)
end

-- the Motor6D named for the rig or strut name in the car's joints, or nil (warned) where the car lacks it
local function jointOf(car: Car, name: string): Motor6D?
	local joints = car.model:FindFirstChild(JOINT.Folder)
	local found = if joints ~= nil then joints:FindFirstChild(SkyCarNames.joint(name)) else nil
	if found == nil or not found:IsA(CLASS.Motor6D) then
		warnOnce(
			car,
			"has no " .. SkyCarNames.joint(name) .. " in its " .. JOINT.Folder .. "; " .. name .. " stays put"
		)
		return nil
	end
	return found :: Motor6D
end

-- the rig named name with its range in rangeAttr, or nil (warned) where the car lacks it, its attributes or its joint
local function rigOf(car: Car, name: string, rangeAttr: string, turns: boolean): Rig?
	local inst = car.model:FindFirstChild(name)
	if inst == nil or not inst:IsA(CLASS.Model) then
		warnOnce(car, "has no " .. name .. " rig; it does not move")
		return nil
	end
	local model = inst :: Model
	local axis, range = vectorAttr(model, ATTR.RigAxis), numberAttr(model, rangeAttr)
	local point = if turns then vectorAttr(model, ATTR.RigPoint) else Vector3.zero
	if axis == nil or axis.Magnitude < SkyCarVec.TINY or point == nil or range == nil then
		local wants = ATTR.RigAxis .. ", " .. rangeAttr .. (if turns then " and " .. ATTR.RigPoint else "")
		warnOnce(car, "has a " .. name .. " rig without its " .. wants .. "; it does not move")
		return nil
	end
	local joint = jointOf(car, name)
	if joint == nil then
		return nil
	end
	return {
		joint = joint,
		built = joint.C0,
		point = point,
		axis = axis.Unit,
		range = range,
		turns = turns,
		struts = {},
		level = nil,
	}
end

-- the door's gas struts named, each with its two ends, or left out (warned) where the car lacks one or its ends
local function readStruts(car: Car, door: Rig, names: { string })
	for _, name in names do
		local inst = find(car.model, name)
		local from = if inst ~= nil then vectorAttr(inst, ATTR.StrutFrom) else nil
		local to = if inst ~= nil then vectorAttr(inst, ATTR.StrutTo) else nil
		if inst == nil or not inst:IsA(CLASS.BasePart) or from == nil or to == nil then
			warnOnce(
				car,
				"has no " .. name .. " with its " .. ATTR.StrutFrom .. " and " .. ATTR.StrutTo .. "; it stays"
			)
			continue
		end
		local joint = jointOf(car, name)
		if joint == nil then
			continue
		end
		local part = inst :: BasePart
		table.insert(door.struts, { part = part, joint = joint, from = from, to = to, built = part.Size })
	end
end

local function readParts(car: Car)
	for i, names in PART.Seats do
		local seat = find(car.model, names.name)
		if seat ~= nil and seat:IsA(CLASS.Seat) then
			car.seats[i] = seat :: Seat
		else
			warnOnce(car, "has no " .. names.name)
		end
		local fades: { Fade } = {}
		for _, name in { names.Belt, names.Buckle } do
			local fade = fadeOf(car, name)
			if fade ~= nil then
				table.insert(fades, fade)
			end
		end
		car.belts[i] = fades
	end
	for _, names in PART.Doors do
		local door = rigOf(car, names.name, ATTR.RigOpenDeg, true)
		if door ~= nil then
			readStruts(car, door, names.Struts)
			table.insert(car.doors, door)
		end
	end
	for _, names in PART.Legs do
		local leg = rigOf(car, names.name, ATTR.RigTravel, false)
		if leg ~= nil then
			table.insert(car.legs, leg)
		end
	end
	for i, names in PART.Pods do
		local pod = rigOf(car, names.name, ATTR.RigRangeDeg, true)
		if pod ~= nil then
			car.pods[i] = pod
		end
		car.look.axes[i] = if pod ~= nil
			then SkyCarVec.new(pod.axis.X, pod.axis.Y, pod.axis.Z)
			else SkyCarVec.new(0, 0, 0)
		car.look.ranges[i] = if pod ~= nil then pod.range else 0
		local glow = fadeOf(car, names.Glow)
		if glow ~= nil then
			table.insert(car.podGlows, glow)
		end
	end
	for i, names in PART.Cruise do
		local glow = fadeOf(car, names.Glow)
		if glow ~= nil then
			car.cruiseGlows[i] = glow
		end
	end
	-- a template built before the trim has none of it: nothing to follow, and no warning
	if find(car.model, PART.Landing.Lens) ~= nil then
		readLamps(car)
		readPlates(car)
	end
end

-- a pad record for SkyCarPath from a flight attribute's CFrame (its touchdown point and out direction) and climb
local function padOf(id: string, cf: CFrame, climb: number): Pad
	local p, look = cf.Position, cf.LookVector
	return {
		id = id,
		bay = "",
		bayName = "",
		role = "",
		pos = SkyCarVec.new(p.X, p.Y, p.Z),
		out = SkyCarVec.new(look.X, look.Y, look.Z),
		climb = climb,
	}
end

-- the flight's plan, made once per Start; nil while the car does not fly or its flight attributes are incomplete
local function replan(car: Car)
	car.plan = nil
	local model = car.model
	if not FLIES[car.look.state] then
		return
	end
	local from, to = cframeAttr(model, ATTR.From), cframeAttr(model, ATTR.To)
	local fromClimb, toClimb = numberAttr(model, ATTR.FromClimb), numberAttr(model, ATTR.ToClimb)
	local start, rest = numberAttr(model, ATTR.Start), cframeAttr(model, ATTR.RestAt)
	if from == nil or to == nil or fromClimb == nil or toClimb == nil or start == nil or rest == nil then
		warnOnce(car, "flies with its flight attributes incomplete; it stays put")
		return
	end
	local fromPad, toPad = padOf(ATTR.From, from, fromClimb), padOf(ATTR.To, to, toClimb)
	local startLook = SkyCarVec.new(rest.LookVector.X, rest.LookVector.Y, rest.LookVector.Z)
	-- a scripted move of a player car names its own time (FlightTime); every other flight is the fleet's
	local seconds = numberAttr(model, ATTR.FlightTime)
	local verticalOnly = model:GetAttribute(ATTR.VerticalOnly)
	local ok, res = pcall(SkyCarPath.replan, fromPad, toPad, car.cfg, startLook, seconds, verticalOnly)
	if not ok then
		warnOnce(car, "has a flight SkyCarPath refuses (" .. tostring(res) .. "); it stays put")
		return
	end
	car.plan, car.start = res :: SkyCarPath.Plan, start
	car.landFrom, car.landTo, car.padChosen = from.Position, to.Position, false
end

-- the latest steer-round ease from Steer and SteerAt (written in that order), the one it replaces kept until it starts
local function readSteer(car: Car)
	local v, at = car.model:GetAttribute(ATTR.Steer), car.model:GetAttribute(ATTR.SteerAt)
	if typeof(v) ~= "Vector3" or type(at) ~= "number" then
		car.steer, car.steerPrev = nil, nil
		return
	end
	car.steerPrev, car.steer = car.steer, { at = at, from = v.X, rate = v.Y, to = v.Z }
end

-- the probe passes the car and every character seated in it
local function exclude(car: Car)
	local probe = car.probe
	if probe == nil then
		return
	end
	local list: { Instance } = { car.model }
	for _, seat in car.seats do
		local occupant = seat.Occupant
		local character = if occupant ~= nil then occupant.Parent else nil
		if character ~= nil then
			table.insert(list, character)
		end
	end
	probe.FilterDescendantsInstances = list
end

local function readState(car: Car)
	local v = car.model:GetAttribute(ATTR.State)
	local state: CarState? = if type(v) == "string" then KNOWN[v] else nil
	if state == nil then
		warnOnce(car, "has no known " .. ATTR.State .. " (" .. tostring(v) .. "); it keeps " .. car.look.state)
		return
	end
	car.look.state = state
end

local function onAttribute(car: Car, name: string)
	if name == ATTR.State or name == ATTR.Start then
		if name == ATTR.State then
			readState(car)
		end
		replan(car)
	elseif name == ATTR.RestAt then
		car.rest = cframeAttr(car.model, ATTR.RestAt)
	elseif name == ATTR.Near then
		car.look.near = car.model:GetAttribute(ATTR.Near) == true
	elseif name == ATTR.Piloted then
		car.piloted = car.model:GetAttribute(ATTR.Piloted) ~= nil
		car.flown.landed = false
	elseif name == ATTR.SteerAt then
		readSteer(car)
	elseif name == OWNER or name == PLATE then
		car.lamp.player = car.model:GetAttribute(OWNER) ~= nil
		car.texts = {}
	end
end

local function followSeats(car: Car, scope: Scope.Scope)
	for i, seat in car.seats do
		local function sat()
			car.look.seated[i] = if seat.Occupant ~= nil then workspace:GetServerTimeNow() else nil
			exclude(car)
		end
		scope:add(seat:GetPropertyChangedSignal(OCCUPANT):Connect(sat))
		sat()
	end
end

-- the car's probe, made when it is first piloted
local function probeOf(car: Car): RaycastParams
	local probe = car.probe
	if probe ~= nil then
		return probe
	end
	local made = SkyCarProbe.params()
	car.probe = made
	exclude(car)
	return made
end

-- a piloted car's reading from its Root this frame, into look.flown
local function readFlown(car: Car)
	local root = car.root
	local v, l = root.AssemblyLinearVelocity, root.CFrame.LookVector
	local vel, facing = car.vel, car.facing
	vel.x, vel.y, vel.z = v.X, v.Y, v.Z
	facing.x, facing.y, facing.z = l.X, l.Y, l.Z
	local probe = probeOf(car)
	local flight = car.cfg.Flight
	SkyCarFlown.read(car.flown, vel, facing, SkyCarProbe.height(probe, root, flight), flight)
	car.look.flown, car.look.motion = car.flown, nil
end

-- look.lamp for this frame: a player's car (Owner), its pilot seated (Piloted), a scripted drop-in or fly-off (a player
-- car flying a path unpiloted), the tail end and the height over the ground below
local function readLamp(car: Car)
	local lamp, model = car.lamp, car.model
	local tail = model:GetAttribute(TAIL)
	lamp.piloted = car.piloted
	lamp.moving = not car.piloted and FLIES[car.look.state] == true
	local motion = car.look.motion
	lamp.tail = SkyCarPose.tailEndOf(lamp.moving, motion, if type(tail) == "number" then tail else TAIL_DEFAULT)
	lamp.height = if car.piloted then car.flown.height elseif motion ~= nil then motion.height else 0
	car.look.lamp = lamp
end

function SkyCarMotion.track(model: Model, cfg: Config, lights: SkyCarPadLights.Lights, now: number): Car?
	local root = model.PrimaryPart
	if root == nil then
		warn(MODULE .. ": " .. model:GetFullName() .. " has no " .. PART.Root .. " (PrimaryPart); it is left out")
		return nil
	end
	local look: SkyCarPose.Look = {
		state = STATE.Docked,
		motion = nil,
		seated = {},
		near = model:GetAttribute(ATTR.Near) == true,
		axes = {},
		ranges = {},
		now = now,
	}
	local scope = Scope.new()
	local car: Car = {
		model = model,
		root = root,
		cfg = cfg,
		lights = lights,
		clean = function()
			scope:clean()
		end,
		seats = {},
		belts = {},
		doors = {},
		legs = {},
		pods = {},
		podGlows = {},
		cruiseGlows = {},
		lamps = {},
		landing = nil,
		plates = {},
		lamp = {
			player = model:GetAttribute(OWNER) ~= nil,
			piloted = model:GetAttribute(ATTR.Piloted) ~= nil,
			moving = false,
			tail = TAIL_DEFAULT,
			height = 0,
		},
		texts = {},
		look = look,
		levels = SkyCarPose.settled(look, cfg),
		plan = nil,
		start = 0,
		rest = cframeAttr(model, ATTR.RestAt),
		cframe = root.CFrame,
		pad = nil,
		landFrom = nil,
		landTo = nil,
		padChosen = false,
		piloted = model:GetAttribute(ATTR.Piloted) ~= nil,
		flown = SkyCarFlown.new(),
		probe = nil,
		vel = SkyCarVec.new(0, 0, 0),
		facing = SkyCarVec.new(0, 0, 0),
		steer = nil,
		steerPrev = nil,
		warned = {},
	}
	readParts(car)
	readSteer(car)
	readState(car)
	replan(car)
	followSeats(car, scope)
	if car.piloted then
		-- a car first seen piloted settles from its reading, not its resting State
		readFlown(car)
	end
	-- settled again now the parts, state and seats are read
	readLamp(car)
	car.levels = SkyCarPose.settled(look, cfg)
	scope:add(model.AttributeChanged:Connect(function(name: string)
		onAttribute(car, name)
	end))
	return car
end

-- the place a frame leaves as it is: Roblox keeps a part's CFrame in single floats, so an unchanged pose reads back a
-- hair off, far under any visible move (studs, and radians for the turn)
local STILL = 1e-4
-- a strut steeper than this (its direction's up part) takes the X axis, not up, to fix its turn about its length
local STEEP = 0.99

local function setFade(fade: Fade, level: number)
	local t = 1 - level * (1 - fade.built)
	if math.abs(fade.part.Transparency - t) > STILL then
		fade.part.Transparency = t
	end
	local light = fade.light
	if light ~= nil and math.abs(light.Brightness - fade.bright * level) > STILL then
		light.Brightness = fade.bright * level
	end
	if light ~= nil and fade.switches and light.Enabled ~= (level > 0) then
		light.Enabled = level > 0
	end
end

-- a rig's joint at level: its built C0 turned about its axis or slid along it, set when the level changed
local function placeRig(rig: Rig, level: number)
	if rig.level == level then
		return
	end
	rig.level = level
	local move = if rig.turns
		then CFrame.fromAxisAngle(rig.axis, math.rad(level * rig.range))
		else CFrame.new(rig.axis * (level * rig.range))
	rig.joint.C0 = rig.built * move
end

-- a strut's joint C0 (its pose relative to Root) with its door at level: from its fixed end to its door end turned with
-- the door, its length along X; its Size follows the length
local function aim(strut: Strut, door: Rig, level: number)
	local f, t, p, a = strut.from, strut.to, door.point, door.axis
	local tx, ty, tz = SkyCarRig.turn(p.X, p.Y, p.Z, a.X, a.Y, a.Z, level * door.range, t.X, t.Y, t.Z)
	local cx, cy, cz, ux, uy, uz, length = SkyCarRig.span(f.X, f.Y, f.Z, tx, ty, tz)
	local along = Vector3.new(ux, uy, uz)
	local ref = if math.abs(uy) < STEEP then Vector3.yAxis else Vector3.xAxis
	local side = along:Cross(ref).Unit
	strut.joint.C0 = CFrame.fromMatrix(Vector3.new(cx, cy, cz), along, side:Cross(along), side)
	strut.aimed = level
	local size = Vector3.new(length, strut.built.Y, strut.built.Z)
	if not strut.part.Size:FuzzyEq(size, STILL) then
		strut.part.Size = size
	end
end

-- a door's struts at level: aimed again only when the level moved since
local function placeStruts(door: Rig, level: number)
	for _, strut in door.struts do
		if strut.aimed ~= level then
			aim(strut, door, level)
		end
	end
end

-- Root's pose in flight this frame, and the look's motion; nil (no motion) while the car does not fly
local function flightPose(car: Car, now: number): CFrame?
	local plan = car.plan
	if plan == nil or not FLIES[car.look.state] or now < car.start then
		car.look.motion = nil
		return nil
	end
	local p, motion = SkyCarPath.pose(plan, now - car.start)
	car.look.motion = motion
	local pos, look, up = p.pos, p.look, p.up
	local back = Vector3.new(-look.x, -look.y, -look.z)
	local upV = Vector3.new(up.x, up.y, up.z)
	local lift = SkyCarSteer.offset(car.steer, car.steerPrev, car.start, now, car.cfg)
	return CFrame.fromMatrix(Vector3.new(pos.x, pos.y + lift, pos.z), upV:Cross(back), upV, back)
end

-- Root's pose parked: the rest pad's, raised by the hover
local function restPose(car: Car): CFrame
	local rest = car.rest
	if rest == nil then
		warnOnce(car, "has no " .. ATTR.RestAt .. "; it stays where the server put it")
		return car.root.CFrame
	end
	local flat = Vector3.new(rest.LookVector.X, 0, rest.LookVector.Z)
	local at = rest.Position + Vector3.yAxis * car.levels.hover
	if flat.Magnitude < SkyCarVec.TINY then
		return CFrame.new(at) * rest.Rotation
	end
	return CFrame.lookAt(at, at + flat)
end

-- a label's text, written when it differs
local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

-- the plates' Word (the Plate attribute) and Pilot (the Owner's DisplayName, its own case), set again until the owner
-- is known (their Player may not have replicated yet), and each Gui enabled while its end is lit
local function updatePlates(car: Car)
	local word, owner = car.model:GetAttribute(PLATE), car.model:GetAttribute(OWNER)
	local player = if type(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
	local name = if player ~= nil then player.DisplayName else nil
	local texts = car.texts
	if type(word) == "string" and texts.word ~= word then
		texts.word = word
		for _, plate in car.plates do
			setText(plate.word, word)
		end
	end
	if name ~= nil and texts.pilot ~= name then
		texts.pilot = name
		for _, plate in car.plates do
			setText(plate.pilot, name)
		end
	end
	local lit = car.levels.lamps.plate
	for _, plate in car.plates do
		local on = lit[plate.end_] == true
		if plate.gui.Enabled ~= on then
			plate.gui.Enabled = on
		end
	end
end

local function applyLamps(car: Car)
	local lamps = car.levels.lamps
	for _, lamp in car.lamps do
		if lamp.head ~= nil then
			setFade(lamp.head, lamps.head[lamp.end_])
		end
		if lamp.tail ~= nil then
			setFade(lamp.tail, lamps.tail[lamp.end_])
		end
	end
	if car.landing ~= nil then
		setFade(car.landing, lamps.landing)
	end
end

local function applyParts(car: Car)
	local levels = car.levels
	for i, fades in car.belts do
		for _, fade in fades do
			setFade(fade, levels.belts[i])
		end
	end
	for _, door in car.doors do
		placeRig(door, levels.doorOpen)
		placeStruts(door, levels.doorOpen)
	end
	for _, leg in car.legs do
		placeRig(leg, levels.legsUp)
	end
	for i, pod in car.pods do
		placeRig(pod, levels.swivels[i])
	end
	for _, glow in car.podGlows do
		setFade(glow, levels.glow)
	end
	for i, glow in car.cruiseGlows do
		setFade(glow, levels.thrust[i])
	end
	applyLamps(car)
	updatePlates(car)
end

-- the landing pad's lights: chosen in the descent, at padGlow, let go once back at 0 after it
local function updatePad(car: Car)
	local motion = car.look.motion
	local descending = motion ~= nil and motion.phase == SkyCarPath.Phase.Descent
	local from, to = car.landFrom, car.landTo
	if descending and not car.padChosen and from ~= nil and to ~= nil then
		local group, centre = SkyCarPadLights.nearest(car.lights, to)
		if group ~= nil and centre ~= nil and (centre - to).Magnitude < (centre - from).Magnitude then
			local old = car.pad
			if old ~= nil and old ~= group then
				SkyCarPadLights.set(car.lights, old, 0)
			end
			car.pad, car.padChosen = group, true
		end
	end
	local pad = car.pad
	if pad == nil then
		return
	end
	SkyCarPadLights.set(car.lights, pad, car.levels.padGlow)
	if not descending and car.levels.padGlow == 0 then
		car.pad = nil
	end
end

function SkyCarMotion.step(car: Car, now: number)
	local look = car.look
	look.now = now
	-- the flight's motion first, so the levels follow this frame's phase; the parked pose reads the stepped hover
	local flight: CFrame? = nil
	if car.piloted then
		readFlown(car)
	else
		look.flown = nil
		flight = flightPose(car, now)
	end
	readLamp(car)
	SkyCarPose.step(car.levels, look, car.cfg)
	local root = car.root
	if car.piloted then
		-- a piloted car: physics (its pilot's drive) moves Root; the frame reads it for the camera and the sound
		car.cframe = root.CFrame
	else
		local cf = if flight ~= nil then flight else restPose(car)
		car.cframe = cf
		-- the one part written: the assembly follows Root
		if not root.CFrame:FuzzyEq(cf, STILL) then
			root.CFrame = cf
		end
	end
	applyParts(car)
	updatePad(car)
end

function SkyCarMotion.arrivesAt(car: Car): number?
	local plan = car.plan
	if plan == nil or not FLIES[car.look.state] then
		return nil
	end
	return car.start + SkyCarPath.duration(plan)
end

function SkyCarMotion.destroy(car: Car)
	car.clean()
	for _, list in { car.doors, car.legs, car.pods } do
		for _, rig in list do
			rig.joint.C0 = rig.built
		end
	end
	local pad = car.pad
	if pad ~= nil then
		SkyCarPadLights.set(car.lights, pad, 0)
	end
end

return table.freeze(SkyCarMotion)
