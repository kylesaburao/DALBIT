--!strict
-- Detached trim for the entertainment rooms. Hosts come from the retained
-- South fit-out. Each room receives only fixed, non-interactive stock.
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Room = require("./Residence93Names").Room
local Glass = require("./Residence93EastCabinets").Stock.Glass
local P, M, D = N.P, N.MetresPerStud, N.Kit.Detail
local shift, solid, rim = C.offset, C.solid, C.rim
local SIDES = table.freeze({ -1, 1 })
local UP = CFrame.Angles(0, 0, -math.pi / 2) -- turn a native cylinder's X axis into a mounting normal
local FACE = CFrame.Angles(-math.pi / 2, 0, 0) -- face the viewer on local -Z
local KEY = table.freeze({
	sofa = "Sofa",
	arm = "Arm",
	chair = "Chair",
	wing = "Crescent",
	support = "Support",
	chairPost = "CounterChair",
	speaker = "Floorstander",
	sleeve = "Sleeve",
	hinge = "Hinge",
	recliner = "Recliner",
	mic = "Microphone",
	swivel = "Swivel",
	sideboard = "Sideboard",
	counter = "Counter",
	tea = "TeaTray",
	pastry = "Dish",
	queue = "SeatedQueue",
	leather = "SaddleLeather",
})

local function top(hosts: C.Hosts, part: BasePart): CFrame
	return shift(hosts.cf(part), 0, part.Size.Y * M / 2, 0)
end

local function disc(m: Instance, name: string, cf: CFrame, diameter: number, h: number, stock: N.Finish)
	solid(m, name, cf, diameter, diameter, h, diameter / 2, stock)
end

-- Straight sofa arms carry a walnut hand rest on a narrow leather saddle.
-- Stop the rear of the fitting short of the loose cushions.
local function sofa(m: Instance, hosts: C.Hosts, frame: Instance)
	for _, arm in frame:GetChildren() do
		if arm.Name == KEY.arm and arm:IsA("BasePart") then
			local length = arm.Size.Z * M * 0.56
			local width = arm.Size.X * M * 0.84
			local cf = shift(top(hosts, arm), 0, 0, -arm.Size.Z * M * 0.125)
			solid(m, KEY.leather, shift(cf, 0, 0.007, 0), width, length, 0.014, width / 2, P.CognacLeather)
			local inset = width * 0.16
			local w = width - inset
			solid(m, "HandRest", shift(cf, 0, 0.024, 0), w, length - inset, 0.02, w / 2, P.Walnut)
		end
	end
end

-- The curved wings are separate annular cuts. Recover each end plane
-- from the support bearings, independent of child order and CSG pivots.
local function crescent(m: Instance, hosts: C.Hosts, wing: Instance, rug: BasePart)
	local reference: BasePart? = nil
	local lo, hi, count = 0, 0, 0
	for _, part in wing:GetChildren() do
		if part.Name == KEY.support and part:IsA("BasePart") then
			local first = reference or part
			reference = first
			local axis = hosts.cf(first):VectorToObjectSpace(hosts.cf(part).LookVector)
			local yaw = math.atan2(-axis.X, -axis.Z)
			lo, hi, count = math.min(lo, yaw), math.max(hi, yaw), count + 1
		end
	end
	assert(reference ~= nil and count > 1, "South: missing crescent supports")
	local seat = hosts.cf(reference)
	local radius = -seat:PointToObjectSpace(hosts.cf(rug).Position).Z * M
	local centre = shift(seat, 0, 0, -radius)
	local half = (hi - lo) / (2 * (count - 1)) - D.SEAM_W * M / (2 * radius)
	local span = reference.Size.Z * M * 0.79
	for _, s in SIDES do
		local angle = if s < 0 then lo - half else hi + half
		local radial = centre * CFrame.Angles(0, angle, 0)
		local plate = shift(radial, 0, 0.09, radius) * CFrame.Angles(0, 0, -s * math.pi / 2)
		solid(m, "BoundEnd", shift(plate, 0, 0.006, 0), 0.136, span, 0.012, 0.068, P.CognacLeather)
		rim(m, "ReturnStitch", shift(plate, 0, 0.015, 0), 0.108, span - 0.028, 0.006, 0.054, 0.009, P.OatmealLinen)
	end
