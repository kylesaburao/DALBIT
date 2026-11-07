--!strict
-- Offline tests for a venue rig's colours (studio/club/client/VenueColours.luau): the accent as the
-- wash with no bus wash, the lerp between roles by mix (held to 0..1) for every role, an unknown role and an accent with
-- no colour warned once, a head's colour and a strip's share by the frame's hits, a laser ray's by its role and the
-- level's fixtures, and no new table on a frame. The colours are the test's own values. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_colours.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, unread here. It
-- prints one line per test and ends with the totals; it exits with an error when a test fails.
local LaserNames = require("../../client/Show/Laser/LaserNames")
local RaveBuses = require("../../client/RaveBuses")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local VenueColours = require("../../client/VenueColours")

type Vec3 = ShowTypes.Vec3
type RoomAccent = RoomTypes.RoomAccent
type ColourRole = RoomTypes.ColourRole

local TOLERANCE = 1e-9
local WHITE: Vec3 = { x = 0.9, y = 0.95, z = 1 }
local BLUE: Vec3 = { x = 0.1, y = 0.2, z = 1 }
local VIOLET: Vec3 = { x = 0.5, y = 0.3, z = 1 }
local RED: Vec3 = { x = 1, y = 0.1, z = 0.1 }
local ACCENT_A: RoomAccent = RoomNames.Accent.AccentA :: RoomAccent
local ACCENT_B: RoomAccent = RoomNames.Accent.AccentB :: RoomAccent
local ROLE = RaveBuses.new().ROLE

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: Vec3, b: Vec3, what: string)
	if math.abs(a.x - b.x) > TOLERANCE or math.abs(a.y - b.y) > TOLERANCE or math.abs(a.z - b.z) > TOLERANCE then
		error(string.format("%s: expected %g %g %g, got %g %g %g", what, b.x, b.y, b.z, a.x, a.y, a.z), 2)
	end
end

local function lerp(a: Vec3, b: Vec3, m: number): Vec3
	return { x = a.x + (b.x - a.x) * m, y = a.y + (b.y - a.y) * m, z = a.z + (b.z - a.z) * m }
end

local function colours(warnings: { string }?): VenueColours.Colours
	return VenueColours.new(
		{
			white = WHITE,
			blue = BLUE,
			accents = { [ACCENT_A] = VIOLET, [ACCENT_B] = RED },
		},
		ROLE,
		function(message: string)
			if warnings ~= nil then
				table.insert(warnings, message)
			end
		end
	)
end

test("with no bus wash the wash is the frame's accent, one at a time", function()
	local c = colours()
	VenueColours.frame(c, ACCENT_A, nil, true)
	eq(VenueColours.head(c), VIOLET, "accent A")
	VenueColours.frame(c, ACCENT_B, nil, true)
	eq(VenueColours.head(c), RED, "accent B")
end)

test("the bus's wash lerps from role to role by mix", function()
	local c = colours()
	VenueColours.frame(c, ACCENT_A, { from = ROLE.Wash, to = ROLE.Blue, mix = 1 }, true)
	near(VenueColours.head(c), BLUE, "ambient at full mix is blue")
	VenueColours.frame(c, ACCENT_B, { from = ROLE.Wash, to = ROLE.White, mix = 0.5 }, true)
	near(VenueColours.head(c), lerp(RED, WHITE, 0.5), "half way to white")
	VenueColours.frame(c, ACCENT_B, { from = ROLE.Wash, to = ROLE.Accent, mix = 0.5 }, true)
	near(VenueColours.head(c), RED, "own and accent are both the accent")
	VenueColours.frame(c, ACCENT_A, { from = ROLE.Wash, to = ROLE.Blue, mix = 0 }, true)
	near(VenueColours.head(c), VIOLET, "mix 0 is its from")
end)

test("the mix is held to 0..1", function()
	local c = colours()
	VenueColours.frame(c, ACCENT_A, { from = ROLE.Wash, to = ROLE.Blue, mix = 5 }, true)
	near(VenueColours.head(c), BLUE, "over 1")
	VenueColours.frame(c, ACCENT_A, { from = ROLE.Wash, to = ROLE.Blue, mix = -5 }, true)
	near(VenueColours.head(c), VIOLET, "under 0")
end)

