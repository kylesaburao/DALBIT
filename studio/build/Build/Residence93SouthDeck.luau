--!strict
-- Sheet 01, measured in metres about the centre of the 3.60 m walnut desk.
-- The performer stands on −V. Separate play and transport keys address the
-- same spindle, while the mixer's last strip controls room output.
local N = require("./ResidenceNative")
local Fit = require("./Residence93SouthFit")
local R = require("./Residence93")
local P, DECOR, BOTH = N.P, Fit.decor, Fit.both
local ROOM = R.Room.Listening
local U, V = 1, -41.8
local W, D, H = 3.6, 1.15, 0.94
local PANEL = H + 0.083
local GLASS = P.Lacquer
local ICE = table.freeze({ P.Glow[1], P.Celadon[2] })
local AMBER = table.freeze({ P.Glow[1], P.Brass[2] })
local CREAM = table.freeze({ P.Glow[1], P.Oak[2] })
local function part(
	m: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	d: number,
	h0: number,
	h1: number,
	finish: N.Finish
)
	return N.boxAt(m, name, U + x, V + y, (h0 + h1) / 2, w, d, h1 - h0, 0, finish, DECOR)
end
local function dial(
	m: Instance,
	name: string,
	x: number,
	y: number,
	r: number,
	h0: number,
	h1: number,
	finish: N.Finish
)
	return N.cylinder(m, name, U + x, V + y, h0, h1, r, finish, DECOR)
end

local function knob(m: Instance, name: string, x: number, y: number, r: number)
	dial(m, "Detent", x, y, r + 0.006, PANEL, PANEL + 0.004, P.Stainless)
	dial(m, name, x, y, r, PANEL + 0.004, PANEL + 0.041, P.Grate)
	return part(m, "Pointer", x, y + r * 0.52, 0.005, r * 0.87, PANEL + 0.041, PANEL + 0.045, P.Ceramic)
end

-- Raised scope with abstract level traces. No song, tempo or track data.
local function scope(m: Model, x: number)
	local y = 0.282
	part(m, "DisplayHood", x, y, 0.454, 0.222, PANEL, PANEL + 0.065, P.Fin)
	part(m, "Lens", x, y, 0.438, 0.204, PANEL + 0.065, PANEL + 0.071, GLASS)
	local face = PANEL + 0.071
	for i = -20, 20 do
		local amp = 0.015 + 0.038 * math.abs(math.sin(i * 0.7) * math.cos(i * 0.32))
		part(m, "Pulse", x + i * 0.0097, y, 0.005, amp * 1.8, face, face + 0.004, if i % 5 == 0 then AMBER else ICE)
	end
	part(m, "Playhead", x, y, 0.007, 0.178, face + 0.004, face + 0.008, CREAM)
	part(m, "Progress", x - 0.072, y - 0.078, 0.22, 0.008, face, face + 0.004, P.Stainless)
	for i = 1, 4 do
		part(m, "Page", x - 0.256, 0.146 + i * 0.052, 0.046, 0.029, PANEL, PANEL + 0.014, P.Fin)
	end
	knob(m, "Browse", x + 0.257, 0.318, 0.031)
	part(m, "Load", x + 0.257, 0.226, 0.05, 0.038, PANEL, PANEL + 0.012, P.Hood)
	for i = 1, 8 do
		local colour = if i % 4 == 2 then AMBER elseif i % 4 == 3 then CREAM else ICE
		part(m, "HotCue", x + (i - 4.5) * 0.052, 0.14, 0.041, 0.039, PANEL, PANEL + 0.016, colour)
	end
end

