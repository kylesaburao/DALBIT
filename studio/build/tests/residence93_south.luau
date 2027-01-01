--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_south.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/ResidenceFurniture.luau studio/build/Build/ResidencePlumbing.luau studio/build/Build/Residence93.luau studio/build/Build/Residence93SuitesFit.luau studio/build/Build/Residence93Bath.luau studio/build/Build/ResidenceSocialDecor.luau studio/build/Build/Residence93SouthFit.luau studio/build/Build/Residence93SouthDeck.luau studio/build/Build/Residence93EastDetails.luau studio/build/Build/Residence93EastCabinets.luau studio/build/Build/Residence93SouthListening.luau studio/build/Build/Residence93SouthWest.luau studio/build/Build/Residence93SouthBar.luau studio/build/Build/Residence93SouthSalon.luau studio/build/Build/Residence93South.luau
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, furnitureSrc, plumbingSrc, bindingSrc, fitSrc, bathSrc, decorSrc, southFitSrc, deckSrc, eastSrc, cabinetSrc, listeningSrc, westSrc, barSrc, salonSrc, southSrc =
	...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local Names = require("../Build/Residence93Names")
local deps = {
	ResidenceNative = N,
	Residence93Names = Names,
	ResidenceRooms = require("../Build/ResidenceRooms"),
	ResidenceFloorsPlan = require("../Build/ResidenceFloorsPlan"),
	ResidencePrivatePlan = require("../Build/ResidencePrivatePlan"),
}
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
local function devices(m: Instance, key: string, n: number)
	local out = tagged(m, T.Device, key)
	assert(#out == n, m.Name .. " device " .. key)
	local inputs = tagged(m, T.Button, key)
	assert(#inputs == #out, key .. " button coverage")
	for _, button in inputs do
		local obj = target(button)
		assert(table.find(out, obj) and button:GetAttribute(A.Room) == obj:GetAttribute(A.Room), key .. " target")
	end
	return out
end
devices(bar, Names.Device.Glass, 1)
devices(bar, Names.Device.Mix, 1)
devices(piano, Names.Device.Piano, 1)
devices(powder, Names.Device.Bidet, 1)
devices(booth, Names.Device.Mic, 2)
assert(#tagged(powder, T.Mirror, nil) == 1 and #tagged(powder, T.Light, nil) > 0, "lit vanity")
assert(count(piano, "Ivory") == 52 and count(piano, "Ebony") == 36 and count(piano, "Pedal") == 3, "grand piano")
assert(count(tasting, "Swivel") == 2, "tasting pair")
assert(count(tasting, "ChillTray") == 6 and #tagged(tasting, T.Device, Names.Device.Wagashi) > 0, "self-serve drawers")
assert(count(quiet, "BotanicalField") > 1 and count(quiet, "Coffer") == 1, "botanical canopy and inset")
assert(count(records, "RecordBin") == 5, "five bins")
assert(count(booth, "Place") == 10, "karaoke crescent")
local wave = find(music, "WaveChaise")
assert(#tagged(wave, T.Seat, Names.Pose.Recline) == 2 and count(wave, "Piping") > 0, "paired wave")
assert(
	count(music, "Floorstander") == 2 and count(music, "WallSpeaker") > 0 and count(music, "Coaxial") > 0,
	"stereo and recessed"
)
assert(#tagged(music, T.Speaker, nil) == 2, "stereo pair")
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
for _, p in devices(booth, Names.Device.Karaoke, 2) do
	local display = part(p)
	local _, y = coords(display)
	local front = axis(display)
	assert(front.X < 0 and (y + 29.14) * front.Z > 0, "angled inward")
end
local rows: { number } = {}
for _, p in tagged(cinema, T.Seat, Names.Pose.Recline) do
	local seat = part(p)
	local _, y = coords(seat)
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

-- The opaque lobby panel intercepts rays cast from both entrance
-- edges to every corner of the protected fittings.
local function privacy()
	local fit: typeof(require("../Build/Residence93SouthFit")) = deps.Residence93SouthFit
	local face = fit.wall("ArtWall")
	local east = fit.wall("LoungeEast")
	local shield = fit.wall("LobbyScreen")
	local entries: { { number } } = {}
	for _, s in { -1, 1 } do
		table.insert(entries, { face.doors[1].centre + s * face.doors[1].width / 2, face.at })
		table.insert(entries, { east.at, east.doors[1].centre + s * east.doors[1].width / 2 })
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
print("PASS Residence93 south", parts, "parts", seats, "seats", minimum, "m minimum pier clearance")
