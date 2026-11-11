--!strict
-- Offline test of the hall booth's gear and the hall's light fixtures (Build/HallGearLayout and Build/HallLightsLayout,
-- brief 61 items 118, 130 and 131; docs/detail-notes/61/cdj-booth.md and hall-lights.md) on the real Kit and Plan:
--   - keep-outs hold: no piece enters the DJ's standing space, the console's front out to the line prompt's point, or a
--     channel's stone cube; every piece of the gear is on the console's top; every can is at least CanServiceClear from
--     every ceiling service point (the check itself is shown to catch a piece placed inside a volume);
--   - counts match Kit: the gear's pieces per unit and in all, the lights' parts and Lights (cans and wash carriers);
--   - fingerprints are stable across two builds, and a changed Kit value moves only the elements it reaches;
--   - joints meet: every piece touches another in its unit, each unit rests on the console's top, the cables end on
--     their jacks, the jog's stack and the screen's riser are contiguous;
--   - names: every piece's name and gui, and every light, is one the client finds in Kit's tables.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/build/tests/hall_gear.luau kit studio/npc/tests/kit.luau
-- It prints one line per check and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local Gear = require("../Build/HallGearLayout")
local Lights = require("../Build/HallLightsLayout")
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../Plan")

local Kit = KitLoad.load(kitSrc, stubsSrc, Plan)
local G = Kit.HallGear
local L = Kit.HallLights
-- studs: float tolerance
local EPS = 1e-6

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end

-- closed boxes touch or overlap
local function meets(a: Gear.Volume, b: Gear.Volume): boolean
	return a.x0 <= b.x1 + EPS
		and b.x0 <= a.x1 + EPS
		and a.y0 <= b.y1 + EPS
		and b.y0 <= a.y1 + EPS
		and a.z0 <= b.z1 + EPS
		and b.z0 <= a.z1 + EPS
end

