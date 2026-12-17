--!strict
-- The Seoul 2100 stadium's (한마당 CONVERGENCE) haze on each client (brief 44 answers 6 and 8): a thin haze always hangs
-- over the bowl's floor and thickens with the set's energy, thickest at drops and loud passages. Lighting's fog is
-- untouched, and so are ECLIPSE's haze (ClubRigHaze), RoomHaze's bus and SeoulRoom's zones (which stay empty): this
-- module alone makes and runs the stadium's haze. Runtime glue over StadiumHazePlan (the cells and the level maths).
--   StadiumHaze.Names: the Instance names it makes (Folder, Cell, Emitter)
--   StadiumHaze.start(plan, haze, warn, toneShare) -> Handle
--     plan the venue's SeoulShowPlan table (ReplicatedStorage.DalbitShared, the module the venue entry's Plan names),
--     haze Kit.ShowVenues.hanmadang.Haze, warn Roblox's warn, toneShare how far write's wash tones the puffs from haze.Color
--     (the venue's Rave.Haze.Tone, as the cabinets and puffs). Makes one Folder (Names.Folder) under workspace, on this
--     client only (nothing replicates), holding one part per StadiumHazePlan cell (Names.Cell: anchored, CanCollide,
--     CanQuery, CanTouch and CastShadow off, fully transparent, at the cell's centre turned by its yaw, its size), each
--     with one ParticleEmitter (Names.Emitter: Shape Box, ShapeStyle Volume; Size, LifeMin..LifeMax, Drift any way,
--     Spin, Brightness, Emission, Influence, Color, Texture; fading in and out over PuffFade of a puff's life), on at
--     the thin level (step 0). No cells (the floor isn't an annulus, or Cells, Bands or Height isn't positive) warns
--     once and leaves the folder empty
--   StadiumHaze.write(h, energy, dt, wash, swell)
--     each frame: energy is the session frame's (VenueShow.Frame.energy, 0..1), or nil with no music (thin); dt the
--     frame's seconds; wash this frame's wash colour (VenueColours' wash, read and not kept; nil: haze.Color); swell the
--     drop's swell (HazeSwell.level, 0..1; nil with no music). Every cell's
--     Color is haze.Color toned toward wash by toneShare (StadiumHazePlan.tone), set only when a channel moves one of haze.Steps. Eases the level (StadiumHazePlan.advance, the swell lifting it up to the thick haze) and, only when its step changes, sets every cell's
--     Rate (StadiumHazePlan.density times the cell's area) and Transparency (StadiumHazePlan.transparency, one
--     NumberSequence for all the cells). A write after stop warns once and does nothing
--   StadiumHaze.sleep(h): pause emission until the next write, which samples current energy afresh
--   StadiumHaze.stop(h): destroys the folder and everything in it; later writes do nothing
-- Wiring: RigStadiumSetup.hazeOf starts it with the rig, on the venue entry's Haze and the module the entry's Plan names
-- in ReplicatedStorage.DalbitShared (cast there to StadiumHaze.Values and StadiumHaze.PlanInput). RigStadium's scope stops
-- it, and each frame RigStadium calls `StadiumHaze.write(haze, energy, dt, colours.wash, swell)` after VenueColours.frame
-- (swell the venue's HazeSwell.level of the track at its TimePosition), or `StadiumHaze.write(haze, nil, dt, nil, nil)`
-- with no music, so the haze falls back to thin and its own colour.
-- Allocation per frame: none; one NumberSequence when the level moves a step, one ColorSequence when the tone does. State: each handle's own; the module
-- holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumHaze. Mirror of studio/club/client/StadiumHaze.luau.
-- Test: the cells and the level are StadiumHazePlan's (studio/club/tests/show/stadium_haze.luau).
local StadiumHazePlan = require("./StadiumHazePlan")

local MODULE = "StadiumHaze"
local TURN_DEG = 360 -- degrees in a turn: a puff starts at any rotation
local HALF_TURN_DEG = TURN_DEG / 2 -- a puff's spread either way: any direction, so it wanders, never streams
local CLEAR = 1 -- a Transparency that shows nothing: the boxes, and a puff at its birth and death
local START, FINISH = 0, 1 -- a NumberSequence's two ends, over a puff's life

export type PlanInput = StadiumHazePlan.PlanInput
-- Kit.ShowVenues.hanmadang.Haze: StadiumHazePlan's values and the puffs' look
export type Values = StadiumHazePlan.Input & {
	Size: number,
	LifeMin: number,
	LifeMax: number,
	Drift: number,
	Spin: number,
	PuffFade: number,
	Brightness: number,
	Emission: number,
	Influence: number,
	Color: Color3,
	Texture: string,
}
type Emitter = { e: ParticleEmitter, area: number }
export type Handle = {
	folder: Folder,
	emitters: { Emitter },
	haze: Values,
	level: StadiumHazePlan.Level,
	toneShare: number,
	-- haze.Color as a Vec3, and the tone showing
	base: StadiumHazePlan.Vec3,
	tone: StadiumHazePlan.Vec3,
	sleeping: boolean,
	stopped: boolean,
	warnedStopped: boolean,
	warn: (message: string) -> (),
}

local StadiumHaze = {}

StadiumHaze.Names = table.freeze({ Folder = "StadiumHaze", Cell = "StadiumHazeCell", Emitter = "StadiumHazePuffs" })

-- a puff's transparency over its life: clear at its ends, t between them
local function fadeOf(haze: Values, t: number): NumberSequence
	local f = haze.PuffFade
	return NumberSequence.new({
		NumberSequenceKeypoint.new(START, CLEAR),
		NumberSequenceKeypoint.new(f, t),
		NumberSequenceKeypoint.new(FINISH - f, t),
		NumberSequenceKeypoint.new(FINISH, CLEAR),
	})
end

-- one cell's emitter, its look the haze's at step 0
local function emitterOf(haze: Values, cell: StadiumHazePlan.Cell, fade: NumberSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = StadiumHaze.Names.Emitter
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Rate = StadiumHazePlan.density(haze, 0) * cell.area
	e.Lifetime = NumberRange.new(haze.LifeMin, haze.LifeMax)
	e.Speed = NumberRange.new(0, haze.Drift)
	e.SpreadAngle = Vector2.new(HALF_TURN_DEG, HALF_TURN_DEG)
	e.Size = NumberSequence.new(haze.Size)
	e.Rotation = NumberRange.new(0, TURN_DEG)
	e.RotSpeed = NumberRange.new(-haze.Spin, haze.Spin)
	e.Transparency = fade
	e.Color = ColorSequence.new(haze.Color)
	e.LightEmission = haze.Emission
	e.LightInfluence = haze.Influence
	e.Brightness = haze.Brightness
	e.Texture = haze.Texture
	return e
end

-- one cell's invisible box, its emitter inside, in the folder
local function cellOf(folder: Folder, haze: Values, cell: StadiumHazePlan.Cell, fade: NumberSequence): ParticleEmitter
	local box = Instance.new("Part")
	box.Name = StadiumHaze.Names.Cell
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Transparency = CLEAR
	box.Size = Vector3.new(cell.size.x, cell.size.y, cell.size.z)
	box.CFrame = CFrame.new(cell.centre.x, cell.centre.y, cell.centre.z) * CFrame.Angles(0, cell.yaw, 0)
	local e = emitterOf(haze, cell, fade)
	e.Parent = box
	box.Parent = folder
	return e
end

function StadiumHaze.start(plan: PlanInput, haze: Values, warn: (message: string) -> (), toneShare: number): Handle
	local folder = Instance.new("Folder")
	folder.Name = StadiumHaze.Names.Folder
	local cells = StadiumHazePlan.cells(plan, haze)
	if #cells == 0 then
		warn(MODULE .. ": the floor isn't an annulus, or Cells, Bands or Height isn't positive; the bowl has no haze")
	end
	local fade = fadeOf(haze, StadiumHazePlan.transparency(haze, 0))
	local emitters: { Emitter } = {}
	for _, cell in cells do
		table.insert(emitters, { e = cellOf(folder, haze, cell, fade), area = cell.area })
	end
	folder.Parent = workspace
	local base = { x = haze.Color.R, y = haze.Color.G, z = haze.Color.B }
	local tone = { x = 0, y = 0, z = 0 }
	StadiumHazePlan.tone(tone, base, nil, toneShare, haze.Steps)
	return {
		folder = folder,
		emitters = emitters,
		haze = haze,
		level = StadiumHazePlan.newLevel(),
		toneShare = toneShare,
		base = base,
		tone = tone,
		sleeping = false,
		stopped = false,
		warnedStopped = false,
		warn = warn,
	}
end

function StadiumHaze.sleep(h: Handle)
	if h.stopped or h.sleeping then
		return
	end
	h.sleeping = true
	for _, q in h.emitters do
		q.e.Enabled = false
	end
end

function StadiumHaze.write(h: Handle, energy: number?, dt: number, wash: StadiumHazePlan.Vec3?, swell: number?)
	if h.stopped then
		if not h.warnedStopped then
			h.warnedStopped = true
			h.warn(MODULE .. ": a write after stop; the haze is gone and stays gone")
		end
		return
	end
	local haze = h.haze
	if h.sleeping then
		h.sleeping = false
		h.level.level = StadiumHazePlan.target(energy)
		for _, q in h.emitters do
			q.e.Enabled = true
		end
	end

	local tone = h.tone
	if StadiumHazePlan.tone(tone, h.base, wash, h.toneShare, haze.Steps) then
		local colour = ColorSequence.new(Color3.new(tone.x, tone.y, tone.z))
		for _, q in h.emitters do
			q.e.Color = colour
		end
	end
	if not StadiumHazePlan.advance(h.level, haze, energy, dt, swell) then
		return
	end
	local step = h.level.step
	local density = StadiumHazePlan.density(haze, step)
	local fade = fadeOf(haze, StadiumHazePlan.transparency(haze, step))
	for _, q in h.emitters do
		q.e.Rate = density * q.area
		q.e.Transparency = fade
	end
end

function StadiumHaze.stop(h: Handle)
	if h.stopped then
		return
	end
	h.stopped = true
	table.clear(h.emitters)
	h.folder:Destroy()
end

return table.freeze(StadiumHaze)
