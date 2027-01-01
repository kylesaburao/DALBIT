--!strict
-- Operable curtains author open against the jamb. Each pleat has its
-- own cross-section. The runtime unfolds a complete course along local X.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Fit = require("./Residence93SuitesFit")
local Form = require("./Residence93Form")
local R = require("./Residence93")
local Shell = require("./ResidenceRooms")
local Plan = require("./Residence93Plan")
local P, D = N.P, Fit.decor
local K = N.Kit.Residence
local M = N.MetresPerStud
local FRONT = 0.16
local CLEAR = 0.035
local DROP = K.ViewHead + N.Kit.Detail.BRASS_LINE * M
local OFFSET = 0.059 -- track centres either side of the suite box centre
local TRACK, RISE = 0.042, 0.025
local SHEER_KEY, SHADE_KEY = 1.174, 1.037
local PLATE = 0.14
local TOE, CROWN = 0.044, 0.128
local INSET = 0.067 -- sheer course measured from the glass
local STAGGER = 0.018
local WELT = N.Kit.Detail.WELT_D * M
local OVERLAP = 0.09
local EAST_CENTRE, EAST_LIGHT = 28.64, 5.32
-- Both eastern hems meet the hearth return and lap the opposite jamb.
local EAST_HEM = Plan.rooms.Sitting.v1 - Plan.typical / 2 - (EAST_CENTRE + EAST_LIGHT / 2 + OVERLAP)
local BLACK: N.Finish = { P.Fabric[1], P.Black[2], Transparency = P.SmokedBronze.Transparency }
local CLOTH: N.Options = table.freeze({ decor = true, CastShadow = false })
local BOTH = table.freeze({ R.Slide.Sheer, R.Slide.Blackout } :: { R.Slide })
local LABEL = table.freeze({ pleat = "Pleat", key = "Rocker", track = "Runner", drive = "Motor", led = "Pilot" })
local POCKET = "CurtainPocket"
local LINING, GUIDES = "Lining", "BlackoutGuides"

local function fabric(
	f: Fit.Plane,
	w: number,
	sign: number,
	y: number,
	bottom: number,
	top: number,
	finish: N.Finish,
	recessed: boolean?
)
	local count = math.ceil(w / 0.245)
	local pitch = R.CurtainStack * w / count
	-- Alternate folds keep a flat overlapping depth at each seam.
	-- Width alone expands, so the course closes without slits.
	local radius = pitch * 0.36
	local stagger, depth = STAGGER, STAGGER + 2 * radius + WELT
	if recessed then
		-- Reserve the entire swept sheer envelope before setting the rear
		-- track. Leave half a welt each side of its tighter folds.
		local space = INSET - depth / 2
		stagger = WELT / 2
		depth = space - WELT - stagger
		radius = (depth - stagger - WELT / 2) / 2
		y = (space - stagger) / 2
	end
	assert(depth - 2 * radius > stagger, "Residence93SuitesDrapery: open seam at pleat ends")
	for i = 1, count do
		local at = sign * (w / 2 - (i - 0.5) * pitch)
		Fit.pad(f, LABEL.pleat, at, y + (i % 2) * stagger, pitch, depth, bottom, top, radius, finish, CLOTH)
	end
end

-- Where a suite pocket stands proud of the reveal, close the sightline
-- around the end folds and behind the runner. The east return itself
-- receives the fixed edge. Guide stock never enters the glazed opening.
local function guides(rear: BasePart, east: boolean): Model
	local m = Instance.new("Model")
	m.Name = GUIDES
	local depth = FRONT - OFFSET
	local width = rear.Size.X * M
	local lip = WELT
	local shift = if east then EAST_HEM else 0
	local wall = rear.CFrame * CFrame.new(0, -(DROP + RISE / 2) / M, depth / M)
	local function guide(name: string, x: number, bottom: number, top: number, w: number, d: number)
		local cf = wall * CFrame.new(x / M, (bottom + top) / (2 * M), -d / (2 * M))
		Form.place(m, name, cf, w, d, top - bottom, 0, P.Fin, D)
	end
	for _, sign in Fit.sides do
		if not east or sign < 0 then
			guide("EdgeGuide", shift + sign * (width + lip) / 2, CLEAR, DROP, lip, depth + TRACK / 2)
		end
	end
	guide("HemGuide", shift, CLEAR - lip, CLEAR, width, depth + TRACK / 2)
	guide("HeadGuide", 0, DROP, DROP + RISE, width, depth - TRACK / 2)
	if east then
		-- Complete the short step from the runner end to the hearth wall.
		guide("RunnerEnd", (width + shift) / 2, DROP, DROP + RISE, shift, depth + TRACK / 2)
	end
	return m
