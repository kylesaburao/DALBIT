--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_form.luau kit studio/build/Build/Facade.luau studio/build/Build/Common.luau studio/build/Build/DataCentreNative.luau studio/build/Build/ResidenceNative.luau studio/build/Build/Residence93Form.luau
-- Exercise the actual Edit constructors against a separate simulated CSG service.
local kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc, formSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local Kit, N = require("./residence_fixture").load(kitSrc, facadeSrc, commonSrc, upperSrc, nativeSrc)
local F, ops, server = require("./residence_form_fixture").load(formSrc, N)
local root = Mock.new("Folder")
local p, scale = N.P, N.MetresPerStud
local tol = Kit.Detail.JOINT_TOL
local function near(a: number, b: number)
	assert(math.abs(a - b) < tol, `{a} expected {b}`)
end
local function size(part: BasePart, w: number, h: number, d: number)
	local s = part.Size * scale
	near(s.X, w)
	near(s.Y, h)
	near(s.Z, d)
end
-- A long island on a diagonal, then the same profile on a vertical face.
local w, d, r, yaw = 7.64, 1.17, 0.44, -22.5
local island = F.rounded(root, "Island", 41, 17.7, w, d, 0.83, 0.93, yaw, r, p.Stone)
assert(
	island:IsA("UnionOperation") and island.UsePartColor and island.Anchored and island.CanCollide,
	"anchored solid stone"
)
size(island, w, 0.1, d)
local cf = N.cf(41, 17.7, 0.88, yaw)
near((island.Position - cf.Position).Magnitude, 0)
near((island.CFrame.RightVector - cf.RightVector).Magnitude, 0)
local cut = ops[1]
assert(not cut.subtract and #cut.others == 5, "two ribs and four corners")
local shrink = w / cut.output.Size.X
near(cut.stock.Size.X * shrink, w - 2 * r)
near(cut.stock.Size.Z * shrink, d)
near(cut.others[1].Size.X * shrink, w)
near(cut.others[1].Size.Z * shrink, d - 2 * r)
local corners: { [string]: boolean } = {}
for index = 2, #cut.others do
	local turn = cut.others[index]
	assert(turn:IsA("Part") and tostring(turn.Shape) == "Enum.PartType.Cylinder", "round corner stock")
	near(turn.CFrame.RightVector.Y, 1)
	near(turn.Size.Y * shrink, 2 * r)
	near(math.abs(turn.Position.X) * shrink, w / 2 - r)
	near(math.abs(turn.Position.Z) * shrink, d / 2 - r)
	corners[`{math.sign(turn.Position.X)}/{math.sign(turn.Position.Z)}`] = true
end
local count = 0
for _ in corners do
	count += 1
end
assert(count == 4, "distinct fillets")
local types = Mock.load("return CFrame", "types", {})
local turned = cf * types.Angles(math.pi / 2, 0, 0)
local repeatPart = F.place(root, "Repeat", turned, w, d, 0.025, r, p.Walnut, { decor = true })
assert(#ops == 1 and repeatPart ~= island and repeatPart.CFrame == turned, "mould reuse")
assert(
	not repeatPart.CanTouch and not repeatPart.CanCollide and repeatPart.Color == p.Walnut[2],
	"non-colliding walnut face"
)
assert(island.Color == p.Stone[2] and island.CanTouch, "mould isolation")
size(repeatPart, w, 0.025, d)
local capsule = F.rounded(root, "Capsule", 0, 0, 1, 2, 0, 1, 33, 0.5, p.Brass)
assert(#ops[2].others == 2 and capsule:IsA("UnionOperation"), "single web and two ends")
size(capsule, 1, 1, 2)
local round = F.rounded(root, "Round", 0, 0, 1, 1, 0, 0.5, 0, 0.5, p.Oak)
assert(round:IsA("Part") and tostring(round.Shape) == "Enum.PartType.Cylinder", "native circular slab")
size(round, 0.5, 1, 1)
near(round.CFrame.RightVector.Y, 1)
local rim = F.rim(root, "Trim", 0, 0, 1, 2, 0, 0.012, 45, 0.2, 0.02, p.Brass)
assert(rim:IsA("UnionOperation") and not rim.CanCollide and not rim.CanTouch, "through cut collision")
assert(ops[4].stock == ops[3].output and ops[4].subtract and #ops[4].others == 6, "inner profile subtracted")
for _, cutter in ops[4].others do
	assert(cutter.Position.Y == 0 and cutter.Size.Magnitude > ops[4].stock.Size.Y, "cutter spans both faces")
end
local cup = F.bowl(root, "Cup", 0, 0, 0.112, 0.112, 0, 0.13, 0, 0.056, 0.006, p.Celadon)
assert(#ops == 5 and ops[5].subtract and #ops[5].others == 1, "circular bore")
local outside, inside = ops[5].stock, ops[5].others[1]
near((outside.Size.Y - inside.Size.Y) / outside.Size.Y * 0.112, 2 * 0.006)
near((inside.Position.Y - inside.Size.X / 2 + outside.Size.X / 2) / outside.Size.X * 0.13, 0.006)
assert(inside.Position.Y + inside.Size.X / 2 > outside.Size.X / 2, "open vessel")
size(cup, 0.13, 0.112, 0.112)
near(cup.CFrame.RightVector.Y, 1)
F.clear()
assert(#root:GetChildren() == 6 and island.Parent == root, "cleared moulds leave parts")
local bx = Mock.new("Folder")
local block = N.boxAt(bx, "Stock", 1, 2, 3, 1, 1, 1, 0, p.Brass)
local bore = N.cylinder(bx, "Tool", 1, 2, 0, 4, 0.2, p.Fin)
local eye = F.combine(root, "Eye", { block }, { bore }, p.Brass, { decor = true })
assert(#bx:GetChildren() == 0 and eye:IsA("UnionOperation") and eye.CFrame == block.CFrame, "compound consumes stock")
local function fail()
	return F.rounded(root, "Fail", 0, 0, w, d, 0, 1, yaw, r, p.Stone)
end
local attempts = 0
local function broken()
	attempts += 1
	error("deliberate test failure")
end
rawset(server, "UnionAsync", broken)
local ok, reason = pcall(fail)
assert(not ok and tostring(reason):find("deliberate test failure") and attempts > 1, "bounded retry reports error")
assert(#root:GetChildren() == 7, "no fallback or leaked stock")
print(
	"PASS residence93_form: continuous shoulders, capsule, cylinder, tilted reuse, through rim, cup floor, compound and failure"
)
