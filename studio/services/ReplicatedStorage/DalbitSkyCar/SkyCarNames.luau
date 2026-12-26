--!strict
-- The sky car's names (brief 68; docs/detail-notes/68/runtime.md; docs/ops/architecture.md P2): the one frozen table of
-- every name the sky car owns. Pure Luau with no Roblox API and no Kit, so the offline tests load it. The names other
-- areas share (the pad, seat and post tags, the cars' Workspace folder, and the Bay and Role attributes that pads and
-- posts carry) are Kit's, in Kit.SkyCar.Names, and are read from there (SkyCarTypes.Config.Names), never copied here.
--   SkyCarNames.Folder.SkyCar     the sky car's module folders: ReplicatedStorage.DalbitSkyCar and
--                                 ServerScriptService.DalbitSkyCar
--   SkyCarNames.Remote            the one RemoteEvent's name, in ReplicatedStorage.DalbitSkyCar
--   SkyCarNames.Verb.<v>          the remote's verbs from the client: Pick (a bay key follows), Go (RIDE NOW), Skip
--   SkyCarNames.Reply.<r>         the remote's answers from the server to one client: Failed (the client's verb that was
--                                 refused or failed follows, as the server's own Verb value)
--   SkyCarNames.Part              the car's names, the accepted Lens car's recipes' (brief 68 item 76;
--                                 docs/detail-notes/68/sky-car-lens-recipes.json; runtime.md "The car's names"). A
--                                 recipe name "Group.Piece" is the instance's whole Name, dot included, so every name is
--                                 unique in a car and is found anywhere in it by that Name. A rig (a door, pod or leg) is
--                                 a Model named Group, a child of the car, holding exactly the pieces whose recipe rig is
--                                 that rig and carrying the rig attributes (Attr.Rig*); a piece with the prefix and no rig
--                                 (Door1.StrutA, a gas strut) stands outside it. A seat is the Seat named Group, holding
--                                 its pieces (its Belt and Buckle). The boarding points are Attachments in Root. Its
--                                 fields:
--     .Root                       the PrimaryPart, an invisible helper on the car's ground under its centre (the leg
--                                 pads' soles), facing its +look end; Root's frame is the recipes' turned a quarter
--                                 (SkyCarModel.fromRecipe)
--     .ThrustAt                   the thruster sound's emitter, an Attachment in Root
--     .Seats[i]                   { name, Belt, Buckle, Shell }: SeatA1 to SeatA3 (bench A, at CruiseA's end),
--                                 then SeatB1 to SeatB3; i is the seat's index everywhere in the runtime. The Seat
--                                 is invisible, on its recipe union's first block; Shell is that union (the leather
--                                 the rider sees), which the recipes name as the seat itself, so it takes the dotted
--                                 name in the Seat
--     .Doors[i]                   { name, RideAt, Panel, Glass, Struts }: Door1 and Door2, hinge rigs (closed for flight: item
--                                 59), each with its boarding point outside it, Door1.RideAt and Door2.RideAt (the RIDE
--                                 prompt and the chime), its lower Panel (Door1.Panel, in the rig), its
--                                 Glass (Door1.Glass, in the rig) and its two gas struts, Struts = { Door1.StrutA,
--                                 Door1.StrutB }, outside the rig: each runs from a fixed end on the car to an end that
--                                 rides with its door (Attr.StrutFrom, StrutTo)
--     .Pods[i]                    { name, Nozzle, Glow, Line }: PodAL, PodAR, PodBL, PodBR, swivel rigs (the lift
--                                 thrusters; Nozzle the swivelling ball, Glow its exhaust glow, which may hold a Light)
--     .Legs[i]                    { name, Pad, Strut }: LegAL, LegAR, LegBL, LegBR, slide rigs
--     .Cruise[i]                  { name, Nozzle, Glow, Line }: CruiseA and CruiseB, the cruise thrusters, one at each
--                                 end (item 70), no rig
--     .Body                       the body's own pieces, no rig: Shell (BellyShell: the belly with its cabin tub, sills,
--                                 fairings and door openings), Dome (DomeGlass), Spine (DomeSpine), Hoops (DomeHoops)
--                                 and Floor (FloorPlate, the cabin floor cut to the tub)
--     The trim (brief 69 items 36, 37, 64 and 72; docs/detail-notes/68/item64-design.md), built from
--     ServerStorage.DalbitBuild.SkyCarAdditions after the recipes, every piece loose in the car (no rig), welded to Root,
--     none in the Hull. A template built before it holds none of it (SkyCarModel.missing: one optional set):
--     .Plates[i]                  { name, Plinth, Bezel, Face, Gui, WordRow, Word, WordFit, PilotRow, Pilot, PilotFit }:
--                                 PlateA and PlateB, the tail plate at Cruise[i]'s end (thrusterEnd(i)), reclined on
--                                 the spine's foot. Plinth (a union), Bezel and Face are parts; Gui is the SurfaceGui
--                                 on Face's Right side, built disabled; WordRow and PilotRow its two Frames, the upper
--                                 and the lower; Word (the plate's word, VIP or STAFF) and Pilot (the pilot's display
--                                 name) the TextLabels in them, built with no text; WordFit and PilotFit their
--                                 UITextSizeConstraints (Kit.fitLine's)
--     .Lamps[i]                   { name, End, Housing, Bezel, Head, HeadLight, Tail, TailLight }: LampAL, LampAR (at
--                                 CruiseA's end), LampBL, LampBR (at CruiseB's); L on Root's -X side, R on its +X.
--                                 End is the lamp's end as thrusterEnd gives it (+1 for A's, -1 for B's). Housing (a
--                                 union, the black barrel) and Bezel (a union, the brass ring) are parts; Head (the
--                                 white disc) and Tail (the red disc behind it) are Neon parts built unlit (Attr.
--                                 LitTransparency); HeadLight is Head's SpotLight on its Right side (outward),
--                                 TailLight Tail's PointLight, each built disabled at its level-1 Brightness
--     .Landing                    { name, Housing, Bezel, Lens, Light }: LandingLight, under the belly's centre;
--                                 Housing and Bezel (a union, the brass ring) are parts; Lens the Neon disc built unlit
--                                 (Attr.LitTransparency); Light its SpotLight on its Right side (down), built disabled
--                                 at its level-1 Brightness
--   SkyCarNames.Hull              the car's collision hull (item 96): the Names of the pieces that collide, the body's
--                                 shell, dome, floor, door panels and glass, thruster nozzles and legs; the trim (lines,
--                                 lights, glows, hinges, gas struts, belts, stitching, rails, the console and benches)
--                                 stays out. SkyCarBuild.assemble turns their collision on at spawn, and the
--                                 template's build (Build/SkyCar) gives the hull's unions PreciseConvexDecomposition
--   SkyCarNames.Trim              the trim's names (Part.Plates, Part.Lamps, Part.Landing): every instance the template
--                                 additions make, parts, Guis, Frames, labels, constraints and lights, each once
--   SkyCarNames.piece(group, name) -> string   a recipe piece's whole Name: group .. "." .. name
--   SkyCarNames.Joint             the car's joints, made at spawn (SkyCarBuild.assemble), every one in the car's Folder
--                                 named Joint.Folder: Weld (each body part's Weld to Root, and each rig part's to its
--                                 rig's base), and SkyCarNames.joint(name), the Motor6D from Root that poses the rig or
--                                 gas strut named name; none is a recipe name, so a piece found by Name is never a joint
--   SkyCarNames.joint(name) -> string   the Motor6D's Name for the rig or gas strut named name: name .. ".Joint"
--   SkyCarNames.thrusterEnd(i)    the end of the car Part.Cruise[i] sits at, as SkyCarPath's lead: +1 for the +look end
--                                 (CruiseA), -1 for the -look end (CruiseB)
--   The rigs' sign rule (one rule for every rig): RigOpenDeg and RigRangeDeg are the right-handed angles the motion
--   applies about RigAxis (positive turns as CFrame.fromAxisAngle), and RigTravel the studs it slides along RigAxis.
--   The recipes write the opposite turn: the accepted artifact poses a hinge by -openDeg and a swivel by -rangeDeg times
--   its share about the recipe's axis, so the car build writes -openDeg and -rangeDeg (SkyCarModel.turnFromRecipe, after
--   SkyCarModel.fromRecipe's axis map), and the motion applies the attributes as they are. A slide's travel is the
--   recipe's, so the legs go up (+RigAxis) in flight.
--   SkyCarNames.Attr.<a>          attributes: on a rig (in Root's frame) RigPoint (a Vector3: the hinge or swivel's
--                                 point), RigAxis (a Vector3: the hinge or swivel's axis, or the slide's direction),
--                                 RigOpenDeg (a hinge's turn when open, by the sign rule above), RigRangeDeg (a
--                                 swivel's turn at a share of 1, by the sign rule; the share runs -1 to 1, so its size
--                                 is the most turn either way) and RigTravel (a slide's studs when folded); on a door's
--                                 gas strut StrutFrom (a Vector3: its fixed end, in Root's frame) and StrutTo (a
--                                 Vector3: its end on the door, in Root's frame at the door's level 0, which turns with
--                                 the door's rig); the strut's length runs along its X; on each piece the car build
--                                 makes from a recipe or addition entry Fingerprint (the entry's checksum,
--                                 Build/SkyCar); on a lit trim part (each lamp's Head and Tail, the landing Lens)
--                                 LitTransparency (its Transparency at level 1, lit; the part is built at
--                                 Transparency 1, unlit, and the runtime fades it from 1 at level 0 to this at level
--                                 1, its Light enabled above level 0 at the level times its built Brightness); on a pad
--                                 Climb and BayName; on a pad's edge light Pad (its index); on the car its flight
--                                 (From, To: the pads' CFrames; FromClimb, ToClimb; Start: the server clock at
--                                 departure; VerticalOnly: a scripted sink or set-down; FlightTime: the flight's whole seconds, written before Start by a player
--                                 car's scripted move, absent for the fleet's Kit.SkyCar.FlightTime), State (a State
--                                 value), Dest (the destination bay key), CountdownEnds
--                                 (the server clock Boarding's countdown ends at), DestName, HomeName and AtName (the
--                                 destination's, the home bay's and the bay's it stands at or flies from, each its
--                                 upper-case BayName), Near (a player within Kit.SkyCar.BoardReach), RestAt (the car's
--                                 rest: the touchdown point of the pad it rests on, facing the heading it rests with;
--                                 written at the build and at each touchdown, so through a flight it holds the heading
--                                 the flight started with, SkyCarPath.plan's startLook on the server and every client)
--                                 and Dests (its destinations as one string: key Pair name, each Entry apart, by
--                                 SkyCarNames.Dests); on a piloted car (brief 69) Piloted (the pilot's UserId while a
--                                 player pilots it, SkyCarBuild.setPilot; clients leave its Root to physics); on a fleet car steering
--                                 round a player's car (brief 69 item 17) Steer (a Vector3: an SkyCarSteer.Ease's from,
--                                 rate and to) and SteerAt (its at, the server clock; written after Steer, so a client
--                                 reads both on SteerAt), SkyCarSteering's; on a
--                                 seated rider's part RiderMassless (true where SkyCarBuild.riderMass made it Massless,
--                                 so leaving the seat restores exactly those)
--   SkyCarNames.Dests.<s>         the Dests attribute's separators: Entry between destinations, Pair between a bay key
--                                 and its name
--   SkyCarNames.Bind.<b>          the client's render steps and action: Motion (the cars' pose), CameraUndo and
--                                 CameraApply (the camera in the car's frame), NoJump (the locked rider's jump swallowed)
--   SkyCarNames.Class.<c>         the Roblox class and character part names the glue checks or makes: BasePart,
--                                 PVInstance, Attachment, Model, Seat, Light, Humanoid, RemoteEvent, Folder, Weld,
--                                 Motor6D
--   SkyCarNames.Sound.<s>         the client's sound instances: Thrust and ThrustEmitter (on ThrustAt), Chime and
--                                 ChimeEmitter (the chime on each RideAt), Wind and WindEmitter (on the rider's root part)
--   SkyCarNames.Role.<r>          a pad's Role values: Home, Arrival
--   SkyCarNames.State.<s>         the car machine's states: Docked, Boarding, Holding, Flying, Landed, Returning
--   SkyCarNames.Event.<e>         the car machine's events: Ride, Go, CountdownEnd, Emptied, Occupied,
--                                 PadFreed, PathEnd, DwellEnd (empty for Kit.SkyCar.Dwell), StrandEnd (riders still
--                                 seated after Kit.SkyCar.StrandTimeout)
-- Test: tests/skycar_names.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau.
local SkyCarTypes = require("./SkyCarTypes")

type CarState = SkyCarTypes.CarState
type CarEvent = SkyCarTypes.CarEvent
type Verb = SkyCarTypes.Verb

export type SeatNames = { name: string, Belt: string, Buckle: string, Shell: string }
export type DoorNames = { name: string, RideAt: string, Panel: string, Glass: string, Struts: { string } }
export type ThrusterNames = { name: string, Nozzle: string, Glow: string, Line: string }
export type LegNames = { name: string, Pad: string, Strut: string }
export type PlateNames = {
	name: string,
	Plinth: string,
	Bezel: string,
	Face: string,
	Gui: string,
	WordRow: string,
	Word: string,
	WordFit: string,
	PilotRow: string,
	Pilot: string,
	PilotFit: string,
}
export type LampNames = {
	name: string,
	End: number,
	Housing: string,
	Bezel: string,
	Head: string,
	HeadLight: string,
	Tail: string,
	TailLight: string,
}
export type LandingNames = { name: string, Housing: string, Bezel: string, Lens: string, Light: string }

-- a piece's name after its group's: Group .. SEP .. Piece, as the recipes write it
local SEP = "."
local Piece = table.freeze({
	Belt = "Belt",
	Buckle = "Buckle",
	RideAt = "RideAt",
	Panel = "Panel",
	Glass = "Glass",
	StrutA = "StrutA",
	StrutB = "StrutB",
	Nozzle = "Nozzle",
	Glow = "Glow",
	Line = "Line",
	Pad = "Pad",
	Strut = "Strut",
	Shell = "Shell",
	Joint = "Joint",
	Plinth = "Plinth",
	Bezel = "Bezel",
	Face = "Face",
	Gui = "Gui",
	WordRow = "WordRow",
	Word = "Word",
	WordFit = "WordFit",
	PilotRow = "PilotRow",
	Pilot = "Pilot",
	PilotFit = "PilotFit",
	Housing = "Housing",
	Head = "Head",
	HeadLight = "HeadLight",
	Tail = "Tail",
	TailLight = "TailLight",
	Lens = "Lens",
	Light = "Light",
})

local function piece(group: string, name: string): string
	return group .. SEP .. name
end

local function seat(name: string): SeatNames
	return table.freeze({
		name = name,
		Belt = piece(name, Piece.Belt),
		Buckle = piece(name, Piece.Buckle),
		Shell = piece(name, Piece.Shell),
	})
end

local function door(name: string): DoorNames
	return table.freeze({
		name = name,
		RideAt = piece(name, Piece.RideAt),
		Panel = piece(name, Piece.Panel),
		Glass = piece(name, Piece.Glass),
		Struts = table.freeze({ piece(name, Piece.StrutA), piece(name, Piece.StrutB) }),
	})
end

local function thruster(name: string): ThrusterNames
	return table.freeze({
		name = name,
		Nozzle = piece(name, Piece.Nozzle),
		Glow = piece(name, Piece.Glow),
		Line = piece(name, Piece.Line),
	})
end

local function leg(name: string): LegNames
	return table.freeze({ name = name, Pad = piece(name, Piece.Pad), Strut = piece(name, Piece.Strut) })
end

local function plate(name: string): PlateNames
	return table.freeze({
		name = name,
		Plinth = piece(name, Piece.Plinth),
		Bezel = piece(name, Piece.Bezel),
		Face = piece(name, Piece.Face),
		Gui = piece(name, Piece.Gui),
		WordRow = piece(name, Piece.WordRow),
		Word = piece(name, Piece.Word),
		WordFit = piece(name, Piece.WordFit),
		PilotRow = piece(name, Piece.PilotRow),
		Pilot = piece(name, Piece.Pilot),
		PilotFit = piece(name, Piece.PilotFit),
	})
end

-- a lamp at the end thrusterEnd gives (its `ends` value)
local function lamp(name: string, ends: number): LampNames
	return table.freeze({
		name = name,
		End = ends,
		Housing = piece(name, Piece.Housing),
		Bezel = piece(name, Piece.Bezel),
		Head = piece(name, Piece.Head),
		HeadLight = piece(name, Piece.HeadLight),
		Tail = piece(name, Piece.Tail),
		TailLight = piece(name, Piece.TailLight),
	})
end

local function landing(name: string): LandingNames
	return table.freeze({
		name = name,
		Housing = piece(name, Piece.Housing),
		Bezel = piece(name, Piece.Bezel),
		Lens = piece(name, Piece.Lens),
		Light = piece(name, Piece.Light),
	})
end

-- the end of the car Part.Cruise[i] sits at (SkyCarNames.thrusterEnd)
local function thrusterEnd(i: number): number
	return if i == 1 then 1 else -1
end
-- the cruise thrusters' indices: A's end and B's
local END_A, END_B = 1, 2

local Part = table.freeze({
	Root = "Root",
	ThrustAt = "ThrustAt",
	Seats = table.freeze({
		seat("SeatA1"),
		seat("SeatA2"),
		seat("SeatA3"),
		seat("SeatB1"),
		seat("SeatB2"),
		seat("SeatB3"),
	}),
	Doors = table.freeze({ door("Door1"), door("Door2") }),
	Pods = table.freeze({ thruster("PodAL"), thruster("PodAR"), thruster("PodBL"), thruster("PodBR") }),
	Legs = table.freeze({ leg("LegAL"), leg("LegAR"), leg("LegBL"), leg("LegBR") }),
	Cruise = table.freeze({ thruster("CruiseA"), thruster("CruiseB") }),
	Body = table.freeze({
		Shell = "BellyShell",
		Dome = "DomeGlass",
		Spine = "DomeSpine",
		Hoops = "DomeHoops",
		Floor = "FloorPlate",
	}),
	Plates = table.freeze({ plate("PlateA"), plate("PlateB") }),
	Lamps = table.freeze({
		lamp("LampAL", thrusterEnd(END_A)),
		lamp("LampAR", thrusterEnd(END_A)),
		lamp("LampBL", thrusterEnd(END_B)),
		lamp("LampBR", thrusterEnd(END_B)),
	}),
	Landing = landing("LandingLight"),
})

-- the car's collision hull (item 96): the body pieces that collide, all from Part: the body's (Part.Body), each door's
-- Panel and Glass, each pod's and cruise thruster's Nozzle, each leg's Strut and Pad
local function hull(): { string }
	local b = Part.Body
	local list = { b.Shell, b.Dome, b.Spine, b.Hoops, b.Floor }
	for _, d in Part.Doors do
		table.insert(list, d.Panel)
		table.insert(list, d.Glass)
	end
	for _, group in { Part.Pods, Part.Cruise } do
		for _, t in group do
			table.insert(list, t.Nozzle)
		end
	end
	for _, l in Part.Legs do
		table.insert(list, l.Strut)
		table.insert(list, l.Pad)
	end
	return table.freeze(list)
end

-- the trim's names (Part.Plates, Part.Lamps, Part.Landing): every instance the template additions make
local function trim(): { string }
	local list: { string } = {}
	for _, p in Part.Plates do
		for _, n in { p.Plinth, p.Bezel, p.Face, p.Gui, p.WordRow, p.Word, p.WordFit, p.PilotRow, p.Pilot, p.PilotFit } do
			table.insert(list, n)
		end
	end
	for _, l in Part.Lamps do
		for _, n in { l.Housing, l.Bezel, l.Head, l.HeadLight, l.Tail, l.TailLight } do
			table.insert(list, n)
		end
	end
	local g = Part.Landing
	for _, n in { g.Housing, g.Bezel, g.Lens, g.Light } do
		table.insert(list, n)
	end
	return table.freeze(list)
end

local SkyCarNames = table.freeze({
	Folder = table.freeze({
		SkyCar = "DalbitSkyCar",
	}),
	Remote = "SkyCar",
	Verb = table.freeze({
		Pick = "Pick" :: Verb,
		Go = "Go" :: Verb,
		Skip = "Skip" :: Verb,
	}),
	Reply = table.freeze({
		Failed = "Failed",
	}),
	Part = Part,
	Hull = hull(),
	Trim = trim(),
	piece = piece,
	Joint = table.freeze({
		Folder = "Joints",
		Weld = "Weld",
	}),
	joint = function(name: string): string
		return piece(name, Piece.Joint)
	end,
	thrusterEnd = thrusterEnd,
	Attr = table.freeze({
		RigPoint = "RigPoint",
		RigAxis = "RigAxis",
		RigOpenDeg = "RigOpenDeg",
		RigRangeDeg = "RigRangeDeg",
		RigTravel = "RigTravel",
		StrutFrom = "StrutFrom",
		StrutTo = "StrutTo",
		Fingerprint = "Fingerprint",
		BayName = "BayName",
		Climb = "Climb",
		Pad = "Pad",
		From = "From",
		To = "To",
		FromClimb = "FromClimb",
		ToClimb = "ToClimb",
		Start = "Start",
		FlightTime = "FlightTime",
		VerticalOnly = "VerticalOnly",
		State = "State",
		Dest = "Dest",
		CountdownEnds = "CountdownEnds",
		DestName = "DestName",
		HomeName = "HomeName",
		AtName = "AtName",
		Near = "Near",
		RestAt = "RestAt",
		Dests = "Dests",
		Piloted = "Piloted",
		Steer = "Steer",
		SteerAt = "SteerAt",
		RiderMassless = "RiderMassless",
		LitTransparency = "LitTransparency",
	}),
	Dests = table.freeze({
		Entry = ",",
		Pair = "=",
	}),
	Role = table.freeze({
		Home = "Home",
		Arrival = "Arrival",
	}),
	State = table.freeze({
		Docked = "Docked" :: CarState,
		Boarding = "Boarding" :: CarState,
		Holding = "Holding" :: CarState,
		Flying = "Flying" :: CarState,
		Landed = "Landed" :: CarState,
		Returning = "Returning" :: CarState,
	}),
	Event = table.freeze({
		Ride = "Ride" :: CarEvent,
		Go = "Go" :: CarEvent,
		CountdownEnd = "CountdownEnd" :: CarEvent,
		Emptied = "Emptied" :: CarEvent,
		Occupied = "Occupied" :: CarEvent,
		PadFreed = "PadFreed" :: CarEvent,
		PathEnd = "PathEnd" :: CarEvent,
		DwellEnd = "DwellEnd" :: CarEvent,
		StrandEnd = "StrandEnd" :: CarEvent,
	}),
	Bind = table.freeze({
		Motion = "SkyCarMotion",
		CameraUndo = "SkyCarCameraUndo",
		CameraApply = "SkyCarCamera",
		NoJump = "SkyCarNoJump",
	}),
	Class = table.freeze({
		BasePart = "BasePart",
		PVInstance = "PVInstance",
		Attachment = "Attachment",
		Model = "Model",
		Seat = "Seat",
		Light = "Light",
		Humanoid = "Humanoid",
		RemoteEvent = "RemoteEvent",
		Folder = "Folder",
		Weld = "Weld",
		Motor6D = "Motor6D",
		SurfaceGui = "SurfaceGui",
		TextLabel = "TextLabel",
	}),
	Sound = table.freeze({
		Thrust = "Thrust",
		ThrustEmitter = "ThrustEmitter",
		Chime = "Chime",
		ChimeEmitter = "ChimeEmitter",
		Wind = "SkyCarWind",
		WindEmitter = "SkyCarWindEmitter",
	}),
})

return SkyCarNames
