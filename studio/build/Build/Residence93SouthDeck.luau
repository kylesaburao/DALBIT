--!strict
-- Sheet 01, measured in metres about the centre of the 3.60 m walnut desk.
-- The performer stands on −V. Separate play and transport keys address the
-- same spindle, while the mixer's last strip controls room output.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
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

-- Deck faces and caps share an eased footprint. The spindles stay
-- native X-axis cylinders so live position markers rotate about their axis.
local function cap(
	m: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	d: number,
	h0: number,
	h1: number,
	r: number,
	finish: N.Finish
)
	return Form.rounded(m, name, U + x, V + y, w, d, h0, h1, 0, r, finish, DECOR)
end
local function band(
	m: Instance,
	name: string,
	x: number,
	y: number,
	r: number,
	lo: number,
	hi: number,
	t: number,
	finish: N.Finish
)
	return Form.rim(m, name, U + x, V + y, 2 * r, 2 * r, lo, hi, 0, r, t, finish, DECOR)
end
local function frame(m: Model, name: string, x: number, width: number, depth: number)
	cap(m, name, x, -0.011, width, depth, H, PANEL - 0.009, 0.036, P.Hood)
	cap(m, "Faceplate", x, -0.011, width - 0.012, depth - 0.012, PANEL - 0.009, PANEL, 0.031, P.Charcoal)
	Form.rim(
		m,
		"ProtectiveEdge",
		U + x,
		V - 0.011,
		width + 0.004,
		depth + 0.004,
		PANEL - 0.021,
		PANEL - 0.007,
		0,
		0.038,
		0.006,
		P.Fin,
		DECOR
	)
	for _, s in BOTH do
		local a = x + s * (width / 2 - 0.034)
		for _, j in BOTH do
			local b = -0.011 + j * (depth / 2 - 0.035)
			dial(m, "Screw", a, b, 0.008, PANEL, PANEL + 0.004, P.Stainless)
			part(m, "Nick", a, b, 0.012, 0.003, PANEL + 0.004, PANEL + 0.006, P.Fin)
		end
		-- Connectors and locking centres are visible to listeners.
		local rear = V - 0.011 + depth / 2
		for i = 0, 1 do
			local u = U + x + s * (0.141 + 0.056 * i)
			N.tube(m, "Jack", u, rear, H + 0.038, u, rear + 0.025, H + 0.038, 0.021, P.Stainless, DECOR)
			N.tube(m, "Socket", u, rear + 0.025, H + 0.038, u, rear + 0.03, H + 0.038, 0.013, P.Fin, DECOR)
		end
	end
end

local function knob(m: Instance, name: string, x: number, y: number, r: number)
	dial(m, "Detent", x, y, r + 0.006, PANEL, PANEL + 0.004, P.Stainless)
	dial(m, name, x, y, r, PANEL + 0.004, PANEL + 0.035, P.Grate)
	dial(m, "Satin", x, y, r * 0.89, PANEL + 0.035, PANEL + 0.041, P.Fin)
	for i = 1, 6 do
		local a = i * math.pi / 3
		dial(m, "Knurl", x + r * math.cos(a), y + r * math.sin(a), r * 0.11, PANEL + 0.007, PANEL + 0.033, P.Charcoal)
	end
	return part(m, "Pointer", x, y + r * 0.52, 0.005, r * 0.87, PANEL + 0.041, PANEL + 0.045, P.Ceramic)
end

-- Raised scope with abstract level traces. No song, tempo or track data.
local function scope(m: Model, x: number)
	local y = 0.282
	cap(m, "DisplayHood", x, y, 0.454, 0.222, PANEL, PANEL + 0.065, 0.022, P.Fin)
	Form.rim(
		m,
		"ScopeBezel",
		U + x,
		V + y,
		0.452,
		0.22,
		PANEL + 0.065,
		PANEL + 0.077,
		0,
		0.021,
		0.011,
		P.Stainless,
		DECOR
	)
	cap(m, "Lens", x, y, 0.429, 0.197, PANEL + 0.065, PANEL + 0.071, 0.01, GLASS)
	local face = PANEL + 0.071
	local function signal(i: number)
		local a = 0.016 + 0.047 * math.abs(math.cos(i * 0.166))
		return V + y + a * math.sin(i * 1.39) * math.cos(i * 0.44)
	end
	for i = -32, 31 do
		local c = if i < 0 then ICE else CREAM
		local pitch = 0.0061
		N.tube(
			m,
			"Pulse",
			U + x + i * pitch,
			signal(i),
			face + 0.002,
			U + x + (i + 1) * pitch,
			signal(i + 1),
			face + 0.002,
			0.002,
			c,
			DECOR
		)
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
		local dx = x + (i - 4.5) * 0.052
		cap(m, "HotCue", dx, 0.14, 0.041, 0.039, PANEL, PANEL + 0.016, 0.008, colour)
		cap(m, "Pad", dx, 0.14, 0.032, 0.03, PANEL + 0.016, PANEL + 0.02, 0.006, P.Hood)
	end