local function jog(m: Model, x: number): BasePart
	local y = -0.14
	local top = PANEL + 0.047
	dial(m, "Bearing", x, y, 0.207, PANEL, PANEL + 0.014, P.Fin)
	dial(m, "JogWheel", x, y, 0.196, PANEL + 0.014, top, P.Grate)
	local count = 48
	for i = 1, count do
		local yaw = i * 360 / count
		local a, b = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
		N.boxAt(
			m,
			"Rib",
			U + x + a * 0.177,
			V + y + b * 0.177,
			top + 0.003,
			0.024,
			0.007,
			0.006,
			yaw,
			if i % 6 == 0 then CREAM else P.Stainless,
			DECOR
		)
	end
	dial(m, "Platter", x, y, 0.156, top, top + 0.009, P.Hood)
	local hub = dial(m, "PositionDisplay", x, y, 0.075, top + 0.009, top + 0.018, Fit.ink)
	dial(m, "Spindle", x, y, 0.026, top + 0.018, top + 0.024, ICE)
	part(m, "Needle", x, y + 0.048, 0.008, 0.037, top + 0.018, top + 0.023, CREAM)
	return hub
end

local function slot(m: Model, x: number, y: number, travel: number)
	part(m, "Track", x, y, 0.016, travel, PANEL, PANEL + 0.005, P.Black)
	for i = -2, 2 do
		part(m, "Division", x - 0.022, y + i * travel / 5, 0.012, 0.004, PANEL, PANEL + 0.005, P.Stainless)
	end
	local key = part(m, "Slider", x, y + 0.014, 0.05, 0.03, PANEL + 0.005, PANEL + 0.035, P.Fin)
	part(m, "Line", x, y + 0.014, 0.047, 0.005, PANEL + 0.035, PANEL + 0.039, P.Oak)
	return key
end

local function player(m: Model, x: number): BasePart
	part(m, "Player", x, -0.011, 0.62, 0.886, H, PANEL - 0.009, P.Hood)
	part(m, "Faceplate", x, -0.011, 0.608, 0.874, PANEL - 0.009, PANEL, P.Charcoal)
	scope(m, x)
	local spindle = jog(m, x - 0.018)
	slot(m, x + 0.248, -0.217, 0.303)
	for i = 1, 3 do
		knob(m, "Memory", x - 0.258, 0.118 - i * 0.073, 0.02)
	end
	local function key(name: string, y: number, colour: N.Finish)
		dial(m, "Bezel", x - 0.254, y, 0.051, PANEL, PANEL + 0.012, colour)
		return dial(m, name, x - 0.254, y, 0.042, PANEL + 0.012, PANEL + 0.026, P.Hood)
	end
	R.device(key("Play", -0.36, ICE), spindle, R.Device.Deck, ROOM)
	R.deck(key("Cue", -0.237, AMBER), spindle, R.Deck.Cue, ROOM)
	local loop = part(m, "Loop", x - 0.119, -0.383, 0.088, 0.048, PANEL, PANEL + 0.016, P.Brass)
	local exit = part(m, "Release", x - 0.018, -0.383, 0.088, 0.048, PANEL, PANEL + 0.016, P.Grate)
	local sync = part(m, "Sync", x + 0.083, -0.383, 0.088, 0.048, PANEL, PANEL + 0.016, P.Stainless)
	R.deck(loop, spindle, R.Deck.Loop, ROOM)
	R.deck(exit, spindle, R.Deck.Loop, ROOM)
	R.deck(sync, spindle, R.Deck.Sync, ROOM)
	return spindle
end

local ROWS = table.freeze({ "Trim", "High", "Mid", "Low", "Filter" })
local function channel(m: Model, index: number, source: BasePart?)
	local x = (index - 2.5) * 0.103
	for i, label in ROWS do
		knob(m, label, x, 0.406 - i * 0.085, 0.024)
	end
	for i = 1, 12 do
		local lens = if i > 9 then AMBER elseif i > index + 4 then P.Fin else ICE
		part(m, "Level", x + 0.043, -0.052 + i * 0.022, 0.008, 0.014, PANEL, PANEL + 0.006, lens)
	end
	local cue =
		part(m, "ChannelCue", x, -0.105, 0.062, 0.031, PANEL, PANEL + 0.016, if index == 2 then AMBER else P.Fin)
	local slider = slot(m, x, -0.222, 0.156)
	if source ~= nil then
		R.deck(slider, source, R.Deck.Fader, ROOM)
		R.deck(cue, source, R.Deck.Cue, ROOM)
	else
		R.control(slider, R.Control.Volume, ROOM)
	end
