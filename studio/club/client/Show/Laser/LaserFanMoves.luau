--!strict
-- LaserFanMoves: the fan level's shapes (brief 51 items 7, 9, 13, 30 and 93): one emitter's fan of Tuning.FanBeams
-- beams, centred on the emitter's facing at the meeting point's elevation (LaserField.fanAim: each laser draws the part
-- of a shape it faces, item 93) and moving about that aim. Each emitter draws its own fan, and the fans move venue-wide
-- by the frame's sync (brief 76 item 1, LaserSync.offset per emitter): together, mirrored (a mirrored laser's move turns
-- the other way about its aim), as a wave (a lagging laser draws the move at its frame's time less its lag) or as a
-- kaleidoscope (a laser with no counterpart draws every beam dark); nil sync: together. A beam's target is on its
-- direction at the meeting point's distance, held to the clearance by LaserField.put. Beams of an emitter outside its
-- fan stay dark.
-- The moves (u a beam's place across the fan, -1 to 1; the turn the frame's, item 34; angles from Kit.LaserEngine.Shapes.Fan):
--   open_close    -- the fan snaps open to Spread on each beat's hit and closes to Narrow of it between (the hit flag
--                 -- set on the open fan)
--   sweep         -- the whole fan swings side to side, Sweep either way, once a turn
--   ripple        -- the fan holds and one beam lights at a time, across it and back, a chase step each
--   scissor       -- the two halves swing through each other once a turn and cross, parted by Scissor up and down
--   cone          -- the beams on a circle of Cone round the aim, spinning once a turn, closing by ConeClose over the
--                 -- shape's length toward one beam (item 31)
--   height_wave   -- the beams rise and fall Wave in turn across the fan, the wave crossing once a turn
--   flicker_chase -- the fan holds and each beam blinks in turn, a chase step each, as a hit
--   roll          -- the fan turns round its aim like a propeller, once a turn
--   slow_fan      -- the fan drifts side to side, Drift either way, once a turn (item 30's single slow fan)
-- Roll and scissor tilt beams down from the aim: each beam keeps at or over the dip that meets the clearance plane at
-- the wall face along its line (LaserHeadroom.wall), so neither asks its laser for a target under the clearance.
-- Every swing scales with the frame's energy (LaserField.swing). A beam's place across its fan takes the frame's hold
-- step (LaserField.place, brief 55 item 15), so a beam a move holds still steps at each hold's end.
-- API:
--   LaserFanMoves.Shapes: { Shape }                         the moves this module draws
--   LaserFanMoves.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's fan for the frame (members: emitter indices, nil every live one); false, writing nothing,
--     for a shape this level doesn't draw
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFanMoves. Mirror of studio/club/client/Show/Laser/LaserFanMoves.luau.
-- Test: studio/club/tests/show/laser_fan_moves.luau.
local LaserField = require("./LaserField")
local LaserHeadroom = require("./LaserHeadroom")
local LaserNames = require("./LaserNames")
local LaserSync = require("./LaserSync")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Shape = LaserNames.Shape

local SHAPE = LaserNames.Shape
local TURN = 2 * math.pi

-- a move: beam k's place u across the fan and its index c among n fan beams -> its yaw and pitch offsets from the aim,
-- whether it is lit and whether it is a hit
type Move = (frame: Frame, layout: Layout, u: number, c: number, n: number) -> (number, number, boolean, boolean)

local function half(layout: Layout): number
	return math.rad(layout.tuning.Fan.Spread) / 2
end

local MOVES: { [Shape]: Move } = {
	[SHAPE.OpenClose] = function(frame, layout, u)
		local hit = LaserField.hit(frame, layout.tuning, false)
		local open = if hit then 1 else layout.tuning.Fan.Narrow
		return u * half(layout) * open, 0, true, hit
	end,
	[SHAPE.Sweep] = function(frame, layout, u)
		local swing = math.rad(layout.tuning.Fan.Sweep) * LaserField.swing(frame, layout.tuning)
		return u * half(layout) + swing * math.sin(LaserField.turn(frame)), 0, true, false
	end,
	[SHAPE.Ripple] = function(frame, layout, u, c, n)
		return u * half(layout), 0, c == LaserField.chase(frame, n, true), false
	end,
	[SHAPE.Scissor] = function(frame, layout, u)
		local turn = LaserField.turn(frame)
		local side = if u < 0 then -1 elseif u > 0 then 1 else 0
		local part = math.rad(layout.tuning.Fan.Scissor) * LaserField.swing(frame, layout.tuning)
		return u * half(layout) * math.cos(turn), side * part * math.sin(turn), true, false
	end,
	[SHAPE.Cone] = function(frame, layout, _u, c, n)
		local fan = layout.tuning.Fan
		local closed = math.clamp(frame.bar / frame.length, 0, 1) * fan.ConeClose
		local radius = math.rad(fan.Cone) * (1 - closed)
		local a = TURN * (c - 1) / n + LaserField.turn(frame)
		return radius * math.cos(a), radius * math.sin(a), true, false
	end,
	[SHAPE.HeightWave] = function(frame, layout, u, c, n)
		local wave = math.rad(layout.tuning.Fan.Wave) * LaserField.swing(frame, layout.tuning)
		return u * half(layout), wave * math.sin(LaserField.turn(frame) - TURN * (c - 1) / n), true, false
	end,
	[SHAPE.FlickerChase] = function(frame, layout, u, c, n)
		local lit = c == LaserField.chase(frame, n, false)
		return u * half(layout), 0, lit, lit
	end,
	[SHAPE.Roll] = function(frame, layout, u)
		local a = LaserField.turn(frame)
		local r = u * half(layout)
		return r * math.cos(a), r * math.sin(a), true, false
	end,
	[SHAPE.SlowFan] = function(frame, layout, u)
		local drift = math.rad(layout.tuning.Fan.Drift) * LaserField.swing(frame, layout.tuning)
		return u * half(layout) + drift * math.sin(LaserField.turn(frame)), 0, true, false
	end,
}

-- the moves that tilt beams down from the aim (roll and scissor): each beam keeps at or over the dip that meets the
-- clearance plane at the wall face its plan line reaches (wallDip), so it never asks its laser for a target under it
local HELD: { [Shape]: true } = { [SHAPE.Roll] = true, [SHAPE.Scissor] = true }

local SHAPES: { Shape } = {}
for shape in MOVES do
	table.insert(SHAPES, shape)
end
table.sort(SHAPES)

local LaserFanMoves = {}

LaserFanMoves.Shapes = table.freeze(SHAPES)

-- the lowest pitch from emitter i along a world yaw whose line meets the clearance plane at the wall face (the stands'
-- inner radius, LaserHeadroom.wall); none without stands or a wall ahead
local function wallDip(layout: Layout, i: number, yaw: number): number
	local p = layout.emitters[i].position
	local run = LaserHeadroom.wall(layout.bounds, p, p.x + math.cos(yaw), p.y + math.sin(yaw))
	if run == nil then
		return -math.huge
	end
	return -math.atan2(p.z - layout.bounds.low, run)
end

-- one emitter's fan: its fan beams by the move, its yaw turned by sign (1, or -1 for the mirror image), the rest dark
local function drawFan(layout: Layout, frame: Frame, move: Move, i: number, held: boolean, sign: number)
	local e = layout.emitters[i]
	local yaw, pitch, reach = LaserField.fanAim(layout, i, frame.meet)
	local first, n = LaserField.fanBeams(layout, i)
	for k, b in layout.beams[i] do
		local c = k - first + 1
		if c >= 1 and c <= n then
			local turned, dpitch, lit, hit = move(frame, layout, LaserField.spread(LaserField.place(frame, c), n), c, n)
			local dyaw = sign * turned
			local beamPitch = pitch + dpitch
			if held then
				beamPitch = math.max(beamPitch, wallDip(layout, i, yaw + dyaw))
			end
			local x, y, z = LaserField.along(e.position, yaw + dyaw, beamPitch, reach)
			LaserField.put(layout, i, k, x, y, z, lit, hit, false)
		else
			b.lit, b.hit = false, false
		end
	end
end

-- every beam of emitter i dark (a laser the sync leaves out)
local function dark(layout: Layout, i: number)
	for _, b in layout.beams[i] do
		b.lit, b.hit = false, false
	end
end

-- one emitter's fan under the frame's sync: a lagging laser draws the frame's time less its lag (the frame's bar and
-- beat set for the call and given back as they were, as LaserDraw.draw sets the layout's), a dark one nothing
local function drawSynced(layout: Layout, frame: Frame, move: Move, i: number, held: boolean)
	local lag, sign = LaserSync.offset(layout.tuning.Sync, frame.sync, layout, i)
	if sign == 0 then
		dark(layout, i)
		return
	end
	if lag == 0 then
		drawFan(layout, frame, move, i, held, sign)
		return
	end
	local bar, beat = frame.bar, frame.beat
	frame.bar, frame.beat = bar - lag / frame.barBeats, (beat - lag) % frame.barBeats
	drawFan(layout, frame, move, i, held, sign)
	frame.bar, frame.beat = bar, beat
end

function LaserFanMoves.evaluate(shape: Shape, layout: Layout, frame: Frame, members: { number }?): boolean
	local move = MOVES[shape]
	if move == nil then
		return false
	end
	local held = HELD[shape] == true
	for _, i in LaserField.select(layout, members) do
		if layout.member[i] then
			if frame.sync == nil then
				drawFan(layout, frame, move, i, held, 1)
			else
				drawSynced(layout, frame, move, i, held)
			end
		end
	end
	return true
end

return table.freeze(LaserFanMoves)