test("an unknown role leaves the accent alone, warned once", function()
	local warnings: { string } = {}
	local c = colours(warnings)
	VenueColours.frame(c, ACCENT_A, { from = ROLE.Wash, to = "Nope", mix = 1 }, true)
	VenueColours.frame(c, ACCENT_A, { from = ROLE.Wash, to = "Nope", mix = 1 }, true)
	eq(VenueColours.head(c), VIOLET, "the accent stays")
	eq(#warnings, 1, "warned once")
end)

test("an accent with no colour keeps the last, warned once", function()
	local warnings: { string } = {}
	local c = VenueColours.new(
		{ white = WHITE, blue = BLUE, accents = { [ACCENT_A] = VIOLET } },
		ROLE,
		function(m: string)
			table.insert(warnings, m)
		end
	)
	VenueColours.frame(c, ACCENT_A, nil, true)
	VenueColours.frame(c, ACCENT_B, nil, true)
	VenueColours.frame(c, ACCENT_B, nil, true)
	eq(VenueColours.head(c), VIOLET, "the last accent stays")
	eq(#warnings, 1, "warned once")
end)

-- a laser frame of two rays, the second of this role and intensity
local function lasers(role: ColourRole, intensity: number): { RoomTypes.LaserFrame }
	local other: ColourRole = RoomNames.ColourRole.Accent :: ColourRole
	return {
		{
			projectorId = "laser",
			width = 1,
			brightness = 1,
			rays = {
				{ x = 0, y = 0, intensity = 1, role = other, valid = true },
				{ x = 0, y = 0, intensity = intensity, role = role, valid = true },
			},
		},
	}
end

test("a head: white on the frame a lit ray is impact white, else the wash", function()
	local c = colours()
	local impact: ColourRole = RoomNames.ColourRole.ImpactWhite :: ColourRole
	local accent: ColourRole = RoomNames.ColourRole.Accent :: ColourRole
	VenueColours.frame(c, ACCENT_B, nil, true)
	VenueColours.hits(c, nil, 0)
	eq(VenueColours.head(c), RED, "no lasers (BASELINE): the wash")
	VenueColours.hits(c, lasers(accent, 1), 0)
	eq(VenueColours.head(c), RED, "accent rays: the wash")
	VenueColours.hits(c, lasers(impact, 0), 0)
	eq(VenueColours.head(c), RED, "a dark impact white ray is no hit")
	VenueColours.hits(c, lasers(impact, 0.5), 0)
	eq(VenueColours.head(c), WHITE, "a lit impact white ray: white")
	VenueColours.hits(c, lasers(accent, 1), 1)
	eq(VenueColours.head(c), RED, "an arch flash is the strips' hit, not the heads'")
end)

test("a strip's tint: the accent, the hit's white on an arch flash", function()
	local c = colours()
	local impact: ColourRole = RoomNames.ColourRole.ImpactWhite :: ColourRole
	VenueColours.frame(c, ACCENT_B, nil, true)
	VenueColours.hits(c, nil, 0)
	eq(VenueColours.stripTint(c, ACCENT_B), ACCENT_B, "no flash")
	VenueColours.hits(c, nil, 0.3)
	eq(VenueColours.stripTint(c, ACCENT_B), VenueColours.HitTint, "the room's strobe strength over 0")
	VenueColours.hits(c, lasers(impact, 1), 0)
	eq(VenueColours.stripTint(c, ACCENT_B), ACCENT_B, "a laser's hit is the heads', not the strips'")
end)

test("a ray: the accent's role takes the accent where the lasers take it, every other role white", function()
	local c = colours()
	local accent: ColourRole = RoomNames.ColourRole.Accent :: ColourRole
	VenueColours.frame(c, ACCENT_B, { from = ROLE.Wash, to = ROLE.Blue, mix = 1 }, true)
	eq(VenueColours.ray(c, accent), RED, "an accent ray takes the raw accent, not the wash")
	eq(VenueColours.ray(c, RoomNames.ColourRole.Base :: ColourRole), WHITE, "base")
	eq(VenueColours.ray(c, RoomNames.ColourRole.Ambient :: ColourRole), WHITE, "ambient")
	eq(VenueColours.ray(c, RoomNames.ColourRole.ImpactWhite :: ColourRole), WHITE, "impact white")
	VenueColours.frame(c, ACCENT_B, nil, false)
	eq(VenueColours.ray(c, accent), WHITE, "a level whose fixtures don't take it: white")
end)

test("before the first frame the wash and the accent are white", function()
	local c = colours()
	eq(VenueColours.head(c), WHITE, "wash")
	eq(VenueColours.ray(c, RoomNames.ColourRole.Accent :: ColourRole), WHITE, "accent")
end)

test("a frame's lerp refills one record", function()
	local c = colours()
	local wash = { from = ROLE.Wash, to = ROLE.Blue, mix = 0.5 }
	VenueColours.frame(c, ACCENT_A, wash, true)
	local first = VenueColours.head(c)
	wash.mix = 0.25
	VenueColours.frame(c, ACCENT_A, wash, true)
	eq(VenueColours.head(c), first, "the same record")
	near(first, lerp(VIOLET, BLUE, 0.25), "refilled")
end)

test("an engine beam takes its pair's hero or accent colour, or white", function()
	local warnings = {}
	local c = colours(warnings)
	VenueColours.frame(c, ACCENT_A, nil, true)
	local pair: LaserNames.ColourPair = { hero = ACCENT_B, accent = ACCENT_A }
	eq(VenueColours.laser(c, LaserNames.Colour.Hero, pair), RED, "hero")
	eq(VenueColours.laser(c, LaserNames.Colour.Accent, pair), VIOLET, "accent")
	eq(VenueColours.laser(c, LaserNames.Colour.White, pair), WHITE, "white")
	eq(#warnings, 0, "no warning")
	c.palette.accents[ACCENT_B] = nil
	eq(VenueColours.laser(c, LaserNames.Colour.Hero, pair), VIOLET, "an accent with no colour: the frame's accent")
	eq(#warnings, 1, "an accent with no colour warned")
end)

test("an engine flash is the heads' hit", function()
	local c = colours()
	VenueColours.engineHits(c, true, 0)
	eq(VenueColours.head(c), WHITE, "white on the flash")
	eq(c.stripHit, false, "no strip hit with no strobe")
	VenueColours.frame(c, ACCENT_A, nil, true)
	VenueColours.engineHits(c, false, 1)
	eq(VenueColours.head(c), VIOLET, "no flash: the wash")
	eq(c.stripHit, true, "the strobe is the strips' hit")
end)

test("the module is frozen", function()
	eq(table.isfrozen(VenueColours), true, "VenueColours frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " venue colours test(s) failed: " .. table.concat(failed, "; "))
end