end

local function jog(m: Model, x: number): BasePart
	local y = -0.14
	local top = PANEL + 0.047
	dial(m, "Bearing", x, y, 0.207, PANEL, PANEL + 0.014, P.Fin)
	band(m, "JogWheel", x, y, 0.196, PANEL + 0.014, top, 0.044, P.Grate)
	band(m, "OuterRing", x, y, 0.202, PANEL + 0.014, top - 0.011, 0.006, P.Stainless)
	dial(m, "TurnPlate", x, y, 0.152, PANEL + 0.014, top, P.Fin)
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
	band(m, "SeekRing", x, y, 0.144, top + 0.009, top + 0.012, 0.004, P.Stainless)
	band(m, "JogLens", x, y, 0.083, top + 0.009, top + 0.018, 0.008, P.Celadon)
	local hub = dial(m, "PositionDisplay", x, y, 0.075, top + 0.009, top + 0.018, Fit.ink)
	dial(m, "Spindle", x, y, 0.026, top + 0.018, top + 0.024, ICE)
	part(m, "Needle", x, y + 0.048, 0.008, 0.037, top + 0.018, top + 0.023, CREAM)
	return hub
end

local function slot(m: Model, x: number, y: number, travel: number)
	cap(m, "Track", x, y, 0.016, travel, PANEL, PANEL + 0.005, 0.008, P.Black)
	Form.rim(
		m,
		"TrackGuide",
		U + x,
		V + y,
		0.025,
		travel + 0.01,
		PANEL,
		PANEL + 0.007,
		0,
		0.012,
		0.004,
		P.Stainless,
		DECOR
	)
	for i = -2, 2 do
		part(m, "Division", x - 0.022, y + i * travel / 5, 0.012, 0.004, PANEL, PANEL + 0.005, P.Stainless)
	end
	local key = cap(m, "Slider", x, y + 0.014, 0.05, 0.03, PANEL + 0.007, PANEL + 0.035, 0.006, P.Fin)
	for _, s in BOTH do
		part(m, "Flute", x, y + 0.014 + s * 0.009, 0.041, 0.004, PANEL + 0.035, PANEL + 0.039, P.Grate)
	end
	part(m, "Line", x, y + 0.014, 0.047, 0.005, PANEL + 0.035, PANEL + 0.039, P.Oak)
	return key
end