end

local function key(frame: Fit.Plane, x: number, y: number, elevation: number): BasePart
	local button = Fit.face(frame, LABEL.key, x, y, 0.076, 0.015, elevation, elevation + 0.084, 0.021, P.Brass)
	frame.panel(LABEL.led, x, y + 0.012, 0.028, 0.009, elevation + 0.018, elevation + 0.03, P.Glow, D)
	return button
end

local function layer(
	m: Model,
	frame: Fit.Plane,
	u: number,
	v: number,
	yaw: number,
	w: number,
	kind: R.Slide,
	sign: number
)
	local sheer = kind == R.Slide.Sheer
	local pleats = N.model(m, kind)
	local east = yaw == 90
	local f = Fit.at(pleats, u, v + (if east then EAST_HEM else 0), yaw)
	local y = if sheer then OFFSET else -OFFSET
	local x = sign * (w / 2 - 0.086)
	local runner = frame.panel(LABEL.track, 0, y, w, TRACK, DROP, DROP + RISE, P.Fin, D)
	if not sheer then
		guides(runner, east).Parent = m
	end
	Fit.pad(frame, LABEL.drive, x, y, 0.152, 0.082, DROP + RISE, DROP + 0.109, 0.033, P.Hood, D)
	frame.panel("TrackStop", -x, y, 0.052, 0.082, DROP + RISE, DROP + 0.109, P.Brass, D)
	fabric(f, w, sign, y, CLEAR, DROP, if sheer then BLACK else P.CharcoalWool)
	local button = key(frame, x, 0.174, if sheer then SHEER_KEY else SHADE_KEY)
	R.slide(button, pleats, kind, f.move(sign * w, 0))
end

local function rail(parent: Instance, a: number, b: number, yaw: number, opening: number, sign: number)
	local m = N.model(parent, POCKET)
	local w = opening + 2 * OVERLAP
	local u, v = F.offset(a, b, yaw, 0, FRONT)
	local f = Fit.at(m, u, v, yaw)
	local p = f.panel
	Fit.pad(f, "Box", 0, 0, w, FRONT * 2, DROP + 0.109, DROP + 0.146, 0.041, P.Walnut, D)
	Fit.face(f, "Valance", 0, FRONT - 0.012, w, 0.024, DROP - 0.056, DROP + 0.109, 0.042, P.Oak)
	p("Shadow", 0, FRONT - 0.012, w, 0.024, DROP - 0.068, DROP - 0.056, P.Brass, D)
	p("ControlStile", sign * (w / 2 - 0.086), 0.138, 0.136, 0.057, CLEAR, DROP - 0.068, P.Fin, D)
	for i = 1, #BOTH do
		layer(m, f, u, v, yaw, w, BOTH[i], sign)
	end
end

local function primary(parent: Instance)
	local a, b = Shell.innerGlass[4], Shell.innerGlass[5]
	local inset = Shell.wall / math.sqrt(2)
	rail(parent, (a[1] + b[1]) / 2 - inset, (a[2] + b[2]) / 2 - inset, 135, K.DiagonalWidth, 1)
	rail(parent, 42, Plan.faceV, 180, 5.6, -1)
	rail(parent, Plan.faceU, EAST_CENTRE, 90, EAST_LIGHT, 1)
end

local function west(parent: Instance, lo: number, hi: number)
	rail(parent, -Plan.faceU, (lo + hi) / 2, -90, hi - lo, 1)
