--!strict
-- Planning interface sketch. Not executed/typechecked in this delivery.
-- Canonical units: meters, radians, seconds; mount neutral direction is -Z.
export type Vec3 = { x: number, y: number, z: number }
export type Rotation = { x: number, y: number, z: number, w: number }
export type Capability = "intensity" | "color" | "aim" | "beam_width"
    | "ray_array" | "pixel_field" | "persistent_emission" | "burst_emission"
export type Limits = {
    panMin: number, panMax: number, tiltMin: number, tiltMax: number,
    velocity: number, acceleration: number, jerk: number?,
}
export type Fixture = {
    id: string, family: string, zoneId: string, bindingKey: string,
    position: Vec3, rotation: Rotation, capabilities: { Capability },
    phase: number, limits: Limits?, rayCount: number?, pixelCount: number?,
}
export type Transport = {
    sessionId: string, epoch: number, revision: number,
    serverAnchor: number, songAnchor: number, rate: number, paused: boolean,
    showDigest: string, venueRevision: number,
}
export type MusicalState = {
    songTime: number, beat: number, bar: number, sectionId: string,
    energy: number, tension: number, valence: number?, moodConfidence: number,
}
export type FixtureIntent = {
    fixtureId: string, pan: number?, tilt: number?, intensity: number,
    colorLinear: Vec3, beamWidth: number?, emissionRate: number?,
    valid: boolean, reason: string?,
}
export type RenderHandle = unknown -- Adapter private; never used as logical identity.
export type Adapter = {
    bind: (bindingKey: string) -> RenderHandle?,
    release: (handle: RenderHandle) -> (),
    apply: (handle: RenderHandle, intent: FixtureIntent) -> (),
    setQuality: (handle: RenderHandle, tier: number) -> (),
}
export type Event = {
    id: string, time: number, maximumLateness: number,
    recovery: "skip" | "reconstruct", family: string, groupId: string,
}
export type EvaluationContext = {
    transport: Transport, musical: MusicalState, venueRevision: number,
    accessibilityRevision: number, planDigest: string,
}
return table.freeze({})