local function player(m: Model, x: number): BasePart
	frame(m, "Player", x, 0.62, 0.886)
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
	R.deck(key("Cue", -0.246, AMBER), spindle, R.Deck.Cue, ROOM)
	for _, s in BOTH do
		N.boxAt(
			m,
			"PlayMark",
			U + x - 0.254,
			V - 0.36 + s * 0.009,
			PANEL + 0.028,
			0.038,
			0.006,
			0.004,
			-s * 28,
			ICE,
			DECOR
		)
	end
	band(m, "CueMark", x - 0.254, -0.246, 0.021, PANEL + 0.026, PANEL + 0.03, 0.005, AMBER)
	local loop = cap(m, "Loop", x - 0.119, -0.383, 0.088, 0.048, PANEL, PANEL + 0.016, 0.012, P.Brass)
	local exit = cap(m, "Release", x - 0.018, -0.383, 0.088, 0.048, PANEL, PANEL + 0.016, 0.012, P.Grate)
	local sync = cap(m, "Sync", x + 0.083, -0.383, 0.088, 0.048, PANEL, PANEL + 0.016, 0.012, P.Stainless)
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
		cap(m, "ChannelCue", x, -0.105, 0.062, 0.031, PANEL, PANEL + 0.016, 0.007, if index == 2 then AMBER else P.Fin)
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
	frame(m, "Chassis", 0, 0.68, 0.89)
	channel(N.model(m, "LineA"), 1, left)
	channel(N.model(m, "LineB"), 2, right)
	channel(N.model(m, "Phono"), 3, phono)
	channel(N.model(m, "MainBus"), 4, nil)
	for i = 1, 7 do
		knob(m, "Phones", -0.27, 0.42 - i * 0.093, 0.03)
		knob(m, "Effects", 0.27, 0.42 - i * 0.093, 0.03)
	end
	part(m, "CrossSlot", 0, -0.37, 0.33, 0.016, PANEL, PANEL + 0.005, P.Hood)
	cap(m, "Crossfader", -0.032, -0.37, 0.028, 0.067, PANEL + 0.005, PANEL + 0.037, 0.009, P.Stainless)
	part(m, "Index", -0.032, -0.37, 0.004, 0.063, PANEL + 0.037, PANEL + 0.041, P.Hood)
	for _, s in BOTH do
		for i = 1, 7 do
			part(
				m,
				"PanIndex",
				s * i * 0.022,
				-0.391,
				0.004,
				if i == 7 then 0.016 else 0.009,
				PANEL,
				PANEL + 0.004,
				P.Stainless
			)
		end
	end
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
	cap(m, "SuspendedBase", x, 0, 0.7, 0.8, H + 0.04, h, 0.051, P.Grate)
	local disc = x - 0.04
	dial(m, "Rim", disc, 0, 0.263, h, h + 0.03, P.Stainless)
	dial(m, "Mat", disc, 0, 0.257, h + 0.03, h + 0.037, P.Grate)
	dial(m, "LP", disc, 0, 0.25, h + 0.037, h + 0.047, P.Black)
	for i = 1, 7 do
		band(m, "Groove", disc, 0, 0.25 - 0.021 * i, h + 0.047, h + 0.05, 0.003, GLASS)
	end
	local label = dial(m, "Paper", disc, 0, 0.077, h + 0.047, h + 0.054, Fit.ink)
	dial(m, "Pin", disc, 0, 0.008, h + 0.054, h + 0.071, P.Brass)
	dial(m, "Pivot", x + 0.254, 0.282, 0.047, h, h + 0.12, P.Stainless)
	local z = h + 0.117
	N.tube(m, "Weight", U + x + 0.254, V + 0.301, z, U + x + 0.256, V + 0.368, z, 0.032, P.Fin, DECOR)
	band(m, "ToneBearing", x + 0.254, 0.282, 0.055, h + 0.068, h + 0.086, 0.009, P.Brass)
	N.tube(m, "Arm", U + x + 0.254, V + 0.282, z, U + x + 0.241, V - 0.018, z, 0.008, P.Brass, DECOR)
	N.tube(m, "Headshell", U + x + 0.241, V - 0.018, z, U + x + 0.158, V - 0.12, z, 0.008, P.Stainless, DECOR)
	part(m, "Stylus", x + 0.158, -0.12, 0.029, 0.06, h + 0.05, z + 0.008, P.Brass)
	R.device(dial(m, "Start", x - 0.255, -0.322, 0.043, h, h + 0.017, P.Fin), label, R.Device.Vinyl, ROOM)
	return label
end

local function headphones(parent: Model)
	local m = N.model(parent, "Headphones")
	local x = 1.39
	cap(m, "LinedTray", x, 0, 0.68, 0.8, H, H + 0.016, 0.061, P.Bark)
	Form.rim(m, "TrayRim", U + x, V, 0.68, 0.8, H + 0.016, H + 0.037, 0, 0.061, 0.023, P.Walnut, DECOR)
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
	local z = H + 0.096
	local crown = N.cf(U + x, V - 0.25, z, 180)
	Fit.arc(m, "Band", crown, 0.15, 0.175, 180, 0.029, P.Hood)
	Fit.arc(m, "HeadPad", crown, 0.123, 0.15, 103, 0.038, Fit.ink)
	Fit.arc(m, "Yoke", crown, 0.175, 0.181, 180, 0.019, P.Stainless)
	for _, s in BOTH do
		local a = U + x + s * 0.16
		N.tube(m, "Cup", a - s * 0.052, V - 0.253, z, a + s * 0.023, V - 0.253, z, 0.072, P.Lacquer, DECOR)
		Fit.bezel(m, "Pad", N.cf(a - s * 0.064, V - 0.253, z, 90), 0.146, 0.146, 0.024, 0.073, 0.023, Fit.ink)
		N.tube(m, "CupCap", a + s * 0.023, V - 0.253, z, a + s * 0.029, V - 0.253, z, 0.047, P.Brass, DECOR)
	end
end