end

local function seatTrim(m: Instance, h: C.Hosts, room: Instance)
	for _, item in room:GetDescendants() do
		if item.Name == KEY.sofa then
			sofa(m, h, item)
		elseif item.Name == KEY.chair then
			local rail = C.part(item, "Crest")
			local span = rail.Size.X * M - 2 * D.BOARD_T * M
			solid(m, "CrestGrip", shift(top(h, rail), 0, 0.012, 0), span, 0.062, 0.024, 0.031, P.Walnut)
		elseif item.Name == KEY.wing then
			local carpet = if room.Name == Room.Records then "SagePile" else "DeepPile"
			crescent(m, h, item, C.part(room, carpet))
		end
	end
end

local function beverage(m: Instance, cf: CFrame)
	disc(m, "Coaster", shift(cf, 0, 0.005, 0), 0.171, 0.01, P.CognacLeather)
	disc(m, "CutFoot", shift(cf, 0, 0.019, 0), 0.119, 0.018, P.Crystal)
	rim(m, "CutGlass", shift(cf, 0, 0.084, 0), 0.119, 0.119, 0.112, 0.0595, 0.008, P.Crystal)
	disc(m, "StillWater", shift(cf, 0, 0.068, 0), 0.101, 0.08, P.Glass)
	rim(m, "GiltLip", shift(cf, 0, 0.143, 0), 0.119, 0.119, 0.006, 0.0595, 0.008, P.Brass)
end

-- The tray seats on the polished stone between the task stations, with
-- the dimmers to the rear. The inlay surrounds the finished work surface.
local function bar(m: Instance, h: C.Hosts, room: Instance)
	local edge = C.part(C.one(room, "StoneCounter"), "StoneInlay")
	local tray = shift(h.cf(edge), 0.814, -edge.Size.Y * M / 2, -0.138)
	solid(m, "ServiceTray", shift(tray, 0, 0.01, 0), 0.806, 0.324, 0.02, 0.107, P.Lacquer)
	rim(m, "TrayLip", shift(tray, 0, 0.032, 0), 0.806, 0.324, 0.024, 0.107, 0.012, P.Brass)
	for _, side in SIDES do
		beverage(m, shift(tray, side * 0.235, 0.02, -0.018))
	end
	local neck = shift(tray, 0, 0.02, -0.02)
	disc(m, "Carafe", shift(neck, 0, 0.093, 0), 0.176, 0.186, P.Celadon)
	local shoulder = solid(m, "Shoulder", shift(neck, 0, 0.186, 0), 0.176, 0.176, 0.176, 0, P.Celadon)
	assert(shoulder:IsA("Part"), "South: round flask shoulder")
	shoulder.Shape = Enum.PartType.Ball
	rim(m, "CollaredNeck", shift(neck, 0, 0.305, 0), 0.084, 0.084, 0.094, 0.042, 0.009, P.Celadon)
	rim(m, "Mouth", shift(neck, 0, 0.358, 0), 0.091, 0.091, 0.012, 0.0455, 0.0125, P.Brass)
	local spoon = shift(tray, 0, 0.024, 0.108)
	solid(m, "Stirrer", spoon, 0.376, 0.013, 0.008, 0.0065, P.Stainless)
	solid(m, "Spoon", shift(spoon, 0.215, 0.002, 0), 0.073, 0.039, 0.012, 0.0195, P.Stainless)

	for _, chair in room:GetChildren() do
		if chair.Name == KEY.chairPost then
			local pan = C.part(chair, "Pan")
			local hub = shift(h.cf(pan) * UP, 0, -pan.Size.X * M / 2, 0)
			disc(m, "SwivelRace", shift(hub, 0, -0.02, 0), 0.384, 0.04, P.Brass)
			disc(m, "ThrustBearing", shift(hub, 0, -0.072, 0), 0.212, 0.064, P.Fin)
		end
	end
	-- A cloth-covered listening folio beside the lamp in the vestibule.
	local cap = C.part(C.one(room, KEY.sideboard), KEY.counter)
	local cover = shift(top(h, cap), cap.Size.X * M / 4, 0, 0)
	solid(m, "LinenCover", shift(cover, 0, 0.021, 0), 0.368, 0.321, 0.042, 0.024, P.OatmealLinen)
	solid(m, "FolioSpine", shift(cover, -0.135, 0.024, 0), 0.045, 0.327, 0.048, 0.018, P.Walnut)
	disc(m, "Stamp", shift(cover, 0.042, 0.046, 0), 0.113, 0.008, P.Brass)
