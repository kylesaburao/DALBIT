--!strict
-- A03 domestic lift. Build into Residence.Lifts beside Core. The two
-- landings and the enclosure stay in construction space. LiftBanks owns
-- the independent car, call stations and displays when both stops exist.
local N = require("./ResidenceNative")
local Core = require("./ResidenceCore")
local Kit, L, S, P = N.Kit, N.Plan, N.MetresPerStud, N.P
local BANK = Kit.Lifts.Domestic
local R = L.Domestic
local SKIN = Kit.Detail.LEAF_T * S
local Lifts = {}

-- Lay the cladding inside the reserved box. A charcoal liner behind each
-- oak panel closes the joints without intruding on the cab clearance.
local function enclosure(shell: Instance, face: number, pit: number, top: number)
	local liner = SKIN / 2
	local gap = Kit.Detail.SEAM_W * S / 2
	local back = R.u0 + liner
	local inset = SKIN - liner / 2
	local function point(u: number, v: number): { number }
		local x, y = N.xyz(u, v, 0)
		return { x, y }
	end
	local path = {
		point(face, R.v0 + inset),
		point(R.u0 + inset, R.v0 + inset),
		point(R.u0 + inset, R.v1 - inset),
		point(face, R.v1 - inset),
	}
	local _, _, lowZ = N.xyz(0, 0, pit)
	local _, _, highZ = N.xyz(0, 0, top)
	Kit.run(shell, "Liner", path, { across = liner / S, z0 = lowZ, z1 = highZ }, P.Charcoal)
	local function panels(low: number, high: number, board: (number, number) -> ())
		local count = math.ceil((high - low) / L.Core.stripPitch)
		local step = (high - low) / count
		for i = 1, count do
			board(low + (i - 1) * step + gap / 2, low + i * step - gap / 2)
		end
	end
	panels(R.v0, R.v1, function(v0, v1)
		N.box(shell, "RearOak", R.u0, v0, 0, back, v1, top, P.Oak)
	end)
	for _, side in { -1, 1 } do
		local outer = if side < 0 then R.v0 else R.v1
		local inner = outer - side * liner
		panels(back, face, function(u0, u1)
			N.box(shell, "SideOak", u0, outer, 0, u1, inner, top, P.Oak)
		end)
	end
	N.box(shell, "ShaftCap", R.u0, R.v0, top, R.u1, R.v1, L.DomesticTop, P.Fin)
end

local function landing(parent: Instance, key: string, h: number, high: number, face: number)
	local lobby, flush = Kit.chunk(key)
	local shell = N.model(lobby, "Portal")
	local door = BANK.doors
	local mid = (R.v0 + R.v1) / 2
	local half = door.door * S / 2
	local lo, hi = mid - half, mid + half
	local head = h + door.height * S
	local foot = h - (L.Arrival - L.Ring.bottom)
	local jamb = "Jamb"
	N.box(shell, jamb, face, R.v0, foot, R.u1, lo, head, P.BlackStone)
	N.box(shell, jamb, face, hi, foot, R.u1, R.v1, head, P.BlackStone)
	N.box(shell, "Sill", face, lo, foot, R.u1, hi, h, P.Brass)
	N.box(shell, "Head", face, R.v0, head, R.u1, R.v1, high, P.Fin)
	-- The house front's +X runs along +V here, so its negative look
	-- direction faces east onto the hall and balcony.
	Core.front(shell, lobby, N.cf(R.u1, mid, h, 90), -1, door.door)
	Kit.structural(shell)
	flush(parent)
end

function Lifts.build(parent: Instance)
	local shell, flush = Kit.chunk("DomesticShaft")
	local face = R.u1 - BANK.doors.wall * S
	local top = L.DomesticTop - SKIN
	local slab = L.Arrival - L.Ring.bottom
	enclosure(shell, face, L.SlabBottom + slab, top)
	Kit.structural(shell)
	flush(parent)
	for key, floor in BANK.floors do
		local h = (floor.z + Kit.Y0 - L.GroundY) * S
		landing(parent, key, h, if key == BANK.home then top else L.Ring.bottom, face)
	end
end

return table.freeze(Lifts)