end
local function north(parent: Instance, u: number)
	rail(parent, u, Plan.faceV, 180, 5.6, 1)
end
-- Recessed twin courses share a concealed head and drive housing. The
-- bridge keys sit side by side on the rail. Stack the cinema keys clear
-- of its neighbouring scene switch and projection controls.
local function inset(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	w: number,
	sill: number,
	head: number,
	sign: number,
	remote: { u: number, v: number, yaw: number, elevation: number? }?,
	includeBlackout: boolean
): BasePart
	local m = N.model(parent, POCKET)
	local f = Fit.at(m, u, v, yaw)
	local pleats = N.model(m, R.Slide.Sheer)
	fabric(Fit.at(pleats, u, v, yaw), w, sign, INSET, sill, head, BLACK)
	local x = sign * (w / 2 - 0.086)
	local track = Shell.wall - 0.036
	local bottom = head - RISE
	f.panel(LABEL.track, 0, track, w, TRACK, bottom, head, P.Fin, D)
	Fit.pad(f, LABEL.drive, x, track, 0.152, 0.052, bottom - 0.084, bottom, 0.023, P.Hood, D)
	f.panel("TrackStop", -x, track, 0.052, 0.052, bottom - 0.084, bottom, P.Brass, D)
	if not remote then
		f.panel("ControlStile", x, track, 0.136, 0.052, sill, bottom - 0.084, P.Fin, D)
	end
	local function bind(home: Model, cloth: Model, kind: R.Slide): BasePart
		local sheer = kind == R.Slide.Sheer
		local button: BasePart
		if remote then
			local panel = Fit.at(home, remote.u, remote.v, remote.yaw)
			local base = remote.elevation or (if sheer then SHEER_KEY else SHEER_KEY - CROWN - TOE)
			local at = if not sheer and remote.elevation ~= nil then -PLATE else 0
			Fit.face(panel, "Backplate", at, 0.018, PLATE, 0.036, base - TOE, base + CROWN, 0.028, P.Fin)
			button = key(panel, at, 0.0435, base)
		else
			button = key(Fit.at(home, u, v, yaw), x, track + 0.0335, if sheer then SHEER_KEY else SHADE_KEY)
		end
		R.slide(button, cloth, kind, f.move(sign * w, 0))
		return button
	end
	local button = bind(m, pleats, R.Slide.Sheer)
	if includeBlackout then
		local lining = N.model(m, LINING)
		local rear = N.model(lining, R.Slide.Blackout)
		fabric(Fit.at(rear, u, v, yaw), w, sign, 0, sill, head, P.CharcoalWool, true)
		bind(lining, rear, R.Slide.Blackout)
	end
	return button
end

-- A wider two-bar rocker sits immediately above one individual key.
-- The common button axes are X across, Y towards the room and Z up.
local function groupKey(parent: Instance, rocker: CFrame, room: string)
	local m = N.model(parent, "RoomKey")
	local scale = N.MetresPerStud
	local at = rocker * CFrame.new(0, 0, 0.144 / scale)
	local function pad(
		name: string,
		forward: number,
		z: number,
		w: number,
		h: number,
		d: number,
		r: number,
		finish: N.Finish
	)
		return Form.place(m, name, at * CFrame.new(0, forward / scale, z / scale), w, h, d, r, finish, D)
	end
	pad("Bezel", -0.016, 0, 0.132, 0.118, 0.044, 0.021, P.Fin)
	local button = pad("RoomRocker", 0.014, 0, 0.108, 0.091, 0.016, 0.016, P.Brass)
	for _, side in Fit.sides do
		pad("Bar", 0.024, side * 0.011, 0.051, 0.009, 0.004, 0.004, P.Black)
	end
	R.sheers(button, room)
	return button
end
return table.freeze({
	west = west,
	north = north,
	primary = primary,
	inset = inset,
	groupKey = groupKey,
	black = BLACK,
	eastHem = EAST_HEM,
	pocket = POCKET,
	lining = LINING,
	guideName = GUIDES,
	guides = guides,
	track = LABEL.track,
	spacing = 2 * OFFSET,
	pleat = LABEL.pleat,
})
