-- Offline build of the MOONLIGHT boutique's interior (Shops.build's boutique, 6c-design decision 27) on
-- build_mock_test's mock of the Roblox API (the mock builds no Building: the driver sets EXTRA.build = false), with the
-- real Kit and DistrictPlan: the interior volume Shophouse's
-- marketFront gives Shops.build for a sunken market unit, then checks on the anchors and prompts the runtime fills
-- (Kit.Profile.Display) and studio/gates/joints.luau (joints and coplanar faces) on the shop. Context is a stand-in
-- with no finishes (the boutique's are all Kit's). Run from the repo root:
--     tools/rs/bin/mockrun boutique
-- The driver bundles build_mock_test's sources with this chunk; its arguments are the mock's context table and a chunk
-- returning { Shops, DistrictPlan, joints, DisplayRules } sources, with a Siblings table of the
-- other modules Shops is split into when the driver has any (luaubundle's boutique::SHOPS_MODULES). Prints one line per check, the counts and the gate's report, and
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
-- the sibling modules of Shops (srcs.Siblings, by name): each is a field of the chunks' script.Parent, and requiring
-- it loads its source once, through the environment Shops itself runs in
local parent = { BuildRoot = BuildRoot, Context = Context, DistrictPlan = DistrictPlan }
local siblingLoaders, siblings = {}, {}
local chunkEnv
local function loadModule(name: string, source: string)
	local chunk = assert(loadstring(source, name))
	setfenv(chunk, chunkEnv)
	return chunk
end
for name, source in srcs.Siblings or {} do
	local token = {}
	parent[name] = token
	siblingLoaders[token] = function()
		if siblings[name] == nil then
			siblings[name] = loadModule(name, source)()
		end
		return siblings[name]
	end
end
chunkEnv = setmetatable({
	script = { Parent = parent },
	game = services,
	require = function(m)
		local loader = siblingLoaders[m]
		if loader then
			return loader()
		end
		return stand[m] or requireModule(m)
	end,
}, { __index = env })
local Shops = loadModule("Shops", srcs.Shops)()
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

-- the fascia's lit sign, as Shophouse's marketFront builds it on the unit (Shops.fascia)
local Qf = DP.DETAIL_SHOPS.kinds.boutique.fascia
local okF, errF = xpcall(Shops.fascia, debug.traceback, model, s, wall + B.sign.inset, W - wall - B.sign.inset,
	GD.unit_ceiling_z - Qf.drop, -Qf.top, B.shops.boutique)
check("Shops.fascia builds the lit fascia sign", function()
	assert(okF, errF)
end)

local parts, lights, shadowed, byName = 0, 0, 0, {}
for _, d in methods.GetDescendants(folder) do
	if ctx.BASEPART[d.ClassName] then
		parts += 1
	elseif d.ClassName == "SurfaceLight" or d.ClassName == "SpotLight" or d.ClassName == "PointLight" then
		lights += 1
		shadowed += d.Shadows and 1 or 0
		byName[d.Name] = (byName[d.Name] or 0) + 1
	end
end
local names = {}
for n, k in byName do
	table.insert(names, n .. " " .. k)
end
table.sort(names)
print(string.format("boutique: %d parts, %d lights (%d shadowed): %s", parts, lights, shadowed,
	table.concat(names, ", ")))

local Q = DP.DETAIL_SHOPS.kinds.boutique
local wall_n, flair_n = #Q.wall_slots, #Q.table_slots
local DisplayRules = assert(loadstring(srcs.DisplayRules, "DisplayRules"))()
local Catalogue = requireModule(kit.Catalogue)
check("an anchor per sold item and per spare: every slot's place holds its sold items and its spares", function()
	local per = {}
	for _, a in tags[X.AnchorTag] or {} do
		assert(a.ClassName == "Attachment", "an anchor is not an Attachment")
		assert(ctx.BASEPART[a.Parent.ClassName], "an anchor is not on a part")
		assert(a:GetAttribute(X.DisplayAttribute) == X.Places.Boutique, "an anchor's Display")
		local slot = a:GetAttribute(X.SlotAttribute)
		per[slot] = per[slot] or {}
		table.insert(per[slot], a:GetAttribute(X.IndexAttribute))
	end
	for _, list in { Q.wall_slots, Q.table_slots } do
		for _, slot in list do
			local sold = #DisplayRules.slotItems(slot, Catalogue)
			local room = Q.items[slot]
			assert(room ~= nil and room >= sold, string.format("%s: the plan's room %s is under the catalogue's %d sold "
				.. "items (enlarge DistrictPlan's room)", slot, tostring(room), sold))
			assert(per[slot] and #per[slot] == room, string.format("%s: %d anchors for a room of %d", slot,
				per[slot] and #per[slot] or 0, room))
			-- a later month's items fill the spare anchors one each, up to the slot's room
			local grown = table.clone(Catalogue.List)
			for k = 1, room - sold do
				table.insert(grown, { id = slot .. "_later" .. k, slot = slot, price = 1 })
			end
			local fit = #DisplayRules.slotItems(slot, { List = grown })
			assert(fit == room and fit <= #per[slot], slot .. ": a room's worth of sold items does not fit its anchors")
		end
	end
	for slot, idx in per do
		table.sort(idx)
		for i, v in idx do
			assert(v == i, slot .. "'s indices run 1 .. n")
		end
	end
end)
check("every wall vitrine's head under the wordmark where it stands below it, and under the cove", function()
	local mark, ledge
	local lids = {}
	for _, d in methods.GetDescendants(folder) do
		if d.Name == "Wordmark" then
			mark = d
		elseif d.Name == "CoveLedge" then
			ledge = d
		elseif d.Name == "VitrineLid" then
			table.insert(lids, d)
		end
	end
	assert(mark and ledge and #lids == wall_n, "the wordmark, the cove and a lid per vitrine")
	local function span(p)
		local c, s = p.CFrame.Position, p.Size
		return c.X - s.X / 2, c.X + s.X / 2, c.Z - s.Z / 2, c.Z + s.Z / 2, c.Y - s.Y / 2, c.Y + s.Y / 2
	end
	local mx0, mx1, mz0, mz1, my0 = span(mark)
	local _, _, _, _, ly0 = span(ledge)
	for _, l in lids do
		local x0, x1, z0, z1, _, y1 = span(l)
		assert(y1 < ly0, "a vitrine reaches the cove")
		if x0 < mx1 + Q.margin and mx0 - Q.margin < x1 and z0 < mz1 + Q.margin and mz0 - Q.margin < z1 then
			assert(y1 < my0, "a vitrine under the wordmark reaches it")
		end
	end
end)
check("the downlights clear of the ceiling services and the cove", function()
	local lights, others = {}, {}
	local SERVICE = { Sprinkler = true, SprinklerHead = true, Detector = true, SpeakerPlate = true, SpeakerGrille = true,
		DiffuserPlate = true, DiffuserFace = true, DiffuserCore = true, CoveLedge = true, CoveLip = true, CoveField = true }
	for _, d in methods.GetDescendants(folder) do
		if d.Name == "DownlightRing" or d.Name == "DownlightGlow" then
			table.insert(lights, d)
		elseif SERVICE[d.Name] or string.find(d.Name, "^Sprinkler") then
			table.insert(others, d)
		end
	end
	assert(#lights > 0 and #others > 0, "downlights and services")
	local function hits(p, q)
		local a, b = p.CFrame.Position, q.CFrame.Position
		local sa, sb = p.Size / 2, q.Size / 2
		return math.abs(a.X - b.X) < sa.X + sb.X and math.abs(a.Z - b.Z) < sa.Z + sb.Z
			and math.abs(a.Y - b.Y) < sa.Y + sb.Y
	end
	for _, l in lights do
		for _, o in others do
			assert(not hits(l, o), "a downlight meets the " .. o.Name)
		end
	end
end)
-- Roblox's TextScaled stops at this many px: a line's text box taller than it wastes its height
local TEXT_CAP = 100
-- a UDim2.fromOffset's px, as the mock keeps its arguments
local function px(u)
	return u[1], u[2]
end
check("the signs' lines: every text inside its row's pad, the rows inside the margin and a gap apart, under the cap", function()
	local SP = X.Sign
	local seen = 0
	for _, g in methods.GetDescendants(folder) do
		if g.ClassName == "SurfaceGui" and (g.Parent.Name == "SignLight" or g.Parent.Name == "Wordmark") then
			seen += 1
			local size = g.Parent.Size
			local fw = (g.Face == Enum.NormalId.Left or g.Face == Enum.NormalId.Right) and size.Z or size.X
			local W, H = fw * g.PixelsPerStud, size.Y * g.PixelsPerStud
			local rows = {}
			for _, row in methods.GetChildren(g) do
				local x, y = px(row.Position)
				local w, h = px(row.Size)
				assert(x >= SP.margin - 1e-6 and y >= SP.margin - 1e-6 and x + w <= W - SP.margin + 1e-6
					and y + h <= H - SP.margin + 1e-6, "a row outside the margin")
				local label = methods.GetChildren(row)[1]
				local lx, ly = px(label.Position)
				local lw, lh = px(label.Size)
				assert(lx >= SP.pad - 1e-6 and ly >= SP.pad - 1e-6 and lx + lw <= w - SP.pad + 1e-6
					and ly + lh <= h - SP.pad + 1e-6 and lh > 0, "a text outside its row's pad")
				assert(lh <= TEXT_CAP, string.format("%s: a line %.0f px tall, over the text cap", g.Parent.Name, lh))
				table.insert(rows, { y, y + h })
			end
			table.sort(rows, function(a, b)
				return a[1] < b[1]
			end)
			assert(#rows == 2, "two lines")
			for i = 2, #rows do
				assert(rows[i][1] - rows[i - 1][2] >= SP.gap - 1e-6, "rows closer than the gap")
			end
		end
	end
	assert(seen == 2, "the fascia's and the wordmark's lettering")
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
