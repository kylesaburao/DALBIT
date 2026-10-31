-- The closing Play pass of phase 6b1 (brief 22): a read-only check of the communal trench's grill spots, the toast end to
-- end at a grill table and at the trench, and the NPC diners' grills against their capacity. A script body a Play-run
-- subagent pastes into Studio MCP execute_luau during Play, one STEP per call: set STEP below, and run it in the
-- datamodel the step names (Server or Client). Each step is short and yields; each prints "closing_pass <step>:" lines
-- and a PASS or FAIL (or INCONCLUSIVE) per check. Needs the one real player in Play; the script moves and seats them.
--
-- Why two datamodels: a command-bar require is not the game's (Eat's EatCall exists for that), so the server's grill
-- acts (Food's GrillAct, FoodBus.npcGrill) are out of a command bar's reach. A piece is placed the real way: the player,
-- seated at the trench section, fires Remotes.Grill ("place", key, plate id) from the Client datamodel. The steps share
-- what they set up through the Folder ReplicatedStorage.ClosingPass (its attributes), which cleanup removes.
--
-- Run in this order (Server or Client is execute_luau's datamodel_type):
--   1. clink_arm     Client  starts counting the client's "ToastClink" parts (FoodClient's one per toast cue).
--   2. toast_table   Server  seats the player and a dummy diner ("ClosingPassDiner", no Player: an NPC to Eat) at a free
--                            grill table, gives both a glass (EatCall pick), starts the toast from the player (EatCall
--                            toast) and waits for its cue. Checks: both hold a glass; the toast stands; ToastDone fires
--                            once for that table with (key, players {the player}, count 2, kind "Toast"). The dummy
--                            goes and the player's glass is put back.
--   3. clink_read    Client  PASS when exactly one ToastClink came since the last read (one clink a toast).
--   4. toast_trench  Server  the same at a free trench section (Kit.Grills.Communal); the player stays seated there.
--   5. clink_read    Client  as 3.
--   6. trench_lay    Server  the trench section the player sits at (else a free one, where it seats them): works out the
--                            section's capacity as the runtime does (Kit.Food.Grill.Capacity of its GrillSize against
--                            FoodRules.grillSpots of its rectangle, the largest cut plus GrillGap) and lays a MeatPlate
--                            entry with EXTRA_PIECES more pieces than that, so the grill refuses while meat is left.
--   7. trench_place  Client  fires "place" until the grill refuses twice running; prints the count after each try.
--   8. trench_check  Server  the pieces on the section's grill: the count against the capacity, the plate's pieces left
--                            (more than none: the refusal was the grill's), overlaps (SAT on the server slabs) and the
--                            farthest slab corner against the section's bounds (the grill Part's top rectangle).
--   9. npc_watch     Server  samples every grill with an NPC diner each Kit.Food.Table.Tick for WATCH_SECONDS; per
--                            grill the most pieces seen against Kit.Food.Table.NpcOnGrill and the grill's capacity.
--                            Run it again for a longer look; INCONCLUSIVE when no NPC party grilled meanwhile.
--  10. cleanup       Server  stands the player up, removes the dummy and the laid plate, waits out the sitting's grace and
--                            checks every table the pass used is empty again (the runtime's own sitting end clears the
--                            grill record, its slabs and the table's food); removes ReplicatedStorage.ClosingPass.
--  11. cleanup       Client  stops the clink count.
-- F9 on the server and the client should stay clean throughout.
local STEP = "clink_arm"
local WATCH_SECONDS: number? = nil -- npc_watch's look; nil: Kit.Food.Table.NpcOnGrill x the slowest NpcPlaceGap, the
                                   -- time a party takes to fill its share of the grill
local EXTRA_PIECES = 2 -- trench_lay: pieces past the capacity, so the plate still has meat when the grill refuses
local EPS = 1e-3 -- studs: floating-point slack in the CFrame maths of the overlap and bounds checks, far under GrillGap

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PASS_FOLDER = "ClosingPass" -- ReplicatedStorage.<PASS_FOLDER>: this script's own shared notes
local DUMMY = "ClosingPassDiner"
local SERVER_STEPS = { toast_table = true, toast_trench = true, trench_lay = true, trench_check = true, npc_watch = true,
	cleanup = true }
local CLIENT_STEPS = { clink_arm = true, clink_read = true, trench_place = true, cleanup = true }

local isServer = RunService:IsServer()
local function say(...)
	print("closing_pass " .. STEP .. ":", ...)
end
local function check(ok: boolean, what: string, detail: string?)
	print("closing_pass " .. STEP .. ":", if ok then "PASS" else "FAIL", what, detail or "")
	return ok
end

assert(if isServer then SERVER_STEPS[STEP] else CLIENT_STEPS[STEP],
	"closing_pass: step " .. STEP .. " does not run in the " .. (if isServer then "Server" else "Client") .. " datamodel")

-- Kit: the server's (ServerStorage.DalbitBuild.Kit, as second_diner reads it) or the clients' copy (DalbitShared)
local Kit
if isServer then
	local build = game:GetService("ServerStorage"):FindFirstChild("DalbitBuild")
	assert(build and build:FindFirstChild("Kit"), "closing_pass: no ServerStorage.DalbitBuild.Kit (is Play running?)")
	Kit = require(build.Kit)
else
	local shared = ReplicatedStorage:FindFirstChild("DalbitShared")
	assert(shared and shared:FindFirstChild("Kit"), "closing_pass: no ReplicatedStorage.DalbitShared.Kit on the client")
	Kit = require(shared.Kit)
end
local E, T, G, A, N = Kit.Food.Eat, Kit.Food.Table, Kit.Food.Grill, Kit.Food.Detail.Attr, Kit.Grills

local food = ReplicatedStorage:FindFirstChild(Kit.Food.Menu.Folder)
assert(food, "closing_pass: no ReplicatedStorage." .. Kit.Food.Menu.Folder)
local TableItems = require(food:WaitForChild("TableItems"))

-- Workspace.DalbitFood/<name>/<key>, or nil
local function keyFolder(name: string, key: string): Instance?
	local root = workspace:FindFirstChild(E.WorkspaceFolder)
	local f = root and root:FindFirstChild(name)
	return f and f:FindFirstChild(key)
end

-- the server slabs on a grill (its pieces), from Workspace.DalbitFood/Grills/<key>
local function slabsOf(key: string): { BasePart }
	local out = {}
	local f = keyFolder(E.GrillsFolder, key)
	for _, c in if f then f:GetChildren() else {} do
		if c:IsA("BasePart") then
			table.insert(out, c)
		end
	end
	return out
end

local function passFolder(make: boolean): Folder?
	local f = ReplicatedStorage:FindFirstChild(PASS_FOLDER)
	if not f and make then
		f = Instance.new("Folder")
		f.Name = PASS_FOLDER
		f.Parent = ReplicatedStorage
	end
	return f :: Folder?
end

-- ================================================================ client steps
if not isServer then
	local G_KEY = "ClosingPassClinks" -- _G's slot for the clink counter, kept between command-bar runs
	if STEP == "clink_arm" then
		local old = _G[G_KEY]
		if old then
			old.conn:Disconnect()
		end
		local counter = { n = 0 }
		counter.conn = workspace.ChildAdded:Connect(function(c)
			if c.Name == "ToastClink" then -- FoodClient's clink carrier (clinkAt), named there
				counter.n += 1
			end
		end)
		_G[G_KEY] = counter
		say("counting ToastClink parts; run a toast step on the Server, then clink_read here")
	elseif STEP == "clink_read" then
		local counter = _G[G_KEY]
		if not counter then
			say("INCONCLUSIVE: no counter in this context (run clink_arm first; if it was run, this context keeps no _G "
				.. "between runs: check a capture of the toast for one ToastClink part)")
		else
			check(counter.n == 1, "one clink for the toast", "(" .. counter.n .. " ToastClink parts since the last read)")
			counter.n = 0
		end
	elseif STEP == "trench_place" then
		local notes = passFolder(false)
		local key = notes and notes:GetAttribute("TrenchKey")
		local plateId = notes and notes:GetAttribute("PlateId")
		local expected = notes and notes:GetAttribute("Expected")
		assert(type(key) == "string" and type(plateId) == "string" and type(expected) == "number",
			"closing_pass: run trench_lay on the Server first")
		local remotes = food:FindFirstChild(Kit.Food.Menu.RemotesName)
		local remote = remotes and remotes:FindFirstChild(E.RemoteGrill)
		assert(remote, "closing_pass: no Remotes." .. E.RemoteGrill .. " (is Food running?)")
		local wait = E.Gaps.grill + T.Tick -- past the server's grill rate limit, and a runtime beat for the slab to arrive
		local misses, tries = 0, 0
		for _ = 1, expected + EXTRA_PIECES do
			local before = #slabsOf(key)
			remote:FireServer("place", key, plateId)
			tries += 1
			task.wait(wait)
			local after = #slabsOf(key)
			local plate = TableItems.find(key, plateId)
			say("try", tries, "pieces on the grill", after, "plate pieces left",
				if plate then tostring(plate:GetAttribute(A.Pieces)) else "(plate gone)")
			misses = if after > before then 0 else misses + 1
			if misses >= 2 then
				break
			end
		end
		local placed = #slabsOf(key)
		check(placed == expected and misses >= 2, "the trench section took its capacity and refused the rest",
			"(" .. placed .. " placed, " .. expected .. " expected, " .. misses .. " refusals at the end)")
	elseif STEP == "cleanup" then
		local counter = _G[G_KEY]
		if counter then
			counter.conn:Disconnect()
			_G[G_KEY] = nil
		end
		say("clink counter stopped")
	end
	return
end

-- ================================================================ server steps
local ServerStorage = game:GetService("ServerStorage")
local serverFolder = ServerStorage:FindFirstChild(E.ServerFolder)
local call = serverFolder and serverFolder:FindFirstChild(E.CallName) :: BindableFunction?
assert(call, "closing_pass: no ServerStorage." .. E.ServerFolder .. "." .. E.CallName .. " (is Eat connected?)")

local function thePlayer(): (Player, Model, Humanoid)
	local player = Players:GetPlayers()[1]
	assert(player and player.Character, "closing_pass: no player character in Play")
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	assert(humanoid, "closing_pass: the player's character has no Humanoid")
	return player, player.Character, humanoid :: Humanoid
end

local function noteKey(key: string)
	local f = passFolder(true) :: Folder
	local used = f:GetAttribute("UsedKeys") or ""
	if not table.find(string.split(used, ","), key) then
		f:SetAttribute("UsedKeys", if used == "" then key else used .. "," .. key)
	end
end

local function usedKeys(): { string }
	local f = passFolder(false)
	local used = f and f:GetAttribute("UsedKeys")
	return if type(used) == "string" and used ~= "" then string.split(used, ",") else {}
end

-- every tagged grill Part by its key, sorted
local function grills(): ({ string }, { [string]: BasePart })
	local keys, parts = {}, {}
	for _, part in CollectionService:GetTagged(N.Tag) do
		local key = part:GetAttribute(N.Key)
		if type(key) == "string" and part:IsA("BasePart") then
			parts[key] = part
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return keys, parts
end

-- a grill Part's seats as the runtime has them: the first Seat the Part names (Kit.Grills.Seats, the trench's) or under
-- its nearest ancestor Model holding any, then the runtime's own list for it (EatCall seatInfo)
local function seatsOf(part: BasePart): { Seat }
	local first: Seat? = nil
	local ref = part:FindFirstChild(N.Seats)
	if ref and ref:IsA("ObjectValue") and ref.Value then
		for _, d in ref.Value:GetDescendants() do
			local s = if d:IsA("ObjectValue") then d.Value else d
			if s and s:IsA("Seat") then
				first = s
				break
			end
		end
	end
	local holder = part.Parent
	while not first and holder and holder ~= workspace do
		if holder:IsA("Model") then
			first = holder:FindFirstChildWhichIsA("Seat", true)
		end
		holder = holder.Parent
	end
	if not first then
		return {}
	end
	local key, seats = call:Invoke("seatInfo", first)
	return if key == part:GetAttribute(N.Key) and seats then seats else {}
