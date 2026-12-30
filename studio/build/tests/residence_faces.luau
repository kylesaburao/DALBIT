--!strict
-- luau studio/build/tests/residence_faces.luau
local Faces = require("../Build/ResidenceArtFaces")

local function study(index: number)
	local jaw: Faces.Profile? = nil
	local eyes, smiles, pieces = 0, 0, 0
	local eyeHeight, breadth = 0, 0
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
				eyeHeight += 2 * r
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
				for _, row in rows do
					breadth = math.max(breadth, row[3] - row[2])
				end
			elseif tone == Faces.iris and z > Faces.facePlate then
				eyes += 1
				eyeHeight += rows[#rows][1] - rows[1][1]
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
	local top = face[#face]
	if leftRim then
		local temple = face[#face - 1]
		assert(top[1] == Faces.fringe and top[2] == -Faces.temple and top[3] == Faces.temple, "upper edge")
		assert(top[2] == temple[2] and top[3] == temple[3], "parallel edges")
	end
	local offset = (chin[2] + chin[3]) / 2
	print(index, pieces, "parts", low, high, "layers", smallest, "m minimum")
	return {
		eyeHeight = eyeHeight,
		breadth = breadth,
		frame = leftRim,
		offset = offset,
		chin = chin[1],
		width = chin[3] - chin[2],
		eyes = eyes,
		smiles = smiles,
	}
end

local frontal, turned, profile, laughing = study(1), study(2), study(3), study(4)
assert(frontal.offset == 0 and frontal.eyes == 2 and frontal.frame, "direct gaze")
assert(profile.offset < 0 and profile.eyes == 1 and not profile.frame, "side gaze")
assert(profile.chin > frontal.chin and turned.chin > laughing.chin, "raised and lowered chins")
assert(turned.offset > 0 and turned.width < frontal.width and turned.eyes == 2 and not turned.frame, "three quarters")
assert(
	laughing.offset < 0 and laughing.offset > profile.offset and laughing.eyes == 2 and laughing.smiles == 1,
	"smile"
)
assert(laughing.eyeHeight < turned.eyeHeight and laughing.breadth < frontal.breadth, "proportions")
assert(frontal.smiles + profile.smiles + turned.smiles == 0, "only one open smile")
print("PASS residence faces, four individual silhouettes and expressions")
