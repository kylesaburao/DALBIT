--!strict
-- Serializable movement-family preparation, shared by the authoritative compiler and its published-data loader.
-- SceneData contains one family's immutable scene constants; CueData contains one cue at one motion scale.
-- Fixture geometry/rests remain in SceneContext. Runtime scratch and evaluator closures are never stored here.
-- Numeric values retain their source semantics, including intentional infinity sentinels.
-- Types only. Pure; requires ShowTypes and Patterns.
-- Portable projections intentionally exclude fixture references and scratch. Structural typing checks the
-- resulting records against the numerical owners when families bind them; no evaluator formula is repeated.
local ShowTypes = require("./ShowTypes")
local Patterns = require("./Patterns")

type Vec3 = ShowTypes.Vec3
type Reason = ShowTypes.Reason
type Ring = { center: Vec3, radiusX: number, radiusZ: number }
type TideShape = { cycles: number, swellFloor: number, swellPeriods: number, reversalShare: number }
type TideCue = { startBeat: number, direction: number, reversalBeats: number, periodBeats: number, shape: TideShape }
type HammerGroups =
	{ group: { [string]: Patterns.PairGroup }, slot: { [string]: number }, partner: { [string]: string } }
type HammerHold = {
	pan: number?,
	tilt: number?,
	reason: Reason?,
	fromPan: number,
	fromTilt: number,
	moveStart: number,
	moveDuration: number,
}
type HammerPlan = { scale: number, holdStarts: { number }, fixtures: { { HammerHold } } }
export type Held = { pan: number?, tilt: number?, reason: Reason? }
export type Drifter = { center: Vec3, spreadX: number, spreadZ: number, shares: { number } }
export type Keys = { x: { string }, z: { string } }
export type Role = { slot: number?, partner: number? }
export type OrbitConstants = { center: Vec3, radiusX: number, radiusZ: number, shares: { number } }
export type PendulumConstants = {
	centre: ShowTypes.RestPose,
	fallback: boolean,
	side: number,
	u: number,
	slotLag: number,
	wanted: number,
	velocityBound: number,
	otherBound: number,
	room: number,
}
export type TideConstants = {
	u: number,
	place: Vec3,
	alongX: boolean,
	amplitude: number,
	shares: { number },
}
export type Spiral = {
	ring: Ring,
	start: number,
	floor: number,
	rotation: number,
	radialBudget: number,
	rotationShare: number,
	shrinkShare: number,
}
export type SceneData = {
	orbit: { params: ShowTypes.OrbitParams, fixtures: { [number]: OrbitConstants } }?,
	pendulum: { fixtures: { [number]: PendulumConstants } }?,
	tidal: { shape: TideShape, fixtures: { [number]: TideConstants } }?,
	hold: boolean?,
	holdFan: { params: ShowTypes.HammerParams, groups: HammerGroups }?,
	driftingArcs: { fixtures: { [number]: Drifter } }?,
	breathingCrown: { ring: Ring, inner: number, depth: number, shares: { number } }?,
	radialCrown: { ring: Ring, rim: number, rotation: number, worst: number }?,
	convergingSpiral: Spiral?,
	mechanicalMarch: { roles: { [number]: Role }, floor: number }?,
}
export type CueData = {
	orbit: { direction: number, startBeat: number }?,
	pendulum: { startBeat: number, direction: number, periodBeats: number }?,
	tidal: TideCue?,
	hold: { poses: { Held } }?,
	holdFan: HammerPlan?,
	driftingArcs: { keys: { [number]: Keys } }?,
	breathingCrown: { breath: number, startBeat: number, reason: Reason? }?,
	radialCrown: { spin: number, startBeat: number, reason: Reason? }?,
	convergingSpiral: { span: number, spin: number, startBeat: number, reason: Reason? }?,
	mechanicalMarch: HammerPlan?,
}
return table.freeze({})
