--!strict
-- The sky car's shared types (brief 68; docs/detail-notes/68/runtime.md): the records the pure modules (path, car
-- machine, pads, poses, rider flow) pass between them, as plain numbers with no Roblox type, so the offline tests drive
-- them. Types only: the module returns an empty frozen table.
--   Vec       a point or direction: { x, y, z } in world studs (SkyCarVec's operations)
--   Pose      a car's Root: its position and its look and up unit vectors; the glue makes the CFrame
--   Pad       one pad Attachment as SkyCarWorld reads it (runtime.md "Pads"): id, bay key, the bay's upper-case name,
--             role (a SkyCarNames.Role value), touchdown point, flat out direction and climb height
--   Flight    a departure: the two pads and its Start (the server clock, workspace:GetServerTimeNow())
--   CarState  a SkyCarNames.State value; CarEvent a SkyCarNames.Event value; Verb a SkyCarNames.Verb value
--   Flown     Kit.SkyCar.Flown's shape: a piloted car's look on every client (SkyCarFlown, SkyCarPose)
--   SteerRound  Kit.SkyCar.SteerRound's shape: a fleet car steering round a player's car (SkyCarSteer)
--   Config    the shape of Kit.SkyCar (studio/build/Kit.luau, whose comments give each value's source), which the
--             pure modules take as an argument
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarTypes. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarTypes.luau.

export type Vec = { x: number, y: number, z: number }

export type Pose = { pos: Vec, look: Vec, up: Vec }

export type Pad = {
	id: string,
	bay: string,
	bayName: string,
	role: string,
	pos: Vec,
	out: Vec,
	climb: number,
}

export type Flight = { from: Pad, to: Pad, start: number }

export type CarState = "Docked" | "Boarding" | "Holding" | "Flying" | "Landed" | "Returning"

export type CarEvent =
	"Ride"
	| "Go"
	| "CountdownEnd"
	| "Emptied"
	| "Occupied"
	| "PadFreed"
	| "PathEnd"
	| "DwellEnd"
	| "StrandEnd"

export type Verb = "Pick" | "Go" | "Skip"

export type Names = {
	PadTag: string,
	SeatTag: string,
	CarFolder: string,
	PostTag: string,
	BayAttribute: string,
	RoleAttribute: string,
}

export type Words = {
	RideTo: string,
	Ride: string,
	Leaving: string,
	RideNow: string,
	Skip: string,
	Waiting: string,
}

export type Limits = { Pick: number, Go: number, Skip: number }

export type Flown = { GlowSpeed: number }

export type SteerRound = {
	LookEvery: number,
	LookAhead: number,
	LookStep: number,
	PassReach: number,
	PassClear: number,
	PassMost: number,
	PassFloor: number,
	PassEase: number,
	EaseLead: number,
	EaseSettle: number,
}

export type Lamps = { HeadLevel: number, TailLevel: number }
export type Landing = { Light: { Range: number } }

export type Config = {
	Names: Names,
	Seats: number,
	SeatsPerBench: number,
	Legs: number,
	Nozzles: number,
	Thrusters: number,
	SinkTime: number,
	Countdown: number,
	HoverHigh: number,
	HoverLow: number,
	BoardReach: number,
	Climb: number,
	TangentShare: number,
	FlightTime: number,
	EaseShare: number,
	LiftTime: number,
	DescentTime: number,
	BankGain: number,
	BankMax: number,
	Dwell: number,
	StrandTimeout: number,
	BeltTime: number,
	DoorTime: number,
	LegTime: number,
	LegsBelow: number,
	GlowIdle: number,
	GlowCruise: number,
	GlowSwell: number,
	ThrustIdle: number,
	ThrustCruise: number,
	ThrustSwell: number,
	GlowTime: number,
	SwivelGain: number,
	SwivelTime: number,
	VolumeLow: number,
	VolumeHigh: number,
	PitchLow: number,
	PitchHigh: number,
	PadGlowTime: number,
	Lamps: Lamps,
	Landing: Landing,
	ExitBack: number,
	ExitGap: number,
	Words: Words,
	Thrust: { string },
	Chime: string,
	Wind: string,
	Limits: Limits,
	Flown: Flown,
	SteerRound: SteerRound,
}

return table.freeze({})
