--!strict
-- The entrance hall's mix-driven light fixtures (brief 61 items 130 and 131; docs/detail-notes/61/hall-lights.md):
-- Build's thin glue over HallLightsLayout's pieces. One Model per element (Kit.HallLights.Names.Model), its parts named
-- from Names.Part, each light named by its Kit.Light key (HallCan, HallBoothWash), a kerb strip's order in its Segment
-- attribute (Names.Segment). Built at rest: a light at Kit.HallLights.Rest of its Kit.Light brightness, a strip at
-- Kit.HallLights.StripRest transparency; the client HallPulse drives both from the same two values. Every light is
-- warm Kit.LightColor, every lit part the Glow palette entry, no shadows. Every part is decor.
--   HallLights.site() -> HallLightsLayout.Site          -- from Plan and Kit.Detail
--   HallLights.elements() -> {HallLightsLayout.Element} -- the elements, placed against their keep-out volumes (pure)
--   HallLights.build(f) -> {Instance}                   -- one chunk per element into folder f
-- ModuleScript at ServerStorage.DalbitBuild.Build.HallLights. Mirror of studio/build/Build/HallLights.luau. Test:
-- studio/build/tests/hall_gear.luau.
local Kit = require("../Kit")
local Layout = require("./HallLightsLayout")

local Plan, P, D, L = Kit.Plan, Kit.Palette, Kit.Detail, Kit.HallLights
local ROLE, SHAPE = Layout.Role, Layout.Shape

local DECOR = table.freeze({ decor = true, CastShadow = false })
local FINISH = table.freeze({
	[ROLE.Glow] = P.Glow,
	[ROLE.Housing] = P.Hood,
	[ROLE.Carrier] = P.Invisible,
})
-- the roles that rest translucent: the lit strips
local LIT = table.freeze({ [ROLE.Glow] = true })

local HallLights = {}

function HallLights.site(): Layout.Site
	return Layout.siteOf(Plan, D)
end

function HallLights.elements(): { Layout.Element }
	local site = HallLights.site()
	return Layout.place(site, L, Layout.reserve(site))
end

local function part(m: Instance, p: Layout.Piece): BasePart
	local finish = FINISH[p.role]
	assert(finish ~= nil, "HallLights: no finish for the role " .. p.role)
	local opts = if LIT[p.role] then { decor = true, CastShadow = false, Transparency = L.StripRest } else DECOR
	local made: BasePart
	if p.shape == SHAPE.Disc then
		made = Kit.cylinder(m, p.name, p.x, p.y, p.z - p.sz / 2, p.z + p.sz / 2, p.sa / 2, finish, opts) :: BasePart
	else
		made = Kit.boxAt(m, p.name, p.x, p.y, p.z, p.sa, p.sb, p.sz, 0, finish, opts) :: BasePart
	end
	if p.pitch ~= 0 then
		made.CFrame = made.CFrame * CFrame.Angles(math.rad(p.pitch), 0, 0)
	end
	if p.segment ~= nil then
		made:SetAttribute(L.Names.Segment, p.segment)
	end
	if p.light ~= nil then
		local light = Kit.light(made, p.light) :: Light
		light.Brightness = Kit.Light[p.light].Brightness * L.Rest
	end
	return made
end

function HallLights.build(f: Instance): { Instance }
	local out: { Instance } = {}
	for _, e in HallLights.elements() do
		local m, flush = Kit.chunk(e.name)
		for _, p in e.pieces do
			part(m, p)
		end
		table.insert(out, flush(f))
	end
	return out
end

return HallLights
