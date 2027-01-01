--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_pickup.luau studio/build/Build/Residence93PickupCut.luau studio/build/Build/Residence93.luau
-- Independent fixture of the saved Edit inventory, including unstamped
-- decorations, self-targets, a fixed turntable and an unrelated journal.
local cutSrc, buildSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local N = require("../Build/Residence93Names")
local R = Mock.load(buildSrc, "Residence93", { Residence93Names = N })
local root = Mock.new("Folder")
root.Parent = Mock.workspace
local service = Mock.new("RunService")
service.Parent = Mock.game
service.IsStudio = function()
	return true
end
local running = false
service.IsRunning = function()
	return running
end
local cut = Mock.load(cutSrc, "Residence93PickupCut", {
	Residence93 = R,
	Residence93Names = N,
	Residence93FitoutSurvey = {
		target = function(node: Instance)
			assert(node == root, "wrong residence")
		end,
	},
})

local function part()
	local p = Mock.new("Part")
	p.Parent = root
	return p
end
local T, A = N.Tag, N.Attr
local stamps: { [BasePart]: string } = {}
for action, n in { Glass = 6, Mic = 2, Mix = 2, Sleeve = 16, Wagashi = 11 } :: { [string]: number } do
	for i = 1, n do
		local button = part()
		local device = if (action == "Glass" and i <= 5) or (action == "Mix" and i == 1) then button else part()
		R.device(button, device, action, N.Room.Bar)
		stamps[button], stamps[device] = action, action
	end
end
local body = part()
for _ = 1, 420 do
	R.link(body, "ResidencePropPart", part())
end
local play, spindle = part(), part()
R.device(play, spindle, N.Device.Vinyl, N.Room.Listening)
for _ = 2, 539 do
	part():AddTag(T.Button)
end
for _ = 2, 41 do
	part():AddTag(T.Device)
end
for _ = 2, 604 do
	R.link(part(), N.Ref.Partner, part())
end

local original: { [ObjectValue]: { parent: Instance, target: Instance } } = {}
for _, ref in root:GetDescendants() do
	if ref:IsA("ObjectValue") then
		original[ref] = { parent = ref.Parent, target = ref.Value }
	end
end
local function storage()
	local folder = Mock.new("Folder")
	folder.Parent = Mock.ServerStorage
	return folder
end
local other, backup = storage(), storage()
local keep = R.link(other, "Prior", root)
running = true
assert(not pcall(cut.apply, root, backup), "reject Play")
running = false
assert(not pcall(cut.apply, root, other) and keep.Parent == other, "reject occupied journal")
local fixed = play:FindFirstChild(N.Ref.Target)
fixed.Value = body
assert(not pcall(cut.apply, root, backup) and #backup:GetChildren() == 0, "reject shared endpoint before mutation")
fixed.Value = spindle

local before = cut.inspect(root)
local after = cut.apply(root, backup)
assert(after.parts == 0 and after.targets == 0 and after.details == 0, "all pickup metadata removed")
for p in stamps do
	assert(p.Parent == root and #p:GetTags() == 0 and next(p:GetAttributes()) == nil, "decorative body intact")
end
assert(fixed.Parent == play and fixed.Value == spindle and spindle:HasTag(T.Device) and play:HasTag(T.Button), "vinyl")
assert(not pcall(cut.apply, root, storage()), "duplicate cut")
assert(not pcall(cut.restore, root, other), "wrong journal")
local restored = cut.restore(root, backup)
assert(restored.parts == before.parts and restored.details == before.details, "restored metadata")
for ref, initial in original do
	assert(ref.Parent == initial.parent and ref.Value == initial.target, "reference identity and destination")
end
for p, action in stamps do
	assert(p:GetAttribute(A.Kind) == action and p:GetAttribute(A.Room) == N.Room.Bar, "stamp identity")
end
assert(not pcall(cut.restore, root, backup) and keep.Parent == other, "restore once, preserve older journal")
print("PASS residence93 pickup cut, rollback, isolation and reference identity")