end

local function mixer(parent: Model, left: BasePart, right: BasePart, phono: BasePart)
	local m = N.model(parent, "Mixer")
	part(m, "Chassis", 0, -0.01, 0.68, 0.89, H, PANEL - 0.009, P.Hood)
	part(m, "Faceplate", 0, -0.01, 0.668, 0.878, PANEL - 0.009, PANEL, P.Charcoal)
	channel(N.model(m, "LineA"), 1, left)
	channel(N.model(m, "LineB"), 2, right)
	channel(N.model(m, "Phono"), 3, phono)
	channel(N.model(m, "MainBus"), 4, nil)
	for i = 1, 7 do
		knob(m, "Phones", -0.27, 0.42 - i * 0.093, 0.03)
		knob(m, "Effects", 0.27, 0.42 - i * 0.093, 0.03)
	end
	part(m, "CrossSlot", 0, -0.37, 0.33, 0.016, PANEL, PANEL + 0.005, P.Hood)
	part(m, "Crossfader", -0.032, -0.37, 0.028, 0.067, PANEL + 0.005, PANEL + 0.037, P.Stainless)
end

local function vinyl(parent: Model): BasePart
	local m = N.model(parent, "Turntable")
	local x = -1.42
	for _, s in BOTH do
		for _, t in BOTH do
			dial(m, "Isolator", x + s * 0.25, t * 0.32, 0.054, H, H + 0.04, P.Hood)
		end
	end
	local h = H + 0.114
	part(m, "SuspendedBase", x, 0, 0.7, 0.8, H + 0.04, h, P.Grate)
	local disc = x - 0.04
	dial(m, "Rim", disc, 0, 0.263, h, h + 0.03, P.Stainless)
	dial(m, "Mat", disc, 0, 0.257, h + 0.03, h + 0.037, P.Grate)
	dial(m, "LP", disc, 0, 0.25, h + 0.037, h + 0.047, P.Black)
	for i = 1, 6 do
		dial(
			m,
			"Groove",
			disc,
			0,
			0.245 - 0.024 * i,
			h + 0.047 + (i - 1) * 0.004,
			h + 0.047 + i * 0.004,
			if i % 2 == 0 then GLASS else P.Hood
		)
	end
	local label = dial(m, "Paper", disc, 0, 0.077, h + 0.071, h + 0.078, Fit.ink)
	dial(m, "Pin", disc, 0, 0.008, h + 0.078, h + 0.095, P.Brass)
	dial(m, "Pivot", x + 0.254, 0.282, 0.047, h, h + 0.12, P.Stainless)
	local z = h + 0.117
	N.tube(m, "Arm", U + x + 0.254, V + 0.282, z, U + x + 0.241, V - 0.018, z, 0.008, P.Brass, DECOR)
	N.tube(m, "Headshell", U + x + 0.241, V - 0.018, z, U + x + 0.158, V - 0.12, z, 0.008, P.Stainless, DECOR)
	part(m, "Stylus", x + 0.158, -0.12, 0.029, 0.06, h + 0.05, z + 0.008, P.Brass)
	R.device(dial(m, "Start", x - 0.255, -0.322, 0.043, h, h + 0.017, P.Fin), label, R.Device.Vinyl, ROOM)
	return label
end

