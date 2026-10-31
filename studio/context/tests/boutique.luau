-- Offline build of the MOONLIGHT boutique's interior (Shops.build's boutique, 6c-design decision 27) on
-- build_mock_test's mock of the Roblox API, with the real Kit and DistrictPlan: the interior volume Shophouse's
-- marketFront gives Shops.build for a sunken market unit, then checks on the anchors and prompts the runtime fills
-- (Kit.Profile.Display) and studio/gates/joints.luau (joints and coplanar faces) on the shop. Context is a stand-in
-- with no finishes (the boutique's are all Kit's). Run from the repo root:
--     python3 studio/context/tests/boutique.py
-- The driver bundles build_mock_test's sources with this chunk; its arguments are the mock's context table and a chunk
-- returning { Shops, DistrictPlan, joints } sources. Prints one line per check, the counts and the gate's report, and
-- errors when a check or the gate fails.
local ctx, SRC = ...
local env, methods, requireModule, kit = ctx.env, ctx.methods, ctx.requireModule, ctx.kit
local srcs = assert(loadstring(SRC))()
local game = env.game
local tags = {}
local CollectionService = { AddTag = function(_, inst, tag)
	inst.__tags[tag] = true
	tags[tag] = tags[tag] or {}
	table.insert(tags[tag], inst)
end }
local services = { GetService = function(_, name)
	if name == "CollectionService" then
		return CollectionService
	end
	return methods.GetService(game, name)
end }
local DP = assert(loadstring(srcs.DistrictPlan, "DistrictPlan"))()
local BuildRoot, Context, DistrictPlan = {}, {}, {}
local stand = { [BuildRoot] = kit, [Context] = { Finish = {} }, [DistrictPlan] = DP }
local shopsChunk = assert(loadstring(srcs.Shops, "Shops"))
setfenv(shopsChunk, setmetatable({
	script = { Parent = { BuildRoot = BuildRoot, Context = Context, DistrictPlan = DistrictPlan } },
	game = services,
	require = function(m)
		return stand[m] or requireModule(m)
	end,
}, { __index = env }))
local Shops = shopsChunk()
local Kit = requireModule(kit.Kit)
local X = Kit.Profile.Display

local passed, failed = 0, {}
local function check(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- the boutique's record and its interior volume, as Shophouse's marketFront makes them
local s
for _, q in DP.SHOPS do
	if q.kind == "boutique" then
		s = q
	end
end
assert(s, "boutique: no SHOPS record")
local B, GD = DP.DETAIL_BUILDINGS, DP.GROUND
local D = Kit.Detail
local horizontal = s.front == "N" or s.front == "S"
local W = horizontal and s.rect[3] - s.rect[1] or s.rect[4] - s.rect[2]
local Dd = horizontal and s.rect[4] - s.rect[2] or s.rect[3] - s.rect[1]
local wall = GD.D.market.unit_wall
local inner = {
	a0 = wall, a1 = W - wall, d0 = B.reveal + D.GLASS_T / 2 + D.MULLION_D / 2, d1 = Dd - GD.D.market.wall,
	z0 = DP.SUNKEN.z, z1 = GD.unit_ceiling_z, door = { W / 2 - B.door_w, W / 2 + B.door_w }, zd = GD.unit_ceiling_z,
}
local folder = methods.Instance_new and methods.Instance_new("Folder") or env.Instance.new("Folder")
folder.Name = "Boutique"
folder.Parent = env.workspace
local model = env.Instance.new("Model")
model.Name = "Shop_boutique"
model.Parent = folder
local ok, err = xpcall(Shops.build, debug.traceback, model, s, inner)
check("Shops.build builds the boutique", function()
	assert(ok, err)
end)

local parts, lights = 0, 0
for _, d in methods.GetDescendants(folder) do
	if ctx.BASEPART[d.ClassName] then
		parts += 1
	elseif d.ClassName == "SurfaceLight" or d.ClassName == "SpotLight" or d.ClassName == "PointLight" then
		lights += 1
	end
end
print(string.format("boutique: %d parts, %d lights", parts, lights))

local Q = DP.DETAIL_SHOPS.kinds.boutique
local wall_n, flair_n = #Q.wall_slots, #Q.table_slots
check("an anchor per place: every wall vitrine's levels and every flair group's row", function()
	local per = {}
	for _, a in tags[X.AnchorTag] or {} do
		assert(a.ClassName == "Attachment", "an anchor is not an Attachment")
		assert(ctx.BASEPART[a.Parent.ClassName], "an anchor is not on a part")
		assert(a:GetAttribute(X.DisplayAttribute) == X.Places.Boutique, "an anchor's Display")
		local slot = a:GetAttribute(X.SlotAttribute)
		per[slot] = per[slot] or {}
		table.insert(per[slot], a:GetAttribute(X.IndexAttribute))
	end
	for _, slot in Q.wall_slots do
		assert(per[slot] and #per[slot] == Q.case.shelves * Q.case.per_shelf, "anchors for " .. slot)
	end
	for _, slot in Q.table_slots do
		assert(per[slot] and #per[slot] == Q.table.group, "anchors for " .. slot)
	end
	for slot, idx in per do
		table.sort(idx)
		for i, v in idx do
			assert(v == i, slot .. "'s indices run 1 .. n")
		end
	end
end)
check("an anchor stands upright, looking out level, with room for its item", function()
	for _, a in tags[X.AnchorTag] or {} do
		local cf = a.WorldCFrame
		assert(math.abs(cf.UpVector.Y - 1) < 1e-6, "an anchor's UpVector is not up")
		assert(math.abs(cf.LookVector.Y) < 1e-6, "an anchor's LookVector is not level")
		local room = a:GetAttribute(X.RoomAttribute)
		assert(room and room.X > 0 and room.Y > 0 and room.Z > 0, "an anchor's Room")
	end
end)
check("a SHOP prompt per vitrine and per flair group, each with its slot", function()
	local seen = {}
	for _, p in tags[X.PromptTag] or {} do
		assert(p.ClassName == "ProximityPrompt", "a prompt is not a ProximityPrompt")
		assert(p.ActionText == X.PromptText, "a prompt's ActionText")
		seen[p:GetAttribute(X.SlotAttribute)] = true
	end
	for _, slot in Q.wall_slots do
		assert(seen[slot], "no prompt for " .. slot)
	end
	for _, slot in Q.table_slots do
		assert(seen[slot], "no prompt for " .. slot)
	end
	assert(#(tags[X.PromptTag] or {}) == wall_n + flair_n, "one prompt each")
end)

-- the joints and coplanar gate on the shop
local gate = assert(loadstring(srcs.joints, "joints"))
setfenv(gate, setmetatable({ require = requireModule, _G = { gateRoots = { folder } } }, { __index = env }))
local report = gate()
print(report)
check("joints gate on the boutique", function()
	assert(string.find(report, "PASS", 1, true) and not string.find(report, "FAIL", 1, true), "the gate failed")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("boutique checks failed: " .. table.concat(failed, "; "))
end
