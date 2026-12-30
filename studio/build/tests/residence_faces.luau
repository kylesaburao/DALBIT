--!strict
-- luau studio/build/tests/residence_faces.luau
local Faces = require("../Build/ResidenceArtFaces")

local function study(index: number)
	local jaw: Faces.Profile? = nil
	local eyes, smiles, pieces = 0, 0, 0
	local leftRim, rightRim = false, false
	local throat: Faces.Profile? = nil
	local low, high, smallest = math.huge, -math.huge, math.huge
	local function cut(z: number, w: number, h: number)
		assert(w > 0 and h > 0, `empty inlay in portrait {index}`)
		low, high, smallest = math.min(low, z), math.max(high, z), math.min(smallest, w, h)
		pieces += 1
	end
	Faces.draw(index, {
		disc = function(z, _, _, r, tone)
			cut(z, r * 2, r * 2)
			if tone == Faces.iris then
				eyes += 1
			end
		end,
		line = function(z, x, y, a, b, w, tone)
			if tone == Faces.rim then
				leftRim = leftRim or math.max(x, a) < 0
				rightRim = rightRim or math.min(x, a) > 0
			end
			cut(z, math.sqrt((x - a) ^ 2 + (y - b) ^ 2), w)
		end,
		sheet = function(z, rows, tone)
			if z == Faces.neckPlate then
				assert(throat == nil and tone == Faces.enamel, "neck plate")
				throat = rows
			elseif z == Faces.facePlate then
				assert(jaw == nil, "duplicate jaw")
				jaw = rows
			elseif tone == Faces.enamel and z > Faces.facePlate then
				smiles += 1
			end
			for j = 2, #rows do
				local a, b = rows[j - 1], rows[j]
				local core = math.min(a[3], b[3]) - math.max(a[2], b[2])
				assert(core >= 0, `disconnected sheet in portrait {index}`)
				for _, width in { core, math.abs(a[2] - b[2]), math.abs(a[3] - b[3]) } do
					if width > 0 then
						cut(z, width, b[1] - a[1])
					end
				end
			end
		end,
	})
	local face = assert(jaw, "missing jaw")
	local chin = face[1]
	local neck = assert(throat, "throat")
	assert(neck[1][1] < chin[1] and neck[#neck][1] > chin[1], "support")
	assert(leftRim == rightRim, "frame")
	local offset = (chin[2] + chin[3]) / 2
	print(index, pieces, "parts", low, high, "layers", smallest, "m minimum")
	return { frame = leftRim, offset = offset, chin = chin[1], width = chin[3] - chin[2], eyes = eyes, smiles = smiles }
end

local frontal, profile, turned, laughing = study(1), study(2), study(3), study(4)
assert(frontal.offset == 0 and frontal.eyes == 2 and frontal.frame, "direct gaze")
assert(profile.offset > laughing.offset and profile.eyes == 1, "single eye in right profile")
assert(profile.chin > frontal.chin and turned.chin < laughing.chin, "raised and lowered chins")
assert(
	turned.offset < 0 and turned.width < frontal.width and turned.eyes == 2 and not turned.frame,
	"narrow jaw and side gaze"
)
assert(laughing.offset > 0 and laughing.eyes == 0 and laughing.smiles == 1, "right turn, closed eyes and open smile")
assert(frontal.smiles + profile.smiles + turned.smiles == 0, "only one open smile")
print("PASS residence faces, four individual silhouettes and expressions")
