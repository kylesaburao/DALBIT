-- Oak raft and soffit constructors: the floating oak-slat raft with its hidden light
-- carriers, and the portal's oak-slat soffit with its recessed light lines.
-- Plan rects are {x0, y0, x1, y1}; slats run north-south.
-- Mirror of studio/build/Build/Raft.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Raft = {}

local SLAT_W = Plan.SLAT_PITCH / 2

-- Slat centres origin + i * SLAT_PITCH whose whole slat lies within lo..hi.
local function slatCentres(origin, lo, hi)
	local out = {}
	local i = math.ceil((lo + SLAT_W / 2 - origin) / Plan.SLAT_PITCH)
	local c = origin + i * Plan.SLAT_PITCH
	while c + SLAT_W / 2 <= hi do
		table.insert(out, c)
		c += Plan.SLAT_PITCH
	end
	return out
end

local function inner(r)
	local f = D.FASCIA_T
	return { r[1] + f, r[2] + f, r[3] - f, r[4] - f }
end

-- Raft over rect with its underside at z: fascia, slats, glow diffuser, top panel and
-- one hanger near each corner up to zHang.
function Raft.raft(folder, name, rect, z, zHang)
	local m, flush = Kit.chunk(name)
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	local f, top = D.FASCIA_T, z + Plan.RAFT_T
	local i = inner(rect)
	Kit.box(m, "Fascia_S", x0, y0, z, x1, y0 + f, top, P.Oak)
	Kit.box(m, "Fascia_N", x0, y1 - f, z, x1, y1, top, P.Oak)
	Kit.box(m, "Fascia_W", x0, i[2], z, x0 + f, i[4], top, P.Oak)
	Kit.box(m, "Fascia_E", x1 - f, i[2], z, x1, i[4], top, P.Oak)
	for n, c in slatCentres(x0, i[1], i[3]) do
		Kit.box(m, "Slat" .. n, c - SLAT_W / 2, i[2], z, c + SLAT_W / 2, i[4], z + D.RAFT_SLAT_D, P.Oak, { decor = true })
	end
	local dz = z + D.RAFT_SLAT_D
	Kit.box(m, "GlowDiffuser", i[1], i[2], dz, i[3], i[4], dz + D.DIFFUSER_T, P.Glow, { decor = true })
	Kit.box(m, "TopPanel", i[1], i[2], top - D.TOP_PANEL_T, i[3], i[4], top, P.Oak)
	local hi, hh = D.HANGER_INSET, D.HANGER / 2
	for _, c in { { x0 + hi, y0 + hi }, { x1 - hi, y0 + hi }, { x0 + hi, y1 - hi }, { x1 - hi, y1 - hi } } do
		Kit.box(m, "Hanger", c[1] - hh, c[2] - hh, top, c[1] + hh, c[2] + hh, zHang, P.Grate, { decor = true })
	end
	return flush(folder)
end

-- The raft's hidden lights: a downlight carrier under the glow diffuser and an uplight
-- carrier on the top panel, each carrierT thick over the raft's inner rect.
function Raft.raftLights(folder, name, rect, z, carrierT)
	local m, flush = Kit.chunk(name)
	local i = inner(rect)
	local dz, top = z + D.RAFT_SLAT_D, z + Plan.RAFT_T
	local down = Kit.box(m, "RaftDownlight", i[1], i[2], dz - carrierT, i[3], i[4], dz, P.Invisible, { decor = true })
	Kit.light(down, "SurfaceLight", {
		Face = Enum.NormalId.Bottom, Brightness = D.RAFT_DOWN_BRIGHTNESS, Range = D.RAFT_DOWN_RANGE,
	})
	local up = Kit.box(m, "RaftUplight", i[1], i[2], top, i[3], i[4], top + carrierT, P.Invisible, { decor = true })
	Kit.light(up, "SurfaceLight", {
		Face = Enum.NormalId.Top, Brightness = D.RAFT_UP_BRIGHTNESS, Range = D.RAFT_UP_RANGE, Shadows = false,
	})
	return flush(folder)
end

-- Oak-slat soffit hanging SLAT_DEPTH under zSoffit over rect, slats between its x edges.
function Raft.soffit(folder, name, rect, zSoffit)
	local m, flush = Kit.chunk(name)
	for _, c in slatCentres(rect[1], rect[1], rect[3]) do
		Kit.box(m, "Slat", c - SLAT_W / 2, rect[2], zSoffit - Plan.SLAT_DEPTH, c + SLAT_W / 2, rect[4], zSoffit,
			P.Oak, { decor = true })
	end
	return flush(folder)
end

-- Soffit light lines: on every second paving joint from rect's west edge, moved half a
-- slat pitch into the gap between slats. Each line is a glow strip against the soffit
-- and a carrierT-thick carrier at the slats' underside lighting downward.
function Raft.soffitLights(folder, name, rect, zSoffit, carrierT)
	local m, flush = Kit.chunk(name)
	local w = D.GLOW_W / 2
	local zLow = zSoffit - Plan.SLAT_DEPTH
	local x = rect[1] + Plan.PAVING + Plan.SLAT_PITCH / 2
	while x < rect[3] do
		Kit.box(m, "Glow_" .. x, x - w, rect[2], zSoffit - D.DIFFUSER_T, x + w, rect[4], zSoffit, P.Glow, { decor = true })
		local carrier = Kit.box(m, "LightCarrier_" .. x, x - w, rect[2], zLow, x + w, rect[4], zLow + carrierT,
			P.Invisible, { decor = true })
		Kit.light(carrier, "SurfaceLight", {
			Face = Enum.NormalId.Bottom, Brightness = D.SOFFIT_BRIGHTNESS, Range = D.SOFFIT_RANGE,
		})
		x += 2 * Plan.PAVING
	end
	return flush(folder)
end

return Raft