end

-- The exposed hinge line faces the piano arch. Register the straps
-- against the flat spine, independently of the carved lid's pivot.
local function piano(m: Instance, h: C.Hosts, room: Instance)
	local grand = C.one(room, "ConcertGrand")
	local spine = C.part(grand, "Spine")
	local outside = shift(h.cf(spine), -spine.Size.X * M / 2, 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
	solid(m, "SpineFillet", shift(outside, -0.082, 0.005, 0), 0.019, spine.Size.Z * M - 0.042, 0.01, 0.0095, P.Brass)
	for _, hinge in grand:GetChildren() do
		if hinge.Name == KEY.hinge and hinge:IsA("BasePart") then
			local z = outside:PointToObjectSpace(h.cf(hinge).Position).Z * M
			local mount = shift(outside, spine.Size.Y * M / 2 - 0.047, 0, z)
			solid(m, "HingeLeaf", shift(mount, 0, 0.006, 0), 0.094, hinge.Size.X * M, 0.012, 0.021, P.Brass)
			for _, s in SIDES do
				disc(m, "Rivet", shift(mount, -0.012, 0.015, s * 0.081), 0.022, 0.006, P.Fin)
			end
		end
	end
	local bench = C.part(C.one(room, "Bench"), "Cap")
	for _, side in SIDES do
		local endFace = shift(h.cf(bench), side * bench.Size.X * M / 2, 0, 0) * CFrame.Angles(0, 0, -side * math.pi / 2)
		disc(m, "Axle", shift(endFace, 0, 0.018, 0), 0.038, 0.036, P.Brass)
		disc(m, "Handwheel", shift(endFace, 0, 0.053, 0), 0.106, 0.034, P.Lacquer)
		disc(m, "CapNut", shift(endFace, 0, 0.075, 0), 0.043, 0.01, P.Brass)
	end
end

-- A half-sheathed record in a pale oak slipcase on the padded
-- return. Keep the outer edge inside the stitching, clear of the switches.
local function medallion(m: Instance, h: C.Hosts, room: Instance)
	local panel = C.part(C.one(room, "UpholsteredReturn"), "Panel")
	local field = shift(h.cf(panel), 0, 0, -panel.Size.Z * M / 2) * FACE
	local lp = shift(field, 0.279, 0, 0)
	disc(m, "Record", shift(lp, 0, 0.009, 0), 1.14, 0.018, P.Lacquer)
	for i, d in { 1.14, 0.916, 0.661 } do
		rim(m, "Groove", shift(lp, 0, 0.022, 0), d, d, 0.008, d / 2, if i == 1 then 0.034 else 0.011, P.Brass)
	end
	disc(m, "Pressing", shift(lp, 0, 0.029, 0), 0.363, 0.022, P.OatmealLinen)
	disc(m, "Spindle", shift(lp, 0, 0.046, 0), 0.072, 0.012, P.Lacquer)
	local corner = shift(field, -0.498, 0, 0)
	solid(m, "Slipcase", shift(corner, 0, 0.023, 0), 1.058, 1.202, 0.046, 0.062, P.Oak)
	rim(m, "Foil", shift(corner, 0, 0.051, 0), 0.981, 1.125, 0.01, 0.045, 0.019, P.Walnut)
	solid(m, "Obi", shift(corner, -0.307, 0.056, 0), 0.131, 1.214, 0.02, 0.017, P.TealVelvet)
	local moon = shift(corner, 0.088, 0.055, 0)
	disc(m, "Moon", moon, 0.498, 0.018, P.Brass)
	disc(m, "Shadow", shift(moon, 0.047, 0.013, -0.038), 0.391, 0.008, P.Walnut)
end

local function vinyl(m: Instance, h: C.Hosts, room: Instance)
	local tableTop = C.one(room, "ListeningDesk")
	local phono = C.one(tableTop, "Turntable")
	local base = top(h, C.part(phono, "SuspendedBase"))
	local start, pivot = C.part(phono, "Start"), C.part(phono, "Pivot")
	local outer = start.Size.Y * M + 0.022
	local bezel = shift(h.cf(start) * UP, 0, 0.005 - start.Size.X * M / 2, 0)
	rim(m, "StartBezel", bezel, outer, outer, 0.01, outer / 2, 0.009, P.Brass)
	local pin = base:PointToObjectSpace(h.cf(pivot).Position) * M
	local post = shift(base, pin.X + 0.057, 0, pin.Z + 0.123)
	disc(m, "CuePost", shift(post, 0, 0.031, 0), 0.043, 0.062, P.Stainless)
	solid(m, "CueLift", shift(post, 0, 0.068, 0.047), 0.021, 0.127, 0.012, 0.0105, P.Fin)
	disc(m, "ThumbPad", shift(post, 0, 0.08, 0.098), 0.038, 0.012, P.Walnut)
	-- Finish the leading vertical faces without covering the transports.
	for _, key in { "DeckA", "Mixer", "DeckB" } do
		local chassis = C.part(C.one(tableTop, key), "Faceplate")
		local front = shift(h.cf(chassis), 0, -0.042, chassis.Size.Z * M / 2 + 0.006)
		solid(m, "CableSlot", shift(front, 0, 0, 0.003) * FACE, 0.334, 0.027, 0.006, 0.0135, P.Black)
		rim(m, "SlotEdge", shift(front, 0, 0, 0.005) * FACE, 0.345, 0.038, 0.01, 0.019, 0.006, P.Fin)
	end
end

local function listening(m: Instance, h: C.Hosts, room: Instance)
	medallion(m, h, room)
	vinyl(m, h, room)
	for _, unit in room:GetChildren() do
		if unit.Name == KEY.speaker then
			local drum = C.part(unit, "UpperCabinet")
			local cap = shift(h.cf(drum) * UP, 0, drum.Size.X * M / 2, 0)
			local d = drum.Size.Y * M
			disc(m, "HornCap", shift(cap, 0, 0.014, 0), d, 0.028, P.Fin)
			rim(m, "HornBand", shift(cap, 0, 0.033, 0), d, d, 0.01, d / 2, 0.022, P.Brass)
		end
	end
	-- The stationary hidden support describes the inside of the saddle.
	-- Register the side patches on the exposed leather, below either seat.
	local wave = C.one(room, "WaveChaise")
	local block = C.part(wave, "Core")
	local width = C.part(wave, "Upholstery").Size.X * M
	for _, s in SIDES do
		local side = shift(h.cf(block), width * s / 2, 0, 0) * CFrame.Angles(0, 0, -s * math.pi / 2)
		solid(m, "ChaiseInsert", shift(side, 0, 0.007, 0), 0.122, 1.451, 0.014, 0.061, P.CognacLeather)
		rim(m, "SaddleSeam", shift(side, 0, 0.017, 0), 0.093, 1.422, 0.006, 0.0465, 0.007, P.OatmealLinen)
	end
end

local function sleeves(m: Instance, h: C.Hosts, room: Instance)
	for _, cover in room:GetDescendants() do
		if cover.Name == KEY.sleeve and cover:IsA("BasePart") then
			local face = shift(h.cf(cover), 0, 0, -cover.Size.Z * M / 2)
			local x = cover.Size.X * M / 2 - 0.022
			local ribbon = shift(face, -x, 0.014, -0.004) * FACE
			solid(m, "JacketBand", ribbon, 0.025, cover.Size.Y * M - 0.036, 0.008, 0.006, P.OatmealLinen)
			solid(m, "CatalogueSeal", shift(ribbon, 0, 0.007, -0.103), 0.026, 0.049, 0.006, 0.006, P.Brass)
			-- The room's loose jackets stand in cradles. The ones in
			-- bins already have backing and their own brass keeper.
			if cover.Parent == room then
				local heel = shift(h.cf(cover), 0, -cover.Size.Y * M / 2, cover.Size.Z * M / 2)
				solid(m, "AlbumStand", shift(heel, 0, 0.013, 0.074), 0.324, 0.148, 0.026, 0.041, P.Walnut)
				solid(m, "AlbumBack", shift(heel, 0.0, 0.122, 0.016) * FACE, 0.212, 0.192, 0.032, 0.028, P.Brass)
			end
		end
	end
end

-- Put the pivot caps on the arm shells. Each stays on its own side of
-- the narrow joint shared by the paired recliners.
local function recliner(m: Instance, cf: (BasePart) -> CFrame, chair: Instance)
	local shell = C.part(chair, "Shell")
	local back = shift(cf(shell), 0, shell.Size.Y * M / 2, 0.132)
	solid(m, "FeltPocket", shift(back, 0, 0.012, 0), 0.668, 0.316, 0.024, 0.078, P.CharcoalWool)
	solid(m, "PocketFold", shift(back, 0, 0.032, -0.126), 0.628, 0.033, 0.016, 0.0165, P.CognacLeather)
	local welt = C.part(chair, "Cushion")
	for _, arm in chair:GetChildren() do
		if arm.Name == KEY.arm and arm:IsA("BasePart") then
			local side = math.sign(cf(welt):PointToObjectSpace(cf(arm).Position).X)
			local boss = shift(cf(arm), side * arm.Size.X * M / 2, 0, arm.Size.Z * M / 4)
				* CFrame.Angles(0, 0, -side * math.pi / 2)
			disc(m, "HingeCap", shift(boss, 0, 0.0025, 0), 0.176, 0.005, P.Brass)
			disc(m, "Boss", shift(boss, 0, 0.007, 0), 0.129, 0.004, P.Fin)
		end
	end
end

local function cinema(m: Instance, h: C.Hosts, room: Instance)
	for _, chair in room:GetChildren() do
		if chair.Name == KEY.recliner then
			recliner(m, h.cf, chair)
		end
	end
	local cap = C.part(C.one(room, Glass), KEY.counter)
	local tray = shift(top(h, cap), cap.Size.X * M / 4, 0, 0)
	solid(m, "SnackBoard", shift(tray, 0, 0.017, 0), 0.653, 0.421, 0.034, 0.094, P.Walnut)
	local endFace = shift(tray, -0.164, 0.048, 0)
	rim(m, "TongSpring", endFace, 0.089, 0.089, 0.028, 0.0445, 0.01, P.Stainless)
	for _, s in SIDES do
		local blade = shift(endFace, 0, 0, 0.039 * s) * CFrame.Angles(0, -s * 0.083, 0)
		solid(m, "Tong", shift(blade, 0.151, 0, 0), 0.302, 0.011, 0.022, 0.0055, P.Stainless)
		solid(m, "Paddle", shift(blade, 0.327, 0, 0), 0.08, 0.033, 0.028, 0.0165, P.Walnut)
	end
end

local function karaoke(m: Instance, h: C.Hosts, room: Instance)
	local tableTop = C.one(room, "LacquerTable")
	for _, body in tableTop:GetChildren() do
		if body.Name == KEY.mic and body:IsA("BasePart") then
			local axis = h.cf(body) * UP
			for _, s in SIDES do
				local station = shift(axis, 0, s * body.Size.X * M * 0.39, 0)
				disc(m, "GripFerrule", station, body.Size.Y * M + 0.009, 0.014, P.Stainless)
			end
		elseif body.Name == KEY.queue and body:IsA("BasePart") then
			local ring = shift(h.cf(body), 0, -body.Size.Y * M / 2 + 0.003, 0)
			local w, d = body.Size.X * M + 0.022, body.Size.Z * M + 0.022
			rim(m, "ButtonSurround", ring, w, d, 0.006, d / 2, 0.009, P.OatmealLinen)
		end
	end
	local grille = C.part(C.one(room, "KaraokeDisplay"), "Grille")
	local centre = shift(h.cf(grille), 0, -grille.Size.Y * M / 2 - 0.005, 0)
	rim(m, "CentreDriver", centre, grille.Size.X * M * 0.34, 0.074, 0.01, 0.037, 0.009, P.Fin)
end

-- Only the five dishes on the tasting table. Everything in the chilled
-- trays stays with its drawer. Fit the sweet knives between the plates.
local function sweets(m: Instance, h: C.Hosts, room: Instance)
	local salon = C.one(room, Room.Wagashi)
	for _, piece in salon:GetChildren() do
		if piece.Name == KEY.pastry and piece:IsA("BasePart") then
			local place = h.cf(piece) * UP
			-- The dish and its two half-thickness lips share one centre.
			local board = shift(place, piece.Size.Y * M * 0.75, 0.0045 - piece.Size.X * M, 0)
			solid(m, "BlackwoodKnife", board, 0.024, 0.173, 0.009, 0.012, P.Walnut)
			solid(m, "KnifeBinding", shift(board, 0, 0.006, 0.054), 0.029, 0.025, 0.009, 0.008, P.Brass)
		elseif piece.Name == KEY.swivel then
			local pan = C.part(piece, "Bearing")
			local ring = shift(h.cf(pan) * UP, 0, pan.Size.X * M / 2 - 0.018, 0)
			disc(m, "Turntable", ring, 0.516, 0.036, P.Walnut)
		end
	end
end

local function tea(m: Instance, h: C.Hosts, room: Instance)
	for _, tray in room:GetDescendants() do
		if tray.Name == KEY.tea and tray:IsA("BasePart") then
			local cf = shift(h.cf(tray) * UP, 0, -tray.Size.X * M / 2, 0)
			rim(m, "TeaMat", shift(cf, 0, 0.004, 0), 0.819, 0.819, 0.008, 0.4095, 0.08, P.OatmealLinen)
			rim(m, "TeaBorder", shift(cf, 0, 0.011, 0), 0.798, 0.798, 0.006, 0.399, 0.012, P.Walnut)
		end
	end
end

local function alcove(m: Instance, h: C.Hosts, room: Instance)
	tea(m, h, room)
	local cap = C.part(C.one(room, KEY.sideboard), KEY.counter)
	local board = shift(top(h, cap), cap.Size.X * M / 6, 0, 0)
	solid(m, "TeaBoard", shift(board, 0, 0.015, 0), 0.558, 0.317, 0.03, 0.081, P.Walnut)
	for _, s in SIDES do
		local foot = shift(board, s * 0.113, 0.03, 0)
		disc(m, "Canister", shift(foot, 0, 0.098, 0), 0.164, 0.196, if s < 0 then P.Celadon else P.Ceramic)
		disc(m, "CanisterLid", shift(foot, 0, 0.215, 0), 0.176, 0.038, P.Walnut)
		disc(m, "Knop", shift(foot, 0, 0.247, 0), 0.051, 0.026, P.Brass)
	end
end

local function build(parent: Instance, hosts: C.Hosts)
	local south = C.one(hosts.fitout, "South")
	local function detail(key: string, furnish: (Instance, C.Hosts, Instance) -> ()): (Model, Instance)
		local room = C.one(south, key)
		local m = N.model(parent, key)
		seatTrim(m, hosts, room)
		furnish(m, hosts, room)
		return m, room
	end
	detail(Room.Bar, bar)
	detail(Room.Cinema, cinema)
	detail(Room.Piano, piano)
	detail(Room.Karaoke, karaoke)
	detail(Room.Wagashi, sweets)
	detail(Room.Alcove, alcove)
	local audio, listeningRoom = detail(Room.Listening, listening)
	local archive, bins = detail(Room.Records, tea)
	sleeves(audio, hosts, listeningRoom)
	sleeves(archive, hosts, bins)
end

return table.freeze({ build = build, recliner = recliner })
