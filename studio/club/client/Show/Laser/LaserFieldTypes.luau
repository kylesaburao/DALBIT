--!strict
-- LaserFieldTypes: the laser engine's shape-field types, their contract LaserField's header: an emitter's aim Window,
-- a Beam, a Frame, the shapes' Tuning (Kit.LaserEngine.Shapes), the Warn callback and the Layout. LaserField re-exports
-- each one, so callers name them LaserField.X.
-- Types only: no values, no Roblox API. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserFieldTypes. Mirror
-- of studio/club/client/Show/Laser/LaserFieldTypes.luau. Test: studio/club/tests/show/laser_headroom.luau.
local LaserHeadroom = require("./LaserHeadroom")
local LaserNames = require("./LaserNames")
local RigTypes = require("../../RigTypes")

type Anchors = RigTypes.Anchors
type Emitter = RigTypes.Emitter
type Point = RigTypes.Point

-- an emitter's aim window in the plan frame (LaserAimWorld's Span): the world yaw at its pan's middle, the pan either
-- side, and its lowest and highest elevation, radians
export type Window = { centre: number, pan: number, low: number, high: number }
-- level: brief 76's per-beam intensity (calm fades, Starfield's soft flicker), 0..1, nil reads as 1; a shape sets it
-- after its put, which clears it
export type Beam = { x: number, y: number, z: number, lit: boolean, hit: boolean, level: number? }
export type Frame = {
	bar: number,
	length: number,
	beat: number,
	barBeats: number,
	turnBars: number,
	chaseStep: number,
	meet: Point,
	energy: number,
	hold: number,
	holdBeats: number,
	shift: number,
	-- brief 76 items 1 and 14: how the drawn shape's lasers move together (LaserSync; nil: together)
	sync: LaserNames.Sync?,
	-- brief 76 item 24: the least a laser's flash lasts and the least gap between two, in beats at the stretch's fastest
	-- beat (LaserFire.floors; the gap a halving of a beat); nil: no floor (LaserField.flashFloors reads 0)
	flashOn: number?,
	flashGap: number?,
	-- brief 85: a pattern figure's input for the draw (LaserCoordFigures), set by LaserFrame for that draw alone, nil
	-- otherwise: its moving value by emitter index (0 to 1: RISER's iris radius, CANOPY's far-end height) and the
	-- figure's beams the plan lights (1-based per laser; every beam when nil)
	coord: { value: { number }, beams: { number }? }?,
}
-- Kit.LaserEngine.Shapes
export type Tuning = {
	FanBeams: number,
	TurnBars: { Soft: number, Calm: number, Main: number, Drop: number },
	HoldStep: number,
	Meet: { Spots: number, RadiusShare: number },
	HitBeats: number,
	EnergyFloor: number,
	Fan: {
		Spread: number,
		Narrow: number,
		Sweep: number,
		Scissor: number,
		Cone: number,
		ConeClose: number,
		Wave: number,
		Drift: number,
	},
	Group: {
		Converge: number,
		SheetShare: number,
		SheetSwing: number,
		Joined: number,
		Cross: number,
		Cage: number,
		Tunnel: number,
	},
	Venue: {
		CeilingBob: number,
		HaloSpread: number,
		HaloWave: number,
		ColumnRise: number,
		Walls: number,
		RoofLift: number,
		Sweep: number,
	},
	-- brief 76: LaserSync's tuning
	Sync: { WaveLagBeats: number },
	-- brief 76 and 85: the room-level shapes' blocks, each read through its own module's typed accessor
	Room: { Chase: { [string]: any }, Snap: { [string]: any }, Coord: { [string]: any } },
}
export type Warn = (reason: string, detail: string?) -> ()
-- brief 76: each emitter's place for the sync modes and the room shapes, by emitter index, computed once by
-- LaserFieldLayout (its header): side 1 / -1 left / right of the stage axis as seen from the stage front; waveRank 0..
-- round the room from the stage bearing; quarter the kaleidoscope's sign 1 / -1, 0 with no four-way counterpart (dark)
export type SyncPlace = { side: { number }, waveRank: { number }, quarter: { number } }
export type Layout = {
	syncPlace: SyncPlace,
	emitters: { Emitter },
	beams: { { Beam } },
	live: { boolean },
	partner: { [number]: number },
	primary: { boolean },
	azimuth: { number },
	order: { number },
	facing: { number },
	facingX: { number },
	facingY: { number },
	member: { boolean },
	oneBeam: boolean,
	core: { number },
	groups: { { number } },
	groupOrder: { number },
	groupOf: { [number]: number },
	slot: { [number]: number },
	groupCentre: { Point },
	groupTop: { number },
	meetZ: number,
	windows: { [number]: Window },
	shift: number,
	anchors: Anchors,
	bounds: LaserHeadroom.Bounds,
	across: boolean,
	axisX: number,
	axisY: number,
	names: RigTypes.KitNames,
	rig: RigTypes.KitRig,
	tuning: Tuning,
	warn: Warn,
}

return table.freeze({})