local function headphones(parent: Model)
	local m = N.model(parent, "Headphones")
	local x = 1.39
	part(m, "LinedTray", x, 0, 0.68, 0.8, H, H + 0.016, P.Bark)
	for i = 1, 13 do
		part(
			m,
			"SelectedVinyl",
			x,
			0.348 - i * 0.024,
			0.57,
			0.022,
			H + 0.016,
			H + 0.178,
			if i % 3 == 1 then P.Oak elseif i % 3 == 2 then Fit.ink else P.Fin
		)
	end
	local z = H + 0.067
	for i = 1, 16 do
		local a, b = math.pi * (i - 1) / 16, math.pi * i / 16
		N.tube(
			m,
			"Band",
			U + x + 0.16 * math.cos(a),
			V - 0.25 + 0.16 * math.sin(a),
			z,
			U + x + 0.16 * math.cos(b),
			V - 0.25 + 0.16 * math.sin(b),
			z,
			0.019,
			P.Hood,
			DECOR
		)
	end
	for _, s in BOTH do
		local a = U + x + s * 0.16
		N.tube(m, "Cup", a - s * 0.052, V - 0.253, z, a + s * 0.023, V - 0.253, z, 0.072, P.Lacquer, DECOR)
		N.tube(m, "Pad", a - s * 0.065, V - 0.253, z, a - s * 0.052, V - 0.253, z, 0.073, Fit.ink, DECOR)
	end
end

local function amplifier(parent: Model, centre: number)
	local m = N.model(parent, "Amplifier")
	local y = V + D / 2 - 0.045
	N.boxAt(m, "VentBay", centre, y - 0.22, 0.4655, 0.8, 0.44, 0.539, 0, P.Hood, DECOR)
	for i = -6, 6 do
		N.boxAt(m, "Vent", centre + i * 0.05, y + 0.005, 0.69, 0.023, 0.01, 0.046, 0, P.Grate, DECOR)
	end
	for _, s in BOTH do
		local x = centre + s * 0.177
		local face = N.boxAt(m, "Meter", x, y + 0.007, 0.536, 0.251, 0.014, 0.151, 0, AMBER, DECOR)
		N.Kit.light(face, "Panel", Enum.NormalId.Front).Range = 0.42 / N.MetresPerStud
		N.tube(m, "Needle", x, y + 0.02, 0.468, x + s * 0.051, y + 0.02, 0.59, 0.006, P.Hood, DECOR)
		for i = -3, 3 do
			local u = x + i * 0.029
			N.boxAt(m, "Gauge", u, y + 0.017, 0.593, 0.005, 0.006, 0.022, 0, P.Fin, DECOR)
		end
		N.tube(m, "Gain", centre + s * 0.288, y, 0.322, centre + s * 0.288, y + 0.047, 0.322, 0.043, P.Fin, DECOR)
	end
end

local function build(parent: Instance)
	local m = N.model(parent, "ListeningDesk")
	N.boxAt(m, "Isolation", U, V, 0.056, W - 0.32, D - 0.18, 0.112, 0, P.Fin)
	N.boxAt(m, "Case", U, V - 0.218, 0.485, W - 0.1, 0.604, 0.746, 0, P.Walnut)
	N.boxAt(m, "Shelf", U, V + 0.323, 0.154, W - 0.1, 0.478, 0.084, 0, P.Walnut)
	N.boxAt(m, "Walnut", U, V, (H + 0.858) / 2, W, D, H - 0.858, 0, P.Walnut)
	for _, s in BOTH do
		for _, x in { 0.84, 1.722 } do
			part(m, "Jamb", s * x, 0.348, 0.048, 0.43, 0.196, 0.858, P.Bark)
		end
		for i = 1, 23 do
			local x = s * (0.873 + i * 0.034)
			part(
				m,
				"Spine",
				x,
				0.364,
				0.031,
				0.39,
				0.196,
				0.8,
				if i % 3 == 0 then P.Walnut elseif i % 5 == 1 then P.Ceramic else P.Fin
			)
		end
		amplifier(m, U + s * 0.414)
	end
	local phono = vinyl(m)
	local left = player(N.model(m, "DeckA"), -0.675)
	local right = player(N.model(m, "DeckB"), 0.675)
	R.track(left, 1)
	R.track(right, 2)
	mixer(m, left, right, phono)
	headphones(m)
end
return table.freeze({ build = build, u = U, v = V, width = W, depth = D })
