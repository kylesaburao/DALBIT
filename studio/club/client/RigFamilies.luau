--!strict
-- Which show families each venue's rig turns into light (brief 46 item 50), so a family no venue lights warns at the
-- session's start instead of failing silently. A family counts as covered only if something turns it into light, not
-- merely because a bus field gets written. Pure Luau, no Roblox API and no Kit: the caller passes the venue's Show
-- values, its coverage table and its warn. Its check only warns, so no bus field or attribute depends on it; present
-- gives a venue's room writers the switches of the families its fixtures have.
--   RigFamilies.Name
--     every family's name: the switched ones (Heads, Kit's Show.Heads; the rest Kit's Show.Families keys) and the outputs
--     with no switch (DjLight, Swell, StickWash)
--   RigFamilies.ORDER: the names in report order
--   RigFamilies.Club, RigFamilies.Stadium (Coverage)
--     lit: each family's module that turns it into light; absent: each family whose fixture doesn't exist in the venue,
--     and why. A family in neither is missing: in the stadium the room's Strobes only colour the heads and lasers on a
--     hit (VenueColours.hits) and its LedBar strobe lights never fire, its DjLight has no built light, and its StickWash
--     has no reader (StickColor follows ECLIPSE's wash alone).
--   RigFamilies.missing(show, coverage) -> { string }
--     in ORDER, every switched family that is on and in neither lit nor absent and every no-switch output in neither,
--     then, sorted, every key of show.Families that isn't a Name (a new Kit family nobody listed). A switch off or nil
--     is covered; Heads counts as on when show.Heads ~= nil.
--   RigFamilies.check(venueId, show, coverage, warn)
--     one warn line naming the venue and every missing family, comma separated; nothing with none missing.
--   RigFamilies.present(families, coverage) -> Families
--     a new table: the venue's Families with every family in coverage.absent false, so a writer of a family whose fixture
--     doesn't exist stays quiet. The input is left as it is (Kit's is frozen).
-- State: none. Test: studio/club/tests/show/rig_families.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RigFamilies. Mirror of studio/club/client/RigFamilies.luau.
local MODULE = "RigFamilies"

export type Families = { [string]: boolean }
export type Show = { Heads: any?, Families: Families }
export type Coverage = { lit: { [string]: string }, absent: { [string]: string } }

local Name = table.freeze({
	Heads = "Heads",
	Lasers = "Lasers",
	Loop = "Loop",
	Haze = "Haze",
	Blasts = "Blasts",
	Strobes = "Strobes",
	Wash = "Wash",
	LedWalls = "LedWalls",
	Glass = "Glass",
	Leak = "Leak",
	Vip = "Vip",
	DjLight = "DjLight",
	Swell = "Swell",
	StickWash = "StickWash",
})

local ORDER: { string } = table.freeze({
	Name.Heads,
	Name.Lasers,
	Name.Loop,
	Name.Haze,
	Name.Blasts,
	Name.Strobes,
	Name.Wash,
	Name.LedWalls,
	Name.Glass,
	Name.Leak,
	Name.Vip,
	Name.DjLight,
	Name.Swell,
	Name.StickWash,
})

-- the outputs with no switch: always on
local NO_SWITCH: { [string]: boolean } = table.freeze({
	[Name.DjLight] = true,
	[Name.Swell] = true,
	[Name.StickWash] = true,
})

-- ORDER as a set, for a Families key nobody listed
local function known(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, family in ORDER do
		set[family] = true
	end
	return table.freeze(set)
end
local KNOWN = known()

-- the modules named more than once below
local CLUB_RIG_LOOK = "ClubRigLook"
local CLUB_RIG_LED = "ClubRigLed"

local Club: Coverage = table.freeze({
	lit = table.freeze({
		[Name.Heads] = "ClubRigHeads",
		[Name.Lasers] = "LaserAims",
		[Name.Loop] = "RaveRigLoop",
		[Name.Haze] = "ClubRigHaze",
		[Name.Blasts] = "ClubBlastsWire",
		[Name.Strobes] = CLUB_RIG_LOOK,
		[Name.Wash] = CLUB_RIG_LOOK,
		[Name.LedWalls] = CLUB_RIG_LED,
		[Name.Glass] = CLUB_RIG_LED,
		[Name.Leak] = CLUB_RIG_LED,
		[Name.Vip] = "ClubRigInlay",
		[Name.DjLight] = "RaveRigDj",
		[Name.Swell] = "ClubRigLevels",
		[Name.StickWash] = "StickColor",
	}),
	absent = table.freeze({}),
})

local Stadium: Coverage = table.freeze({
	lit = table.freeze({
		[Name.Heads] = "StadiumHeads",
		[Name.Lasers] = "LaserFan",
		[Name.Haze] = "StadiumHaze",
		[Name.Blasts] = "StadiumBlasts",
		[Name.Wash] = "StadiumFixtures",
		[Name.LedWalls] = "StadiumStrips",
		[Name.Swell] = "VenueRigSession",
	}),
	absent = table.freeze({
		[Name.Loop] = "the stadium's plan has no overhead loop",
		[Name.Glass] = "the stadium has no glass lines (SeoulRoom's Glass group is empty)",
		[Name.Leak] = "the stadium has no door leak (SeoulRoom's Leak group is empty)",
		[Name.Vip] = "the stadium's plan has no VIP inlay",
	}),
})

local RigFamilies = {
	Name = Name,
	ORDER = ORDER,
	Club = Club,
	Stadium = Stadium,
}

local function isOn(show: Show, family: string): boolean
	if family == Name.Heads then
		return show.Heads ~= nil
	end
	return NO_SWITCH[family] == true or show.Families[family] == true
end

function RigFamilies.missing(show: Show, coverage: Coverage): { string }
	local out: { string } = {}
	for _, family in ORDER do
		if isOn(show, family) and coverage.lit[family] == nil and coverage.absent[family] == nil then
			table.insert(out, family)
		end
	end
	local unknown: { string } = {}
	for family in show.Families do
		if KNOWN[family] == nil then
			table.insert(unknown, family)
		end
	end
	table.sort(unknown)
	table.move(unknown, 1, #unknown, #out + 1, out)
	return out
end

function RigFamilies.check(venueId: string, show: Show, coverage: Coverage, warn: (message: string) -> ())
	local missing = RigFamilies.missing(show, coverage)
	if #missing > 0 then
		warn(MODULE .. " (" .. venueId .. "): no module turns these into light: " .. table.concat(missing, ", "))
	end
end

function RigFamilies.present(families: Families, coverage: Coverage): Families
	local out = table.clone(families)
	for family in coverage.absent do
		out[family] = false
	end
	return out
end

return table.freeze(RigFamilies)