local function startsWith(s: string, prefix: string): boolean
	return string.sub(s, 1, #prefix) == prefix
end

local function allValues(t: { [string]: string }): { string }
	local out: { string } = {}
	for _, v in t do
		table.insert(out, v)
	end
	return out
end

local function named(names: { string }, name: string): boolean
	for _, n in names do
		if startsWith(name, n) then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------- the gear
local site = Gear.siteOf(Plan)
local keep = Gear.reserve(site, G)
local units = Gear.place(site, G, keep)
local byName: { [string]: Gear.Element } = {}
local total = 0
for _, e in units do
	byName[e.name] = e
	total += #e.pieces
end
local M = G.Names.Model

check(#keep == 2, "two keep-out volumes reserved: the DJ's stand and the console's front")
local stand, front = keep[1], keep[2]
check(
	stand.x0 < site.spot[1] and site.spot[1] < stand.x1 and stand.y0 < site.spot[2] and site.spot[2] < stand.y1,
	"the DJ's stand surrounds Plan.DJ_SPOT"
)
check(
	front.y0 >= site.console[4]
		and front.y1 >= site.front[2]
		and front.x0 <= site.front[1]
		and site.front[1] <= front.x1,
	"the console's front reaches Plan.DJ_FRONT"
)
check(stand.z1 - stand.z0 == Plan.AVATAR_H and front.z1 - front.z0 > 0, "the volumes stand as tall as the avatar")

-- a piece placed in the stand is caught by the check
local probe: Gear.Piece = {
	id = "Probe",
	element = "Probe",
	name = "Probe",
	shape = Gear.Shape.Box,
	role = Gear.Role.Body,
	x = site.spot[1],
	y = site.spot[2],
	z = site.zPlinth + 1,
	sa = 1,
	sb = 1,
	sz = 1,
	pitch = 0,
}
check(Gear.overlaps(Gear.boundsOf(probe), stand), "the keep-out check catches a piece inside the DJ's stand")
check(
	not pcall(Gear.place, site, G, { { id = "All", x0 = -1e6, y0 = -1e6, z0 = -1e6, x1 = 1e6, y1 = 1e6, z1 = 1e6 } }),
	"place asserts when a volume holds a piece"
)

local clear, onTop = true, true
local c = site.console
for _, e in units do
	for _, p in e.pieces do
		local box = Gear.boundsOf(p)
		for _, k in keep do
			clear = clear and not Gear.overlaps(box, k)
		end
		onTop = onTop
			and box.x0 >= c[1] - EPS
			and box.x1 <= c[3] + EPS
			and box.y0 >= c[2] - EPS
			and box.y1 <= c[4] + EPS
			and box.z0 >= site.zTop - EPS
	end
end
check(clear, "no gear piece is inside a keep-out volume")
check(onTop, "every gear piece is on the console's top")

-- counts from Kit, by a different route than the layout's
local cells = G.GridCols * G.GridRows
local playerParts = 4 -- feet
	+ 4 -- body, front, lip, plate
	+ 4 -- jog base, rim, platter, centre
	+ cells
	+ 3 -- tempo slot, cap, tick
	+ 2 -- riser, screen
	+ 1 -- browse
	+ 2 -- jacks
local channelParts = #G.KnobSlots * 2 + 1 + 2 + 1 -- knob caps and pointers, cue, fader slot and cap, meter
local mixerParts = 4 + 4 + 1 + G.Channels * channelParts + 2 + 2 + 1 + 2 -- carcass, display, channels, cross, phones, inlay, jacks
check(
	#byName[M.PlayerA].pieces == playerParts and #byName[M.PlayerB].pieces == playerParts,
	"each player has " .. playerParts .. " parts"
)
check(#byName[M.Mixer].pieces == mixerParts, "the mixer has " .. mixerParts .. " parts")
check(#byName[M.Cables].pieces == 3, "three cables")
check(#byName[M.Phones].pieces == 4, "four headphone parts")
check(total == 2 * playerParts + mixerParts + 3 + 4, "the gear is " .. total .. " parts in all")
local lit = 0
for _, e in units do
	for _, p in e.pieces do
		if p.gui ~= nil then
			lit += 1
		end
	end
end
check(
	lit == 2 * 3 + 1 + G.Channels,
	"screens: a plate, jog and screen per player, the mixer's display and a meter per channel"
)

-- fingerprints
local again = Gear.place(site, G, Gear.reserve(site, G))
local stable = #again == #units
for i, e in units do
	stable = stable and again[i].name == e.name and Gear.fingerprint(again[i]) == Gear.fingerprint(e)
end
check(stable, "every gear element's fingerprint is the same in two builds")
local moved = table.clone(G)
moved.ScreenLean = G.ScreenLean + 1
local after = Gear.place(site, moved, Gear.reserve(site, moved))
local changed: { string } = {}
for i, e in units do
	if Gear.fingerprint(after[i]) ~= Gear.fingerprint(e) then
		table.insert(changed, e.name)
	end
end
table.sort(changed)
check(
	#changed == 2 and changed[1] == M.PlayerA and changed[2] == M.PlayerB,
	"a changed screen lean moves only the two players' fingerprints"
)

-- joints
local function touchesAnother(e: Gear.Element): boolean
	for i, p in e.pieces do
		local ok = false
		for j, q in e.pieces do
			ok = ok or (i ~= j and meets(Gear.boundsOf(p), Gear.boundsOf(q)))
		end
		if not ok then
			return false
		end
	end
	return true
end
for _, e in units do
	if e.name ~= M.Cables then
		check(touchesAnother(e), e.name .. ": every piece touches another")
	end
	local rests = false
	for _, p in e.pieces do
		rests = rests or near(Gear.boundsOf(p).z0, site.zTop)
	end
	check(rests or e.name == M.Cables, e.name .. " rests on the console's top")
end
local jacks: { Gear.Volume } = {}
for _, e in units do
	for _, p in e.pieces do
		if startsWith(p.name, G.Names.Part.Jack) then
			table.insert(jacks, Gear.boundsOf(p))
		end
	end
end
local cableOk = true
for _, p in byName[M.Cables].pieces do
	local ends = 0
	for _, j in jacks do
		if meets(Gear.boundsOf(p), j) then
			ends += 1
		end
	end
	cableOk = cableOk and ends >= (if p.name == G.Names.Part.Mains then 1 else 2)
end
check(cableOk, "each link meets two jacks and the mains meets one")
local function one(e: Gear.Element, name: string): Gear.Piece
	local found: Gear.Piece? = nil
	for _, p in e.pieces do
		if p.name == name then
			found = p
		end
	end
	assert(found ~= nil, "hall_gear: no piece named " .. name)
	return found
end
local P = G.Names.Part
local pa = byName[M.PlayerA]
local base, rim, platter, centre = one(pa, P.JogBase), one(pa, P.JogRim), one(pa, P.JogPlatter), one(pa, P.JogCentre)
check(
	near(base.z + base.sz / 2, rim.z - rim.sz / 2)
		and near(rim.z + rim.sz / 2, platter.z - platter.sz / 2)
		and near(platter.z + platter.sz / 2, centre.z - centre.sz / 2),
	"the jog's base, rim, platter and centre display stack with no gap"
)
local riser, screenPiece = one(pa, P.Riser), one(pa, P.Screen)
check(
	Gear.boundsOf(screenPiece).z0 <= riser.z + riser.sz / 2 + EPS
		and meets(Gear.boundsOf(screenPiece), Gear.boundsOf(riser)),
	"the screen stands on its riser"
)

-- names
local partNames = allValues(P)
local guiNames = allValues(G.Names.Gui)
local namesOk, guiOk = true, true
for _, e in units do
	for _, p in e.pieces do
		namesOk = namesOk and named(partNames, p.name)
		guiOk = guiOk and (p.gui == nil or named(guiNames, p.gui.name))
	end
end
check(namesOk, "every gear piece is named from Kit.HallGear.Names.Part")
check(guiOk, "every screen is named from Kit.HallGear.Names.Gui")
check(
	table.find(allValues(G.Names.Model), M.PlayerA) ~= nil and #allValues(G.Names.Model) == #units,
	"the gear's units are Kit.HallGear.Names.Model's"
)

-- ---------------------------------------------------------------- the lights
local lsite = Lights.siteOf(Plan, Kit.Detail)
local lkeep = Lights.reserve(lsite)
local lunits = Lights.place(lsite, L, lkeep)
local lby: { [string]: Lights.Element } = {}
for _, e in lunits do
	lby[e.name] = e
end
local LM = L.Names.Model
check(#lkeep == #Plan.CHANNEL_CUBES, "every channel cube is a keep-out volume")
local lclear = true
local carriers, cans, kerbs, lightsN, partsN = 0, 0, 0, 0, 0
for _, e in lunits do
	for _, p in e.pieces do
		partsN += 1
		local box = Lights.boundsOf(p)
		for _, k in lkeep do
			lclear = lclear and not Lights.overlaps(box, k)
		end
		if p.light ~= nil then
			lightsN += 1
		end
		if p.name == L.Names.Part.Carrier then
			carriers += 1
		elseif p.name == L.Names.Part.Can then
			cans += 1
		elseif p.name == L.Names.Part.Kerb then
			kerbs += 1
		end
	end
end
check(lclear, "no light fixture part is inside a channel cube's volume")
check(cans == L.CanCols * L.CanRows, "cans: " .. cans .. " from Kit's grid")
check(carriers == L.WashCarriers, "wash carriers: " .. carriers)
check(kerbs == #Plan.CHANNELS * L.KerbSegments, "kerb strips: " .. kerbs)
check(lightsN == cans + carriers, "lights: " .. lightsN .. " (one per can and per wash carrier)")
check(
	partsN == 1 + L.WashCarriers + #Plan.CHANNELS * L.KerbSegments + L.CanCols * L.CanRows,
	"light fixture parts: " .. partsN
)
check(Kit.Light.HallCan.Shadows == false and Kit.Light.HallBoothWash.Shadows == false, "no new light casts shadows")
check(L.Rest > 0 and L.Rest < 1 and L.StripRest > 0 and L.StripRest < 1, "the rest values are fractions")

-- every can clear of the service points, by the grid read from Kit here
local nearest = math.huge
for _, p in lby[LM.Cans].pieces do
	local j = 0
	while Kit.Detail.SERVICE_ORIGIN + j * Kit.Detail.SERVICE_PITCH <= Plan.PLATE do
		local sy = Kit.Detail.SERVICE_ORIGIN + j * Kit.Detail.SERVICE_PITCH
		local i = 0
		while Kit.Detail.SERVICE_ORIGIN + i * Kit.Detail.SERVICE_PITCH <= Plan.PLATE do
			local sx = Kit.Detail.SERVICE_ORIGIN + i * Kit.Detail.SERVICE_PITCH
			nearest = math.min(nearest, math.sqrt((p.x - sx) ^ 2 + (p.y - sy) ^ 2))
			i += 1
		end
		j += 1
	end
end
check(
	nearest >= L.CanServiceClear,
	"every can is at least " .. L.CanServiceClear .. " from every ceiling service point"
)
local cx = (Plan.DJ_CONSOLE[1] + Plan.DJ_CONSOLE[3]) / 2
local axis = 0
for _, p in lby[LM.Cans].pieces do
	axis += p.x - cx
end
check(near(axis, 0), "the cans are centred on the hall's axis")

-- kerb strips: segment numbers 1 to KerbSegments on each, inside the kerb's run, on the kerb's water-facing face
local seen: { [number]: number } = {}
local runOk = true
for _, p in lby[LM.Kerb].pieces do
	local seg = p.segment
	assert(seg ~= nil, "hall_gear: a kerb strip has no segment number")
	seen[seg] = (seen[seg] or 0) + 1
	local box = Lights.boundsOf(p)
	runOk = runOk and box.y0 >= lsite.runY0 - EPS and box.y1 <= lsite.runY1 + EPS
	runOk = runOk and near(box.z1, lsite.zFloor) and near(box.z0, lsite.zFloor - lsite.drop)
end
local segOk = true
for k = 1, L.KerbSegments do
	segOk = segOk and seen[k] == #Plan.CHANNELS
end
check(segOk, "each segment number from 1 to " .. L.KerbSegments .. " is on every channel")
check(runOk, "the kerb strips run between the first and last cube rows, from the water up to the floor")

-- the wash sits in the kick's recess: strip against the kick face, carriers touching the strip, all under the block
local wash = lby[LM.Wash]
local strip: Lights.Piece? = nil
for _, p in wash.pieces do
	if p.name == L.Names.Part.Strip then
		strip = p
	end
end
assert(strip ~= nil, "hall_gear: the wash has no strip")
local sBox = Lights.boundsOf(strip)
check(
	near(sBox.y1 - sBox.y0, L.WashT) and near(sBox.y0, Plan.DJ_CONSOLE[4] - Kit.Detail.KICK_D),
	"the wash strip stands against the kick's face"
)
check(
	sBox.z1 < lsite.zPlinth + lsite.kickH and near(sBox.z0, lsite.zPlinth),
	"the wash strip is under the block above the kick"
)
local carrierOk = true
for _, p in wash.pieces do
	if p.name == L.Names.Part.Carrier then
		local b = Lights.boundsOf(p)
		carrierOk = carrierOk and b.y1 <= Plan.DJ_CONSOLE[4] + EPS and b.y0 >= sBox.y0 - EPS and p.pitch == -L.WashTilt
	end
end
check(carrierOk, "the wash carriers sit inside the recess, tilted down")

-- fingerprints
local lagain = Lights.place(lsite, L, Lights.reserve(lsite))
local lstable = #lagain == #lunits
for i, e in lunits do
	lstable = lstable and Lights.fingerprint(lagain[i]) == Lights.fingerprint(e)
end
check(lstable, "every light element's fingerprint is the same in two builds")
local lmoved = table.clone(L)
lmoved.CanPitch = L.CanPitch + 1
local lafter = Lights.place(lsite, lmoved, Lights.reserve(lsite))
local lchanged: { string } = {}
for i, e in lunits do
	if Lights.fingerprint(lafter[i]) ~= Lights.fingerprint(e) then
		table.insert(lchanged, e.name)
	end
end
check(#lchanged == 1 and lchanged[1] == LM.Cans, "a changed can pitch moves only the cans' fingerprint")

-- names
local lpartNames = allValues(L.Names.Part)
local lnamesOk = true
for _, e in lunits do
	for _, p in e.pieces do
		lnamesOk = lnamesOk and named(lpartNames, p.name)
		if p.light ~= nil then
			lnamesOk = lnamesOk and Kit.Light[p.light] ~= nil
		end
	end
end
check(lnamesOk, "every light part is named from Kit.HallLights.Names.Part and every light from Kit.Light")
check(
	#allValues(LM) == #lunits and lby[LM.Wash] ~= nil and lby[LM.Kerb] ~= nil and lby[LM.Cans] ~= nil,
	"the light units are Kit.HallLights.Names.Model's"
)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("hall_gear: " .. failed .. " checks failed")
end
print("ALL PASS")
