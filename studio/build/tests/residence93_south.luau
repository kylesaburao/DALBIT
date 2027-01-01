--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_south.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau studio/build/Build/Residence93Relief.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93Bath.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/Residence93SouthFit.luau studio/build/Build/Residence93SouthDeck.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93SouthListening.luau studio/build/Build/Residence93SouthWest.luau studio/build/Build/Residence93SouthBar.luau studio/build/Build/Residence93SouthSalon.luau studio/build/Build/Residence93South.luau studio/build/BuildingFrame.luau studio/build/Build/OnFrame.luau studio/build/Build/Residence93FitoutSurvey.luau studio/build/Build/Residence93CraftKit.luau studio/build/Build/Residence93FitoutSwap.luau studio/build/Build/Residence93DetailSwap.luau studio/build/Build/Residence93ListeningSwap.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc, reliefSrc, furnitureSrc, plumbingSrc, bindingSrc, fitSrc, bathSrc, decorSrc, southFitSrc, deckSrc, eastSrc, cabinetSrc, listeningSrc, westSrc, barSrc, salonSrc, southSrc, frameSrc, placeSrc, surveySrc, craftSrc, journalSrc, detailSrc, swapSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Form, operations = require("./residence_form_fixture").load(formSrc, N)
local Names = require("../Build/Residence93Names")
local deps = {
	ResidenceNative = N,
	Residence93Form = Form,
	Residence93FinishesCut = require("../Build/Residence93FinishesCut"),
	Residence93Names = Names,
	ResidenceRooms = require("../Build/ResidenceRooms"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidenceDoorsPlan = require("../Build/ResidenceDoorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
}
deps.Residence93Relief = Mock.load(reliefSrc, "Residence93Relief", deps)
deps.ResidenceFurniture = Mock.load(furnitureSrc, "ResidenceFurniture", deps)
deps.ResidencePlumbing = Mock.load(plumbingSrc, "ResidencePlumbing", deps)
deps.Residence93 = Mock.load(bindingSrc, "Residence93", deps)
deps.Residence93SuitesFit = Mock.load(fitSrc, "Residence93SuitesFit", deps)
deps.Residence93Bath = Mock.load(bathSrc, "Residence93Bath", deps)
deps.ResidenceSocialDecor = Mock.load(decorSrc, "ResidenceSocialDecor", deps)
deps.Residence93EastDetails = Mock.load(eastSrc, "Residence93EastDetails", deps)
deps.Residence93EastCabinets = Mock.load(cabinetSrc, "Residence93EastCabinets", deps)
deps.ResidenceSocialPlan = require("../Build/ResidenceSocialPlan")
deps.Residence93Plan = require("../Build/Residence93Plan")
deps.Residence93SouthFit = Mock.load(southFitSrc, "Residence93SouthFit", deps)
deps.Residence93SouthDeck = Mock.load(deckSrc, "Residence93SouthDeck", deps)
deps.Residence93SouthListening = Mock.load(listeningSrc, "Residence93SouthListening", deps)

deps.Residence93SouthWest = Mock.load(westSrc, "Residence93SouthWest", deps)
deps.Residence93SouthBar = Mock.load(barSrc, "Residence93SouthBar", deps)
deps.Residence93SouthSalon = Mock.load(salonSrc, "Residence93SouthSalon", deps)
deps.Residence93South = Mock.load(southSrc, "Residence93South", deps)
local root: Model = Mock.new("Model")
deps.Residence93South.build(root)
-- Count actual instances after constructing every owner from scratch.
for _, room in root:GetChildren() do
	local groups: { [string]: number } = {}
	local parts, lights, seats, actions, solids = 0, 0, 0, 0, 0
	for _, item in room:GetDescendants() do
		if item:IsA("Model") then
			groups[item.Name] = (groups[item.Name] or 0) + 1
		elseif item:IsA("BasePart") then
			parts += 1
			if item:IsA("UnionOperation") then
				solids += 1
			end
			if item:IsA("Seat") then
				seats += 1
			end
			if item:HasTag(Names.Tag.Button) then
				actions += 1
			end
		elseif item:IsA("Light") then
			lights += 1
		end
	end
	local list = {}
	for family, n in groups do
		table.insert(list, family .. "=" .. n)
	end
	table.sort(list)
	print(room.Name, parts, lights, seats, actions, solids, "CSG", table.concat(list, " "))
end
local T, A = Names.Tag, Names.Attr
local function count(model: Instance, name: string): number
	local n = 0
	for _, p in model:GetDescendants() do
		if p.Name == name then
			n += 1
		end
	end
	return n
end
local function tagged(m: Instance, tag: string, kind: string?): { Instance }
	local list = {}
	for _, p in m:GetDescendants() do
		if p:HasTag(tag) and (kind == nil or p:GetAttribute(A.Kind) == kind) then
			table.insert(list, p)
		end
	end
	return list
end
local function find(m: Instance, name: string): Instance
	return assert(m:FindFirstChild(name), name)
end
local function target(p: Instance): Instance
	local link = find(p, Names.Ref.Target)
	assert(link:IsA("ObjectValue") and link.Value ~= nil and link.Value:IsDescendantOf(root), p:GetFullName())
	return link.Value
end
local desk = find(find(root, Names.Room.Listening), "ListeningDesk")
local mixer = find(desk, "Mixer")
for i, key in { "DeckA", "DeckB" } do
	local deck = find(desk, key)
	for _, name in
		{ "DisplayHood", "Browse", "JogWheel", "PositionDisplay", "Cue", "Play", "Track", "Slider", "Loop", "Sync" }
	do
		assert(count(deck, name) == 1, key .. " " .. name)
	end
	assert(count(deck, "HotCue") == 8 and count(deck, "Rib") > 0 and count(deck, "Pulse") > 0, key .. " hardware")
	local players = tagged(deck, T.Device, Names.Device.Deck)
	assert(players[1]:GetAttribute(A.Track) == i, key .. " independent track")
	assert(#players == 1 and #tagged(deck, T.Button, Names.Device.Deck) == 1, key .. " play")
	for _, button in tagged(deck, T.Button, nil) do
		assert(target(button) == players[1], key .. " transport")
	end
end
for _, key in { "LineA", "LineB", "Phono", "MainBus" } do
	local strip = find(mixer, key)
	for _, name in { "Trim", "High", "Mid", "Low", "Filter", "ChannelCue", "Slider" } do
		assert(count(strip, name) == 1, key .. " " .. name)
	end
	assert(count(strip, "Level") > 0, key .. " meter")
end
assert(count(desk, "Meter") == 4 and count(desk, "Amplifier") == 2, "dual amps")
assert(
	#tagged(desk, T.Device, Names.Device.Vinyl) == 1 and #tagged(mixer, T.Button, Names.Deck.Fader) == 3,
	"three sources"
)
assert(count(mixer, "Phones") > 0 and count(mixer, "Effects") > 0 and count(mixer, "Crossfader") == 1, "mixer buses")
local M, tol = N.MetresPerStud, Kit.Detail.JOINT_TOL * N.MetresPerStud
local frame = N.cf(0, 0, 0)
local plan = deps.Residence93Plan
local rooms = Names.Room
local function same(a: number, b: number, what: string)
	assert(math.abs(a - b) <= tol, what .. " measured " .. a)
end
local function part(p: Instance): BasePart
	assert(p:IsA("BasePart"), p:GetFullName())
	return p
end
local function coords(p: BasePart): (number, number, number)
	local pos = frame:PointToObjectSpace(p.Position) * M
	return pos.X, -pos.Z, pos.Y
end
local function span(p: BasePart): (number, number)
	local pose = frame:ToObjectSpace(p.CFrame)
	local size = p.Size * M / 2
	local r, a, b = pose.RightVector, pose.UpVector, pose.LookVector
	return math.abs(r.X) * size.X + math.abs(a.X) * size.Y + math.abs(b.X) * size.Z,
		math.abs(r.Z) * size.X + math.abs(a.Z) * size.Y + math.abs(b.Z) * size.Z
end
local function named(m: Instance, name: string): BasePart
	return part(find(m, name))
end
local function seating(key: string, n: number)
	local room = find(root, key)
	assert(#tagged(room, T.Seat, nil) == n, key .. " seated capacity")
	return room
end

for _, p in tagged(desk, T.Device, nil) do
	same(part(p).CFrame.RightVector.Y, 1, "platter axis")
end
for _, key in { "DeckA", "DeckB" } do
	same(named(find(desk, key), "Lens").CFrame.UpVector.Y, 1, "scope orientation")
end

local bar = seating(rooms.Bar, 10)
local cinema = seating(rooms.Cinema, 8)
local booth = seating(rooms.Karaoke, 10)
local music = seating(rooms.Listening, 7)
local records = seating(rooms.Records, 6)
local piano = seating(rooms.Piano, 5)
local tasting = seating(rooms.Wagashi, 6)
local quiet = seating(rooms.Alcove, 12)
local powder = seating(rooms.WC3, 1)
local CRESCENT_LAYERS = table.freeze({ "RecessedToe", "Spine", "Inlay", "Crown", "SeatWelt", "Pad", "Lumbar" })
-- The rug supplies the centre and the supports supply each bearing.
-- A cut retains the tangent blank's local offset in the CSG fixture.
local function crescent(wing: Instance)
	local room = assert(wing.Parent, "crescent room")
	local centre = named(room, if room == booth then "DeepPile" else "SagePile").Position
	local supports: { BasePart } = {}
	local children = wing:GetChildren()
	for _, child in children do
		if child.Name == "Support" then
			table.insert(supports, part(child))
		end
	end
	local seats = tagged(wing, T.Seat, Names.Pose.Sit)
	assert(#supports == #seats, "crescent seat supports")
	for i, seat in seats do
		local link = seat:FindFirstChild(Names.Ref.Partner)
		local partner = if i % 2 == 1 then i + 1 else i - 1
		if partner > #seats then
			assert(link == nil, "single crescent seat")
		else
			assert(link ~= nil and link:IsA("ObjectValue") and link.Value == seats[partner], "crescent pair order")
		end
	end
	local blanks: { [string]: BasePart? } = {}
	for i, op in operations do
		local name = op.output.Name
		if op.output.Parent == wing and table.find(CRESCENT_LAYERS, name) ~= nil then
			local outside = operations[i - 1]
			assert(op.subtract and outside.subtract and op.others[2] == outside.output, name .. " radial cuts")
			assert(blanks[name] == nil, name .. " recut within one crescent")
			blanks[name] = op.stock
		end
	end
	for _, name in CRESCENT_LAYERS do
		local blank = assert(blanks[name], name .. " missing local stock")
		local first = named(wing, name)
		local i = 0
		for _, p in children do
			if p.Name ~= name then
				continue
			end
			i += 1
			assert(p:IsA("UnionOperation") and p.UsePartColor and p.CanQuery == false, name .. " decorative union")
			assert(not p.CanCollide and not p.CanTouch and p.Size == blank.Size, name .. " stock")
			assert(p.Color == blank.Color and p.Material == blank.Material, name .. " finish")
			assert(p.CFrame.LookVector == supports[i].CFrame.LookVector, name .. " bearing")
			local pivot = p.CFrame:PointToObjectSpace(centre)
			same(pivot.X * M, 0, name .. " centreline")
			same(-pivot.Z * M, blank.Position.Z * M, name .. " tangent offset")
			same(p.Position.Y * M, first.Position.Y * M, name .. " level")
		end
		assert(i == #supports, name .. " sections")
	end
end
-- Cover the actual fitted pieces, not a sample built in isolation.
-- The operation log checks the custom cuts that ordinary OBB tests
-- cannot distinguish from the original stock.
local function profiles()
	local grand = find(piano, "ConcertGrand")
	local board = named(grand, "Soundboard")
	assert(board.CanCollide and board.CanTouch and board.CanQuery ~= false, board:GetFullName())
	for _, name in { "BentRim", "Lid", "Underside" } do
		local trim = named(grand, name)
		assert(not trim.CanCollide and not trim.CanTouch and trim.CanQuery ~= false, trim:GetFullName())
	end
	local deck = { "JogWheel", "ScopeBezel", "Faceplate", "Slider", "TrackGuide" }
	local required: { [string]: { string } } = {
		ConcertGrand = { "BentRim", "Lid", "Soundboard", "Underside" },
		Canopy = { "Coffer", "CurvedLining", "BowedEdge", "Silk" },
		CounterChair = { "Back", "Piped", "SeatWelt" },
		StoneCounter = { "Centre", "StoneInlay", "Return", "Bucket" },
		Spirits = { "Decanter", "BronzeBack", "SmokedPanel" },
		WashBasin = { "Porcelain", "RolledRim" },
		Sofa = { "SilkCushion", "Crown", "Bolster" },
		Chair = { "Cushion", "Crown" },
		Bench = { "Crown" },
		Planter = { "Glaze" },
		Lantern = { "Shade", "BrassBezel" },
		Drum = { "Ring" },
		LacquerTable = { "Centre", "Foot" },
		Sideboard = { "Counter", "BackBead" },
		Pullout = { "Face", "Grip", "RaisedBead" },
		SlidingFront = { "RecessedPull", "Panel" },
		Recliner = { "DrinksWell", "ArmPad", "Shell", "Leather", "Footrest", "HeadRoll" },
		Projection = { "Pelmet", "SwitchBead", "Speaker" },
		KaraokeDisplay = { "Bezel", "Soundbar", "Edge" },
		AcousticLining = { "Baffle", "AcousticTextile" },
		Crescent = CRESCENT_LAYERS,
		RecordIsland = { "Carcass", "BackInlay" },
		Swivel = { "Channel", "Welt", "Lumbar" },
		WaveChaise = { "Upholstery", "FloatingFoot" },
		Floorstander = { "CurvedFlank", "Rim", "Band", "Enclosure" },
		TimberDiffusers = { "SpeakerTrim", "Suspension" },
		OffsetReturn = { "Duct", "Rebate" },
		DeckA = deck,
		DeckB = deck,
		Mixer = { "Faceplate", "ProtectiveEdge" },
		Amplifier = { "VentBay", "PerforatedGrille", "GaugeBead" },
		Turntable = { "Groove", "ToneBearing", "SuspendedBase" },
		Headphones = { "Band", "Yoke", "HeadPad" },
		ListeningDesk = { "Walnut", "ServiceDoor" },
	}
	local seen: { [string]: number } = {}
	for _, item in root:GetDescendants() do
		if item:IsA("Model") and required[item.Name] then
			seen[item.Name] = (seen[item.Name] or 0) + 1
			if item.Name == "Crescent" then
				crescent(item)
			end
			for _, label in required[item.Name] do
				local shape = named(item, label)
				assert(shape:IsA("UnionOperation"), shape:GetFullName())
			end
		end
	end
	for family in required do
		assert(seen[family], family)
	end
	assert(
		seen.Recliner == 8
			and seen.Pullout == 47
			and seen.Sideboard == 7
			and seen.Crescent == 3
			and seen.CounterChair == 4,
		"installed groups"
	)
	local slots, lines = 0, 0
	for _, op in operations do
		local solid = op.output
		if not solid:IsDescendantOf(root) then
			continue
		end
		if solid.Name == "PerforatedGrille" then
			assert(op.subtract and #op.others == 13, "amplifier slots")
			slots += 1
		elseif solid.Name == "Lid" or solid.Name == "Upholstery" and solid.Parent == find(music, "WaveChaise") then
			local wedges = 0
			for _, shape in op.others do
				if shape:IsA("WedgePart") then
					wedges += 1
				end
			end
			assert(wedges == (if solid.Name == "Lid" then 26 else 41), solid:GetFullName())
			lines += 1
		end
	end
	assert(lines == 2 and slots == 2, "profile and vent operations")
	assert(
		count(cinema, "SnackBowl") == 3
			and count(tasting, "Dish") >= 23
			and count(tasting, "PlateFoot") == count(tasting, "Dish"),
		"recessed dishes"
	)
end
profiles()
local function devices(m: Instance, key: string, n: number, inputsPerOutput: number?)
	local out = tagged(m, T.Device, key)
	assert(#out == n, m.Name .. " device " .. key)
	local inputs = tagged(m, T.Button, key)
	assert(#inputs == #out * (inputsPerOutput or 1), key .. " button coverage")
	for _, button in inputs do
		local obj = target(button)
		assert(table.find(out, obj) and button:GetAttribute(A.Room) == obj:GetAttribute(A.Room), key .. " target")
	end
	return out
end
-- Check the same wine bay as East in addition to every stored vessel
-- in the three south cabinet groups. Opaque champagne glass must be
-- distinguishable from served, clear tableware.
local function glassCases()
	local c = deps.Residence93EastCabinets
	local shelf = c.case(Mock.new("Folder"), 24.49, -7.02, -90, 5.65, 0.86, 2.47, c.Stock.Wine)
	local n = count(shelf, "Bottle")
	assert(
		n > 0
			and n == count(shelf, "Shoulder")
			and n == count(shelf, "Neck")
			and n == count(shelf, "Cork")
			and n == count(shelf, "Label"),
		"complete bottle shells"
	)
	local function opaque(model: Instance)
		for _, p in model:GetDescendants() do
			if
				p:IsA("BasePart")
				and (
					p.Name == "Bottle"
					or p.Name == "Shoulder"
					or p.Name == "Neck"
					or p.Name == "Goblet"
					or p.Name == "Stem"
					or p.Name == "Lip"
					or p.Name == "Jar"
				)
			then
				assert(p.Transparency == 0, p:GetFullName() .. " hidden by glazing")
			end
		end
	end
	opaque(shelf)
	local spirits = find(bar, "Spirits")
	for _, room in { spirits, cinema, booth } do
		local glasses = find(room, c.Stock.Glass)
		assert(count(glasses, "Goblet") > 0, "stocked case")
		opaque(glasses)
	end
	opaque(find(spirits, c.Stock.Chilled))
	assert(named(spirits, "Goblet").Transparency > 0, "clear served goblet")
	print("Wine case", n, "opaque bottles")
end
glassCases()
assert(count(bar, "Shaker") == 1 and count(bar, "IceBoard") == 1, "mixing set")
devices(piano, Names.Device.Piano, 1)
assert(#tagged(powder, T.Seat, Names.Pose.WC) == 1 and #tagged(powder, T.Device, nil) == 0, "WC3 seat")
-- Without links each detail must still sit with its own body. Use the
-- nearest sibling of the requested name, including on a shared tabletop.
local function nearestTrim(body: BasePart, name: string): BasePart
	local best, distance = nil :: BasePart?, math.huge
	for _, item in assert(body.Parent, "missing body"):GetChildren() do
		if item:IsA("BasePart") and item.Name == name then
			local d = (item.Position - body.Position).Magnitude
			if d < distance then
				best, distance = item, d
			end
		end
	end
	return assert(best, body:GetFullName() .. " missing " .. name)
end

local function decorative(room: Instance, name: string, n: number, details: { string })
	assert(count(room, name) == n, name .. " total")
	local seen: { [BasePart]: boolean } = {}
	for _, body in room:GetDescendants() do
		if body.Name ~= name or not body:IsA("BasePart") then
			continue
		end
		local parts: { [string]: BasePart } = {}
		for _, key in details do
			local detail = nearestTrim(body, key)
			assert(not seen[detail], "shared trim " .. key)
			seen[detail] = true
			parts[key] = detail
		end
		parts[name] = body
		for _, item in parts do
			assert(not item.CanCollide and not item:HasTag(T.Button) and not item:HasTag(T.Device), item:GetFullName())
		end
		if name == "Sleeve" then
			local centre = body.CFrame:PointToObjectSpace(parts.Label.Position)
			same(centre.X * M, 0, "centred print")
			assert(-centre.Z > body.Size.Z / 2, "jacket label faces out")
		else
			local collar, head = parts.Collar, parts.Mesh
			same((body.Position - collar.Position).Magnitude * M, (body.Size.X + collar.Size.X) * M / 2, "mic collar")
			same(
				(head.Position - body.Position).Magnitude * M,
				((body.Size.X + head.Size.X) / 2 + collar.Size.X) * M,
				"mic head"
			)
		end
	end
end
decorative(booth, "Microphone", 2, { "Collar", "Mesh", "Cap", "Ferrule", "Cell" })
local artwork = { "DiscPrint", "Label" }
decorative(records, "Sleeve", 12, artwork)
decorative(music, "Sleeve", 4, artwork)
for _, room in { records, music } do
	local island = find(room, "RecordIsland")
	for _, bin in island:GetChildren() do
		if bin.Name == "RecordBin" then
			local face = named(bin, "Sleeve")
			local aim = frame:VectorToObjectSpace(face.CFrame.LookVector)
			same(aim.Z, if room == records then -1 else 1, "front sleeve toward browsing aisle")
		end
	end
end
local function circuit(key: string, n: number)
	local switches, lights = 0, 0
	for _, p in tagged(bar, T.Button, Names.Control.Brightness) do
		if p:GetAttribute(A.Room) == key then
			assert(p:IsDescendantOf(find(bar, "StoneCounter")), "work edge switch")
			switches += 1
		end
	end
	for _, lens in tagged(bar, T.Glow, nil) do
		if lens.Name == key then
			assert(lens:GetAttribute(A.Room) == key, "separate glow")
			local bulbs = tagged(lens, T.Light, nil)
			assert(#bulbs == 1 and bulbs[1]:GetAttribute(A.Room) == key, "separate lamp")
			lights += 1
		end
	end
	assert(switches == 1 and lights == n, key .. " independent dimmer")
end
circuit(rooms.BottleWash, 3)
circuit(rooms.ApronLight, 1)
assert(#tagged(powder, T.Mirror, nil) == 1 and #tagged(powder, T.Light, nil) > 0, "lit vanity")
assert(count(piano, "Ivory") == 52 and count(piano, "Ebony") == 36 and count(piano, "Pedal") == 3, "grand piano")
assert(count(tasting, "Swivel") == 2, "tasting pair")
assert(count(tasting, "ChillTray") == 6 and count(tasting, "Nerikiri") == 23, "stocked sweets")
assert(#tagged(tasting, T.Button, Names.Slide.Drawer) == count(tasting, "ChillTray"), "operable sweet drawers")
assert(count(quiet, "BotanicalField") > 1 and count(quiet, "Coffer") == 1, "botanical canopy and inset")
assert(count(records, "RecordBin") == 5, "five bins")
assert(count(booth, "Place") == 10, "karaoke crescent")
local wave = find(music, "WaveChaise")
for _, p in tagged(wave, T.Seat, Names.Pose.Recline) do
	local seat = part(p)
	local _, _, z = coords(seat)
	same(z + seat.Size.Y * M / 2, 0.429, "wave saddle contact")
	same(frame:VectorToObjectSpace(seat.CFrame.LookVector).Z, -1, "feet toward north")
end
assert(#tagged(wave, T.Seat, Names.Pose.Recline) == 2 and count(wave, "Piping") > 0, "paired wave")
assert(
	count(music, "Floorstander") == 2 and count(music, "WallSpeaker") > 0 and count(music, "Coaxial") > 0,
	"stereo and recessed"
)
local speakers = tagged(music, T.Speaker, nil)
local towers, walls, ceiling, rear = 0, 0, 0, 0
for _, speaker in speakers do
	assert(speaker:GetAttribute(A.Room) == rooms.Listening, "shared audio zone")
	assert(speaker:GetAttribute(A.MainSpeaker) == (speaker.Name == "Dome"), "main pair identified explicitly")
	local _, at = coords(part(speaker))
	if speaker.Name == "Dome" then
		towers += 1
	elseif speaker.Name == "WallSpeaker" then
		walls += 1
	elseif speaker.Name == "Coaxial" then
		ceiling += 1
		if at < -45 then
			rear += 1
		end
	else
		error(speaker:GetFullName())
	end
end
assert(towers == 2 and walls == 4 and ceiling == 8 and rear == 3, "stereo pair, integrated and rear pocket coverage")
assert(count(music, "Subwoofer") == 2, "concealed subs")
local u, v = coords(named(desk, "Walnut"))
same(u, 1, "desk axis")
same(v, -41.8, "desk station")
local du, dv = span(named(desk, "Walnut"))
same(du * 2, 3.6, "desk width")
same(dv * 2, 1.15, "desk depth")
local backing = named(find(music, "BassGallery"), "Textile")
local _, back = coords(backing)
local _, thickness = span(backing)
same(v - dv - back - thickness, 1.875, "performer clearance")
local art = named(find(bar, "EveningOverHan"), "Ground")
same(coords(art), 0, "south artwork")
local function axis(p: BasePart): Vector3
	return frame:VectorToObjectSpace(p.CFrame.LookVector)
end
local screen = part(devices(cinema, Names.Device.Cinema, 1)[1])
same(axis(screen).Z, -1, "cinema faces north")
local rollers: { string } = { Names.Slide.Screen, Names.Slide.Blackout }
for _, kind in rollers do
	local controls = tagged(cinema, T.Button, kind)
	assert(#controls == 1, "single roller")
	local button = part(controls[1])
	local shade = part(target(button))
	local travel = button.CFrame:VectorToWorldSpace(button:GetAttribute(A.Travel) :: Vector3)
	same(travel.Y * M, shade.Size.Y * M, "roller stroke")
	if kind == Names.Slide.Blackout then
		local x = coords(shade)
		assert(math.abs(x + 23) + 5.6 / 2 <= shade.Size.X * M / 2, "cinema window cover")
	else
		assert(shade == screen, "independent projection roller")
	end
end
local tv = part(devices(booth, Names.Device.Karaoke, 1, 5)[1])
local tvU, tvV = coords(tv)
same(axis(tv).X, 1, "west-wall TV faces east")
same(tv.Size.X / tv.Size.Y, 16 / 9, "karaoke screen")
assert(tvU < plan.rooms.Karaoke.u0 + 0.69 and count(booth, "Vesa") == 2, "wall mount opposite entrance")
local function sightlines()
	local fit: typeof(require("../Build/Residence93SouthFit")) = deps.Residence93SouthFit
	local entrance = fit.wall("SoundLobby")
	local east = entrance.at - entrance.depth / 2
	local tableU, tableV = coords(named(find(booth, "LacquerTable"), "Queue"))
	same(tableU, -23.765, "retain table U")
	same(tableV, -29.14, "retain table V")
	same(tvV, tableV, "TV aligned to table")
	local rearEdge, half, minimum = -math.huge, math.huge, math.huge
	local wings = 0
	local worst, nearEdge = 0, math.huge
	local keys = tagged(booth, T.Button, Names.Device.Karaoke)
	for _, wing in booth:GetChildren() do
		if wing.Name ~= "Crescent" then
			continue
		end
		wings += 1
		local seats = tagged(wing, T.Seat, Names.Pose.Sit)
		assert(#seats == 5, "five places per wing")
		for _, p in wing:GetDescendants() do
			if p:IsA("BasePart") then
				local x, y = coords(p)
				local w, d = span(p)
				rearEdge = math.max(rearEdge, x + w)
				half = math.min(half, math.abs(y - tableV) - d)
			end
		end
		for _, s in seats do
			local seat = part(s)
			local x, y, h = coords(seat)
			local look = axis(seat)
			local nearest = math.huge
			for _, key in keys do
				local a, b, c = coords(part(key))
				local eye = h
					+ (Kit.Plan.AVATAR_H - Kit.ClubLife.StrideHipHeight - Kit.Profile.Display.Rig.Head.Y / 2) * M
				nearest = math.min(nearest, math.sqrt((a - x) ^ 2 + (b - y) ^ 2 + (c - eye) ^ 2))
			end
			worst = math.max(nearest, worst)
			local length = math.sqrt((x - tvU) ^ 2 + (y - tvV) ^ 2)
			same((look.X * (tvU - x) - look.Z * (tvV - y)) / length, 1, "seated aim")
			for _, other in seats do
				if other == s then
					continue
				end
				local a, b = coords(part(other))
				local ahead = (a - x) * look.X - (b - y) * look.Z
				if ahead > 0 then
					local distance = math.abs((a - x) * look.Z + (b - y) * look.X)
					minimum = math.min(minimum, distance)
					local dx, deltaV = tvU - x, tvV + (if y > tvV then 1 else -1) * tv.Size.X * M / 2 - y
					nearEdge = math.min(
						nearEdge,
						math.abs(dx * (b - y) - deltaV * (a - x)) / math.sqrt(dx * dx + deltaV * deltaV)
					)
				end
			end
		end
	end
	assert(wings == 2, "split U")
	local width = Kit.Plan.CLEAR_COLUMN * M
	assert(
		2 * half >= width and east - rearEdge >= width and entrance.doors[2].width >= width,
		"continuous karaoke walk from east"
	)
	assert(minimum > Kit.Profile.Display.Rig.Head.X * M / 2, "karaoke sightlines past seated heads")
	assert(worst <= Kit.Seats.Distance * M, "seated queue range " .. worst)
	assert(nearEdge > Kit.Profile.Display.Rig.Head.X * M / 2, "near screen edge " .. nearEdge)
	print("TV nearest screen edge ray", nearEdge, "farthest seated reach", worst)
	print("TV", tvU, tvV, "east approach", east - rearEdge, "central aisle", 2 * half, "nearest head axis", minimum)
end
sightlines()
local rows: { number } = {}
for _, p in tagged(cinema, T.Seat, Names.Pose.Recline) do
	local seat = part(p)
	local _, y, z = coords(seat)
	local pad = named(assert(seat.Parent, "recliner"), "Cushion")
	local _, _, top = coords(pad)
	same(z + seat.Size.Y * M / 2, top + pad.Size.Y * M / 2 + 0.001, "recliner contact")
	table.insert(rows, y)
	same(axis(seat).Z, 1, "recliner faces screen")
end
table.sort(rows)
assert(#rows == 8 and count(cinema, "Footrest") == 8 and count(cinema, "DrinksWell") == 8, "recliner pairs")
for i = 1, 4 do
	same(rows[i + 4] - rows[i], 3.8, "row pitch")
end
local chairPositions: { number } = {}
for _, p in bar:GetChildren() do
	if p.Name == "CounterChair" then
		local x, y = coords(named(p, "Stool"))
		table.insert(chairPositions, x)
		same(y, -30.88, "bar station")
	end
end
table.sort(chairPositions)
assert(#chairPositions == 4, "counter chairs")
for i, x in { -1.18, -0.09, 1, 2.09 } do
	same(chairPositions[i], x, "stool station")
end

local function workAisle()
	local limit, edge = -math.huge, math.huge
	for _, item in find(bar, "Spirits"):GetDescendants() do
		if item:IsA("BasePart") and item.Name == "RecessedPull" then
			local _, y = coords(item)
			local _, b = span(item)
			limit = math.max(limit, y + b)
		end
	end
	for _, item in find(bar, "StoneCounter"):GetDescendants() do
		if item:IsA("BasePart") and item.Name == "Centre" then
			local _, y = coords(item)
			local _, b = span(item)
			edge = math.min(edge, y - b)
		end
	end
	same(edge - limit, 1.81, "closed work aisle")
end
workAisle()

-- The opaque lobby panel intercepts rays from both sides of the piano
-- arch to every corner of the protected fittings.
local function privacy()
	local fit: typeof(require("../Build/Residence93SouthFit")) = deps.Residence93SouthFit
	local face = fit.wall("ArtWall")
	local east = fit.wall("LoungeEast")
	local shield = fit.wall("LobbyScreen")
	assert(#face.doors == 0 and face.skin == "Walnut", "solid gallery wall")
	local entries: { { number } } = {}
	for _, s in { -1, 1 } do
		table.insert(entries, { east.at - east.depth / 2, east.doors[1].centre + s * east.doors[1].width / 2 })
	end
	for _, m in bar:GetChildren() do
		if m.Name ~= "CounterChair" and m.Name ~= "StoneCounter" and m.Name ~= "Spirits" then
			continue
		end
		for _, p in m:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			local x, y = coords(p)
			local a, b = span(p)
			for _, entry in entries do
				for _, station in { y - b, y + b } do
					local t = (shield.at - entry[2]) / (station - entry[2])
					local centre = entry[1] + t * (x - entry[1])
					assert(
						t > 0 and t < 1 and centre - t * a >= shield.lo and centre + t * a <= shield.hi,
						p:GetFullName() .. " exposed"
					)
				end
			end
		end
	end
end
privacy()
-- Check cylindrical pots against upright furniture in the furniture's
-- own axes, including the corner beside the piano's sofa.
local function checkPlanters()
	assert(count(piano, "Planter") == 1, "piano planter")
	local minimum = math.huge
	for _, room in root:GetChildren() do
		local items = room:GetDescendants()
		for _, pot in items do
			if not (pot.Name == "Pot" and pot:IsA("BasePart") and pot.Parent and pot.Parent.Name == "Planter") then
				continue
			end
			for _, p in items do
				if not p:IsA("BasePart") or not p.CanCollide or p.Parent == pot.Parent then
					continue
				end
				local delta = p.CFrame:PointToObjectSpace(pot.Position)
				local size = p.Size / 2
				local gap = math.huge
				if math.abs(p.CFrame.UpVector.Y) == 1 and math.abs(delta.Y) < (pot.Size.X / 2 + size.Y) then
					local dx, dz = math.max(0, math.abs(delta.X) - size.X), math.max(0, math.abs(delta.Z) - size.Z)
					gap = math.sqrt(dx * dx + dz * dz)
				elseif math.abs(p.CFrame.RightVector.Y) == 1 and math.abs(delta.X) < (pot.Size.X / 2 + size.X) then
					gap = math.sqrt(delta.Y * delta.Y + delta.Z * delta.Z) - size.Y
				end
				gap = (gap - pot.Size.Y / 2) * M
				assert(gap >= -tol, p:GetFullName() .. " planter gap " .. gap)
				minimum = math.min(minimum, gap)
			end
		end
	end
	return minimum
end

-- Simultaneously extend every drawer of both perpendicular record
-- cabinets. The footprint includes its contents, runners and handle.
local function recordsClearance()
	type Sweep = { x: number, y: number, w: number, d: number }
	local strokes: { Sweep } = {}
	local pot = named(find(records, "Planter"), "Pot")
	local px, py = coords(pot)
	local minimum = math.huge
	for _, grip in tagged(records, T.Button, Names.Slide.Drawer) do
		local handle = part(grip)
		local travel = handle.CFrame:VectorToWorldSpace(handle:GetAttribute(A.Travel) :: Vector3)
		local stroke = frame:VectorToObjectSpace(travel) * M
		local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
		for _, p in target(handle):GetDescendants() do
			if p:IsA("BasePart") then
				local x, y = coords(p)
				local w, d = span(p)
				x0, y0 = math.min(x0, x - w), math.min(y0, y - d)
				x1, y1 = math.max(x1, x + w), math.max(y1, y + d)
			end
		end
		local x, y = (x0 + x1 + stroke.X) / 2, (y0 + y1 - stroke.Z) / 2
		local w, d = (x1 - x0 + math.abs(stroke.X)) / 2, (y1 - y0 + math.abs(stroke.Z)) / 2
		local dx, dy = math.max(0, math.abs(px - x) - w), math.max(0, math.abs(py - y) - d)
		local gap = math.sqrt(dx * dx + dy * dy) - pot.Size.Y * M / 2
		assert(gap >= -tol, "open drawer crosses planter")
		minimum = math.min(minimum, gap)
		for _, other in strokes do
			assert(
				math.abs(x - other.x) >= w + other.w - tol or math.abs(y - other.y) >= d + other.d - tol,
				"record drawers cross"
			)
		end
		table.insert(strokes, { x = x, y = y, w = w, d = d })
	end
	assert(#strokes == 20, "both sideboards")
	return minimum
end
local potGap, drawerGap = checkPlanters(), recordsClearance()
local door = require("../ResidenceDoor")
local parts, seats, minimum = 0, 0, math.huge
local reserve = Kit.Plan.CLEAR_COLUMN * M
for _, p in root:GetDescendants() do
	if p:IsA("Seat") then
		seats += 1
		assert(p:HasTag(T.Seat) and p.CanTouch and p.CanCollide, p:GetFullName())
		local paired = p:FindFirstChild(Names.Ref.Partner)
		if paired ~= nil then
			assert(paired:IsA("ObjectValue") and paired.Value ~= nil, "paired reference")
			local peer = part(paired.Value)
			local across = p.CFrame:PointToObjectSpace(peer.Position)
			assert(across.X * (p:GetAttribute(A.Side) :: number) < 0, p:GetFullName() .. " pair order")
		end
	end
	if not p:IsA("BasePart") then
		continue
	end
	assert(p.Anchored and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0, p:GetFullName())
	parts += 1
	if not p.CanCollide then
		continue
	end
	local x, y = coords(p)
	local a, b = span(p)
	for _, pier in N.Plan.Piers do
		local dx, dy = math.max(math.abs(x - pier.u) - a, 0), math.max(math.abs(y - pier.v) - b, 0)
		-- Narrow-phase distance for the oblique crescent and swivel chairs.
		if math.abs(p.CFrame.UpVector.Y) == 1 then
			local q = p.CFrame:PointToObjectSpace(N.cf(pier.u, pier.v, 0).Position) * M
			dx, dy = math.max(math.abs(q.X) - p.Size.X * M / 2, 0), math.max(math.abs(q.Z) - p.Size.Z * M / 2, 0)
		end
		local distance = math.sqrt(dx * dx + dy * dy) - pier.r
		assert(distance >= reserve - tol, p:GetFullName() .. " at " .. pier.name .. " gap " .. distance)
		minimum = math.min(minimum, distance)
	end
	for _, w in plan.walls do
		if w.base > 0 then
			continue
		end
		local along, cross = if w.alongV then y else x, if w.alongV then x else y
		local half, depth = if w.alongV then b else a, if w.alongV then a else b
		for _, d in w.doors do
			local reach = math.abs(cross - w.at) - depth
			local clear = math.abs(along - d.centre) - half
			assert(
				reach >= door.Depth * M / 2 - tol or clear >= d.width / 2 - tol,
				p:GetFullName() .. " blocks " .. d.name
			)
			local lo, hi = plan.recess(d)
			assert(
				reach >= w.depth / 2 - tol or along + half <= lo + tol or along - half >= hi - tol,
				p:GetFullName() .. " pocket " .. d.name
			)
		end
	end
end
print(
	"PASS Residence93 south",
	parts,
	"parts",
	seats,
	"seats",
	minimum,
	"m minimum pier clearance",
	potGap,
	"m planter clearance",
	drawerGap,
	"m drawer to planter"
)
require("./residence93_listening").check(
	music,
	N,
	Form,
	deps.Residence93SouthListening,
	frameSrc,
	placeSrc,
	surveySrc,
	craftSrc,
	journalSrc,
	detailSrc,
	swapSrc
)