local function amplifier(parent: Model, centre: number)
	local m = N.model(parent, "Amplifier")
	local y = V + D / 2 - 0.045
	Form.rounded(m, "VentBay", centre, y - 0.22, 0.8, 0.44, 0.196, 0.735, 0, 0.038, P.Hood, DECOR)
	local stock = Instance.new("Folder")
	local plate = N.boxAt(stock, "Plate", centre, y + 0.008, 0.689, 0.723, 0.016, 0.074, 0, P.Fin, DECOR)
	local vents: { BasePart } = {}
	for i = -6, 6 do
		local x = centre + i * 0.05
		local cut = Fit.face(stock, "Vent", N.cf(x, y + 0.008, 0.689), 0.023, 0.049, 0.04, 0.011, P.Fin)
		table.insert(vents, cut)
	end
	Form.combine(m, "PerforatedGrille", { plate }, vents, P.Fin, DECOR)
	stock:Destroy()
	Fit.bezel(m, "Escutcheon", N.cf(centre, y + 0.007, 0.469), 0.739, 0.363, 0.014, 0.047, 0.009, P.Brass)
	for _, s in BOTH do
		local x = centre + s * 0.335
		for _, z in { 0.321, 0.619 } do
			N.tube(m, "Screw", x, y, z, x, y + 0.008, z, 0.009, P.Stainless, DECOR)
		end
	end
	for _, s in BOTH do
		local x = centre + s * 0.177
		local face = N.boxAt(m, "Meter", x, y + 0.007, 0.536, 0.251, 0.014, 0.151, 0, AMBER, DECOR)
		Fit.bezel(m, "GaugeBead", N.cf(x, y + 0.012, 0.536), 0.283, 0.177, 0.023, 0.028, 0.018, P.Brass)
		N.tube(m, "Pivot", x, y + 0.014, 0.48, x, y + 0.026, 0.48, 0.013, P.Hood, DECOR)
		N.Kit.light(face, "Panel", Enum.NormalId.Front).Range = 0.42 / N.MetresPerStud
		N.tube(m, "Needle", x, y + 0.02, 0.468, x + s * 0.051, y + 0.02, 0.59, 0.006, P.Hood, DECOR)
		for i = -3, 3 do
			local u = x + i * 0.029
			local tick = N.boxAt(
				m,
				"Gauge",
				u,
				y + 0.017,
				0.595 - i * i * 0.002,
				0.005,
				0.006,
				if i % 2 == 0 then 0.022 else 0.014,
				0,
				P.Fin,
				DECOR
			)
			tick.CFrame *= CFrame.Angles(0, 0, -i * 0.148)
		end
		N.tube(m, "Gain", centre + s * 0.288, y, 0.322, centre + s * 0.288, y + 0.047, 0.322, 0.043, P.Fin, DECOR)
	end
end

local function build(parent: Instance)
	local m = N.model(parent, "ListeningDesk")
	Form.rounded(m, "Isolation", U, V, W - 0.32, D - 0.18, 0, 0.112, 0, 0.107, P.Fin)
	Form.rounded(m, "Case", U, V - 0.218, W - 0.1, 0.604, 0.112, 0.858, 0, 0.067, P.Walnut)
	Form.rounded(m, "Shelf", U, V + 0.323, W - 0.1, 0.478, 0.112, 0.196, 0, 0.071, P.Walnut)
	Form.rounded(m, "Walnut", U, V, W, D, 0.858, H, 0, 0.108, P.Walnut)
	Form.rim(m, "Line", U, V, W + 0.004, D + 0.004, 0.873, 0.882, 0, 0.11, 0.014, P.Brass, DECOR)
	for _, s in BOTH do
		local rear = U + s * 0.855
		Fit.face(m, "ServiceDoor", N.cf(rear, V - 0.529, 0.495), 1.592, 0.602, 0.018, 0.078, P.Bark)
		Fit.bezel(m, "Rebate", N.cf(rear, V - 0.54, 0.495), 1.529, 0.54, 0.008, 0.047, 0.011, P.Oak)
		for _, side in BOTH do
			local a = rear + side * 0.656
			N.tube(m, "Socket", a, V - 0.538, 0.633, a, V - 0.547, 0.633, 0.034, P.Brass, DECOR)
			N.tube(m, "Jack", a, V - 0.547, 0.633, a, V - 0.551, 0.633, 0.021, P.Hood, DECOR)
		end
		for _, x in { 0.84, 1.722 } do
			part(m, "Jamb", s * x, 0.348, 0.048, 0.43, 0.196, 0.858, P.Bark)
		end
		for i = 1, 23 do
			local x = s * (0.873 + i * 0.034)
			if i % 3 == 1 or i % 4 == 0 then
				for _, z in { 0.248, 0.735 } do
					part(m, "Foil", x, 0.559, 0.031, 0.004, z, z + 0.008, P.Brass)
				end
			end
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