end

-- a table no one sits at, with no food, setting or pieces: free for the pass
local function free(key: string, seats: { Seat }): boolean
	for _, s in seats do
		if s.Occupant then
			return false
		end
	end
	return #slabsOf(key) == 0 and #TableItems.entries(keyFolder(E.TablesFolder, key)) == 0
		and #TableItems.entries(keyFolder(T.SettingsFolder, key)) == 0
end

-- the first free grill of the trench (or not) with at least n seats
local function freeGrill(trench: boolean, n: number): (string, { Seat }, BasePart)
	local keys, parts = grills()
	for _, key in keys do
		local part = parts[key]
		if (part:GetAttribute(N.Size) == N.Communal.Size) == trench then
			local seats = seatsOf(part)
			if #seats >= n and free(key, seats) then
				return key, seats, part
			end
		end
	end
	error("closing_pass: no free " .. (if trench then "trench section" else "grill table") .. " with " .. n .. " seats")
end

local function unseat(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	if seat then
		local weld = seat:FindFirstChild("SeatWeld") -- the weld Seat:Sit makes (the engine's name)
		if weld then
			weld:Destroy()
		end
	end
	humanoid.Sit = false
end

-- seats a character on a seat (moved beside it first); true once the runtime would see it there
local function sit(char: Model, seat: Seat): boolean
	local humanoid = char:FindFirstChildOfClass("Humanoid") :: Humanoid
	if humanoid.SeatPart == seat then
		return true
	end
	unseat(humanoid)
	task.wait(T.Tick)
	char:PivotTo(seat.CFrame + Vector3.yAxis * char:GetExtentsSize().Y / 2)
	seat:Sit(humanoid)
	local waited = 0
	while humanoid.SeatPart ~= seat and waited < T.SittingGrace do
		task.wait(T.Tick)
		waited += T.Tick
	end
	return humanoid.SeatPart == seat
end

local function dummyOn(seat: Seat): Model
	local old = workspace:FindFirstChild(DUMMY)
	if old then
		old:Destroy()
	end
	local dummy = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	dummy.Name = DUMMY
	dummy:PivotTo(seat.CFrame + Vector3.yAxis * dummy:GetExtentsSize().Y / 2)
	dummy.Parent = workspace
	sit(dummy, seat)
	return dummy
end

-- the free glass entry nearest the diner on its table (the live setting's place glass once the runtime lays it), within
-- Eat's reach; waits up to a sitting's grace for the setting
local function glassFor(diner: Model, key: string): Instance?
	local root = diner:FindFirstChild("HumanoidRootPart") :: BasePart?
	local waited = 0
	while root do
		local best, bestD = nil, E.Reach
		for _, name in { E.TablesFolder, T.SettingsFolder } do
			for _, entry in TableItems.entries(keyFolder(name, key)) do
				local at = entry:GetAttribute(A.Pivot)
				if entry:GetAttribute(A.FoodKind) == "Glass" and entry:GetAttribute(A.Held) ~= true
					and typeof(at) == "CFrame" and (at.Position - root.Position).Magnitude < bestD then
					best, bestD = entry, (at.Position - root.Position).Magnitude
				end
			end
		end
		if best or waited >= T.SittingGrace then
			return best
		end
		task.wait(T.Tick)
		waited += T.Tick
	end
	return nil
end

local function give(diner: Model, key: string): boolean
	local kind = diner:GetAttribute(E.HeldKindAttribute)
	if kind == "Glass" then
		return true
	elseif kind ~= nil then
		call:Invoke("drop", diner)
	end
	local glass = glassFor(diner, key)
	if not glass then
		say("no free glass near", diner.Name, "at", key)
		return false
	end
	local ok, why = call:Invoke("pick", diner, glass)
	if not ok then
		say("pick refused for", diner.Name, tostring(why))
	end
	return diner:GetAttribute(E.HeldKindAttribute) == "Glass"
end

local function toastAt(trench: boolean)
	local player, char = thePlayer()
	local key, seats = freeGrill(trench, 2)
	noteKey(key)
	say("table", key, "(" .. #seats .. " seats)")
	check(sit(char, seats[1]), "the player sits at " .. key)
	local dummy = dummyOn(seats[2])
	check((dummy:FindFirstChildOfClass("Humanoid") :: Humanoid).SeatPart ~= nil, DUMMY .. " sits at " .. key)
	check(give(char, key) and give(dummy, key), "both diners hold a glass",
		"(player " .. tostring(char:GetAttribute(E.HeldKindAttribute)) .. ", dummy "
			.. tostring(dummy:GetAttribute(E.HeldKindAttribute)) .. ")")

	local done = serverFolder:FindFirstChild(E.ToastEvent) :: BindableEvent?
	assert(done, "closing_pass: no ServerStorage." .. E.ServerFolder .. "." .. E.ToastEvent)
	local fires, others = {}, 0
	local conn = done.Event:Connect(function(k, players, count, kind)
		if k == key then
			table.insert(fires, { players = players, count = count, kind = kind })
		else
			others += 1
		end
	end)
	local ok, why = call:Invoke("toast", char)
	if not ok and why == "busy" then -- the player's last toast still settling: wait it out once
		task.wait(E.ToastLead + E.ToastSettle)
		ok, why = call:Invoke("toast", char)
	end
	check(ok == true, "the toast stands", tostring(why or ""))
	task.wait(E.ToastLead + T.Tick)
	conn:Disconnect()

	check(#fires == 1, "ToastDone fired once for " .. key, "(" .. #fires .. "; " .. others .. " for other tables)")
	local f = fires[1]
	if f then
		local players = if type(f.players) == "table" then f.players else {}
		check(#players == 1 and players[1] == player, "ToastDone's players are the player", "(" .. #players .. ")")
		check(f.count == 2, "ToastDone's count is both diners", "(" .. tostring(f.count) .. ")")
		-- "Toast" is Toast.luau's DEFAULT_KIND, a local there (no Kit value names it): the contract's kind for a toast
		check(f.kind == "Toast", "ToastDone's kind", "(" .. tostring(f.kind) .. ")")
	end
	call:Invoke("drop", char)
	dummy:Destroy() -- Eat puts its glass back as its model leaves
	say("the dummy is gone, the player's glass put back; run clink_read on the Client")
end

-- a grill Part's capacity as the runtime works it out: its size's Capacity, at most its spots (Food's spotsOf)
local function capacityOf(part: BasePart): (number, number, number)
	local FoodRules = require(game:GetService("ServerScriptService"):WaitForChild("DalbitFood"):WaitForChild("FoodRules"))
	local L, W = 0, 0
	for _, cut in Kit.Food.Models.Cuts do
		L, W = math.max(L, cut.L), math.max(W, cut.W)
	end
	local size = part.Size
	local spots = FoodRules.grillSpots(part:GetAttribute(T.RoundAttribute) == true, math.min(size.X, size.Z) / 2,
		size.X / 2, size.Z / 2, L + T.GrillGap, W + T.GrillGap)
	local capacity = G.Capacity[part:GetAttribute(N.Size)] or 0
	return math.min(capacity, math.max(#spots, 1)), capacity, #spots
end

-- the trench section the player sits at, else a free one they are seated at
local function trenchOfPlayer(): (string, BasePart)
	local _, char, humanoid = thePlayer()
	local _, parts = grills()
	local key = humanoid.SeatPart and call:Invoke("seatInfo", humanoid.SeatPart)
	if key and parts[key] and parts[key]:GetAttribute(N.Size) == N.Communal.Size and #slabsOf(key) == 0 then
		return key, parts[key]
	end
	local k, seats, part = freeGrill(true, 1)
	check(sit(char, seats[1]), "the player sits at " .. k)
	return k, part
end

if STEP == "toast_table" then
	toastAt(false)
elseif STEP == "toast_trench" then
	toastAt(true)
elseif STEP == "trench_lay" then
	local key, part = trenchOfPlayer()
	noteKey(key)
	local expected, capacity, spots = capacityOf(part)
	say("section", key, "capacity", capacity, "spots", spots, "expected pieces", expected)
	check(expected == capacity, "the section's spots hold its Kit capacity", "(" .. spots .. " spots for " .. capacity .. ")")
	-- a meat item off the menu that grills (Kit.Food.Table.GrillClass of its class), first by key
	local MenuData = require(food:WaitForChild("MenuData"))
	local item = nil
	for _, it in MenuData.items do
		if T.GrillClass[it.class] and not it.unlock and (item == nil or it.key < item.key) then
			item = it
		end
	end
	assert(item, "closing_pass: no grilled meat on the menu")
	local cls = T.GrillClass[item.class]
	local root = workspace:FindFirstChild(E.WorkspaceFolder)
	assert(root and root:FindFirstChild(E.TablesFolder), "closing_pass: no Workspace." .. E.WorkspaceFolder .. "."
		.. E.TablesFolder .. " (is Food running?)")
	local top = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
	local plate = TableItems.add(TableItems.table(root[E.TablesFolder], key, top.Position), "MeatPlate", top, {
		[A.FoodKind] = "Meat", -- the FoodKind GrillAct.place takes (FoodRules.layPieces' MeatSet)
		[A.FoodItem] = item.key, [A.Class] = cls, [A.Pieces] = expected + EXTRA_PIECES,
		[A.MeatClass] = item.meat or Kit.Food.Models.Cuts[T.CutKind[cls]].Class,
	})
	local notes = passFolder(true) :: Folder
	notes:SetAttribute("TrenchKey", key)
	notes:SetAttribute("PlateId", plate.Name)
	notes:SetAttribute("Expected", expected)
	say("laid", item.key, "(" .. cls .. ") x", expected + EXTRA_PIECES, "as entry", plate.Name, "; run trench_place on the Client")
elseif STEP == "trench_check" then
	local notes = passFolder(false)
	local key = notes and notes:GetAttribute("TrenchKey")
	assert(type(key) == "string", "closing_pass: run trench_lay first")
	local _, parts = grills()
	local part = parts[key]
	assert(part, "closing_pass: no grill Part for " .. key)
	local expected = capacityOf(part)
	local slabs = slabsOf(key)
	check(#slabs == expected, "pieces on " .. key .. " at its capacity", "(" .. #slabs .. " of " .. expected .. ")")
	local plate = TableItems.find(key, notes:GetAttribute("PlateId"))
	local left = plate and plate:GetAttribute(A.Pieces) or 0
	check(left > 0, "the grill refused with meat left on the plate", "(" .. left .. " left)")
	-- overlaps: the separating axis test on the slabs' boxes (their faces' normals and the edges' crossings)
	local function separated(a: BasePart, b: BasePart): boolean
		local ax = { a.CFrame.XVector, a.CFrame.YVector, a.CFrame.ZVector }
		local bx = { b.CFrame.XVector, b.CFrame.YVector, b.CFrame.ZVector }
		local ea, eb = { a.Size.X / 2, a.Size.Y / 2, a.Size.Z / 2 }, { b.Size.X / 2, b.Size.Y / 2, b.Size.Z / 2 }
		local d = b.Position - a.Position
		local axes = table.clone(ax)
		for _, v in bx do
			table.insert(axes, v)
		end
		for _, u in ax do
			for _, v in bx do
				table.insert(axes, u:Cross(v))
			end
		end
		for _, axis in axes do
			if axis.Magnitude > EPS then
				local n = axis.Unit
				local ra, rb = 0, 0
				for i = 1, 3 do
					ra += ea[i] * math.abs(ax[i]:Dot(n))
					rb += eb[i] * math.abs(bx[i]:Dot(n))
				end
				if math.abs(d:Dot(n)) >= ra + rb - EPS then
					return true
				end
			end
		end
		return false
	end
	local overlaps = {}
	for i = 1, #slabs do
		for j = i + 1, #slabs do
			if not separated(slabs[i], slabs[j]) then
				table.insert(overlaps, slabs[i].Name .. "/" .. slabs[j].Name)
			end
		end
	end
	check(#overlaps == 0, "no two pieces overlap", table.concat(overlaps, " "))
	-- the farthest corner in the grill Part's frame against its top's half extents
	local hx, hz = part.Size.X / 2, part.Size.Z / 2
	local worst, worstName, worstAt = -math.huge, "", Vector3.zero
	for _, s in slabs do
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local p = part.CFrame:PointToObjectSpace(s.CFrame:PointToWorldSpace(s.Size / 2 * Vector3.new(sx, sy, sz)))
					local over = math.max(math.abs(p.X) - hx, math.abs(p.Z) - hz)
					if over > worst then
						worst, worstName, worstAt = over, s.Name, p
					end
				end
			end
		end
	end
	check(worst <= EPS, "every corner within the section's bounds", string.format(
		"(farthest %s at x %.3f z %.3f against half extents %.3f by %.3f: %.3f studs %s)", worstName, worstAt.X,
		worstAt.Z, hx, hz, math.abs(worst), if worst <= 0 then "inside" else "outside"))
elseif STEP == "npc_watch" then
	local skip = {}
	for _, k in usedKeys() do
		skip[k] = true
	end
	local keys, parts = grills()
	local watched = {} -- key -> { seats, cap, max }
	for _, key in keys do
		if not skip[key] then
			watched[key] = { seats = seatsOf(parts[key]), cap = (capacityOf(parts[key])), max = 0, npc = false }
		end
	end
	local seconds = WATCH_SECONDS or T.NpcOnGrill * T.NpcPlaceGap[2]
	say("watching", seconds, "s")
	local t = 0
	while t < seconds do
		for key, w in watched do
			local npc, human = false, false
			for _, s in w.seats do
				local occupant = s.Occupant and s.Occupant.Parent
				if occupant then
					if Players:GetPlayerFromCharacter(occupant) then
						human = true
					elseif CollectionService:HasTag(occupant, Kit.Npc.Tag) then
						npc = true
					end
				end
			end
			if npc and not human then
				w.npc = true
				w.max = math.max(w.max, #slabsOf(key))
			end
		end
		task.wait(T.Tick)
		t += T.Tick
	end
	local any = false
	for _, key in keys do
		local w = watched[key]
		if w and w.npc and w.max > 0 then
			any = true
			check(w.max <= T.NpcOnGrill and w.max <= w.cap, "NPC grill " .. key,
				"(most pieces " .. w.max .. ", NpcOnGrill " .. T.NpcOnGrill .. ", capacity " .. w.cap .. ")")
		end
	end
	if not any then
		say("INCONCLUSIVE: no NPC party had meat on its grill in", seconds, "s; run npc_watch again")
	end
elseif STEP == "cleanup" then
	local dummy = workspace:FindFirstChild(DUMMY)
	if dummy then
		dummy:Destroy()
	end
	local player = Players:GetPlayers()[1]
	local humanoid = player and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if player and player.Character and player.Character:GetAttribute(E.HeldKindAttribute) ~= nil then
		call:Invoke("drop", player.Character)
	end
	if humanoid then
		unseat(humanoid)
	end
	local notes = passFolder(false)
	local plateId = notes and notes:GetAttribute("PlateId")
	local trenchKey = notes and notes:GetAttribute("TrenchKey")
	local plate = type(trenchKey) == "string" and type(plateId) == "string" and TableItems.find(trenchKey, plateId)
	if plate then
		TableItems.remove(plate)
	end
	-- the runtime ends a sitting SittingGrace after its last diner stands, on its next pass: the grill record, its slabs,
	-- the table's food and the live setting go
	task.wait(T.SittingGrace + 2 * T.Tick)
	for _, key in usedKeys() do
		local slabs = #slabsOf(key)
		local foodLeft = #TableItems.entries(keyFolder(E.TablesFolder, key))
		local setting = #TableItems.entries(keyFolder(T.SettingsFolder, key))
		check(slabs == 0 and foodLeft == 0 and setting == 0, key .. " is clear again",
			"(" .. slabs .. " pieces, " .. foodLeft .. " food entries, " .. setting .. " setting entries)")
	end
	if notes then
		notes:Destroy()
	end
	say("done; run cleanup on the Client too")
end
