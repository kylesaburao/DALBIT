-- The dusk-to-night cycle's clock (phase 5d; docs/detail-notes/5d/time-of-day.md section 7), on the server: it
-- publishes Kit.Atmosphere and the context's sky values on ReplicatedStorage.SkySync (a Configuration), keeps the
-- one clock every client's SkyCycle runs from, plans the showers and takes the staff's chat commands. It never
-- touches Lighting or a part, so the saved place keeps today's look, Kit.Atmosphere.Keys.Golden, and neither
-- snapshot changes.
--
-- Published: SkySync carries Kit.Atmosphere.Client as attributes (same names and values), and Keys, Segments and
-- Skip as child Configurations of the same names: a nested table is a nested Configuration (a list's entries named
-- by their index) and each value an attribute of its own name. It also carries the floor heights from Plan in world
-- space, LowerTop (Plan.Z_LOWER_CEIL) and MainEye (Plan.Z_MAIN + Plan.AVATAR_H, a standing avatar's top, as Plan
-- has no eye height), between which SkyCycle blends the lower floor's exposure into the main floor's. Every value is
-- set before SkySync is parented, and every key is checked to carry Golden's groups and properties.
-- For the sky clients (ReplicatedStorage.DalbitSky), three more Configurations, each with what the server derives:
--   City: ContextPlan.CITY (the city's lights), with Towers, one Configuration per skyline tower named as its
--     model, its tier an attribute (a tower not in it is the own tower). Each window is checked to end by the
--     full_by key's ClockTime.
--   Clouds: ContextPlan.CLOUDS's look (the texture Kit.Detail.HAZE_TEXTURE, Colors as Color3 by key), and
--     Carriers: each bank's world CFrame (its look vector along Kit.Atmosphere.Wind, the puffs' drift), Size and
--     Rate.
--   Rain: Kit.Atmosphere.Rain (Drop's texture Kit.Detail.HAZE_TEXTURE), and Carriers derived from Plan, each with
--     its kind (Drop, Streak or Portal), world CFrame (its look vector the way its particles fly), Size and Rate at
--     full rain; a Portal carrier also its Speed and Lifetime. Drop: runs of Rain.Drop.run outside the main floor's
--     glass (the plate's edge Plan.GLASS_IN in, less the portal's span) and the lower floor's tinted runs
--     (Plan.TINTED_GLASS). Streak: strips Rain.Streak.out wide round the plate's edge at Plan.Z_DECK_TOP, leaning
--     Rain.Streak.lean toward the wind. Portal: a strip outside each open end of the portal under the soffit,
--     slanting in so it lands Rain.Portal.reach in, its life the fall from Plan.Z_SOFFIT to Plan.Z_MAIN.
--
-- The clock: CycleStart is workspace:GetServerTimeNow() at start, so a client's place in the cycle is the server
-- time since CycleStart, modulo the period (the Segments' seconds, then the Skip's inS + holdS + outS): the same for
-- every player and a late joiner, with nothing sent per frame.
--
-- Cues: the Cue attribute is the staff override. The server turns each new value into the clock attributes
-- (CycleStart, HoldAt), which are all SkyCycle reads:
--   Cycle (the default): run on the shared clock from CycleStart; from a hold, back to where the cycle is now.
--   Hold: freeze where it is (HoldAt). In the skip it holds on the nearer clear side instead: the skip's start
--     (NightEnd) before the switch, Golden after it.
--   Golden, Sunset, Blue, Night (each segment's `from` key): go to that key and hold.
--   Resume: rewrite CycleStart so the cycle carries on from where it is held; while it runs, nothing changes.
-- Each applied cue sets CueFrom (where the cycle stood just before it) and CueAt (the server time), and each client
-- eases from the look it showed to the new one over Kit.Atmosphere.Client.Ease seconds. An unknown value is put back.
--
-- Rain: RainStart and RainEnd (server times) are the shower in force; ReplicatedStorage.DalbitSky.RainLevel turns
-- them into the level every reader uses. RainCue (Rain.Cues) is the staff's rain override:
--   Auto (the default): at each cycle's start (and again after a Resume) the server rolls Rain.chance; a shower
--     lasts Rain.length, starts no earlier than Rain.after past its key, and is dry (RainEnd + outS) before the
--     skip. While the sky is held (Hold or a key cue) none falls.
--   On: rain from now, with no end, held or not, until another rain cue.
--   Off: dry, and this cycle's planned shower is dropped.
-- Every Rain.tick seconds and on every cue the server reconciles RainStart and RainEnd with what should be falling,
-- rewriting them only so the level carries on from where it is: a stop fades out from the level shown, a start
-- fades in from it, and a shower still to come waits until the last has dried.
--
-- Staff (DECISIONS 5d-16): isStaff, the one check (a group rank and phase 6's staff UI later extend it), passes the
-- place's owner (game.CreatorId when a user created it; the group's owner when a group did) and
-- Kit.Atmosphere.Staff.userIds. The chat commands (TextChatCommands under TextChatService, Staff.commands) are
-- "/sky golden|sunset|blue|night|hold|resume|cycle" and "/rain auto|on|off", case-insensitive; the server checks
-- the sender and calls setCue or setRainCue, and ignores anyone else. Setting Cue or RainCue in Studio's server view
-- does the same for tests.
-- Destroying this script removes SkySync and the commands.
-- Script at ServerScriptService.DalbitSky.Sky. Mirror of studio/sky/DalbitSky.server.luau in the project folder.
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local CP = require(ServerStorage:WaitForChild("DalbitContext"):WaitForChild("ContextPlan"))
local rainLevel = require(ReplicatedStorage:WaitForChild("DalbitSky"):WaitForChild("RainLevel"))

local A = Kit.Atmosphere
local skip = A.Skip
local R = A.Rain

-- ---------------------------------------------------------------- the keys and the period
-- every key carries Golden's groups and properties and no others, so a client can interpolate any two
local golden = A.Keys[A.Segments[1].from]
local function sameShape(a, b, name)
	for group, props in a do
		if type(props) == "table" then
			for prop in props do
				assert(type(b[group]) == "table" and b[group][prop] ~= nil,
					"Kit.Atmosphere.Keys." .. name .. ": " .. group .. "." .. prop .. " differs from Golden's")
			end
		end
	end
end
for name, key in A.Keys do
	sameShape(golden, key, name)
	sameShape(key, golden, name)
end

-- each segment's start, seconds into the cycle, by its `from` key; cycleS: the segments' whole length
local keyAt, cycleS = {}, 0
for _, seg in A.Segments do
	assert(A.Keys[seg.from] and A.Keys[seg.to], "Kit.Atmosphere.Segments: a key is missing")
	keyAt[seg.from] = cycleS
	cycleS += seg.seconds
end
local switchS = cycleS + skip.inS + skip.holdS / 2 -- the switch, at the middle of the cloud's hold
local period = cycleS + skip.inS + skip.holdS + skip.outS

-- a shower's earliest start, seconds into the cycle; the longest must still be dry before the skip
assert(keyAt[R.after.key], "Kit.Atmosphere.Rain.after: " .. tostring(R.after.key) .. " starts no segment")
local rainFrom = keyAt[R.after.key] + R.after.seconds
assert(rainFrom + R.length.max + R.outS <= cycleS, "Kit.Atmosphere.Rain: the longest shower isn't dry before the skip")

-- ---------------------------------------------------------------- the world frames the sky clients need
local origin = Kit.world(0, 0, 0)
-- the world unit vector of a plan direction (x, y, z)
local function worldDir(x, y, z)
	return (Kit.world(x, y, z) - origin).Unit
end
local toward = math.rad(A.Wind.toward)
local wind = worldDir(math.sin(toward), math.cos(toward), 0) -- the way the wind blows, level
local down = worldDir(0, 0, -1)

-- a carrier's frame at world `pos`: its look vector along `dir` (so a Front emitter's particles fly that way), its
-- right vector along `along` made square to it; a carrier's Size is (along, square to both, along dir)
local function frame(pos, dir, along)
	local right = (along - dir * along:Dot(dir)).Unit
	return CFrame.fromMatrix(pos, right, (-dir):Cross(right), -dir)
end

-- ---------------------------------------------------------------- the city's lights
local city = table.clone(CP.CITY)
local fullBy = A.Keys[city.full_by]
assert(fullBy, "ContextPlan.CITY.full_by: no key " .. tostring(city.full_by))
for tier, w in city.windows do
	assert(w.last <= fullBy.ClockTime, "ContextPlan.CITY.windows." .. tier .. " ends after " .. city.full_by)
end
city.Towers = {}
for _, t in CP.TOWERS do
	city.Towers[t.name] = { tier = t.tier }
end

-- ---------------------------------------------------------------- the cloud deck
local C = CP.CLOUDS
local clouds = {
	Texture = Kit.Detail.HAZE_TEXTURE,
	size = C.size,
	life = C.life,
	speed = C.speed,
	transparency = C.transparency,
	light_influence = C.light_influence,
	Colors = {},
	Carriers = {},
}
for key, c in C.colors do
	assert(A.Keys[key], "ContextPlan.CLOUDS.colors: no sky key " .. key)
	clouds.Colors[key] = Color3.fromRGB(c[1], c[2], c[3])
end
do
	-- the puffs' centres stay half the largest puff inside the deck as seen
	local zTop, zBase = C.top - C.size.max / 2, C.base + C.size.max / 2
	local rng = Random.new(C.seed)
	local half = Plan.PLATE / 2
	for i = 1, C.grid do
		for j = 1, C.grid do
			local x = half + (i - (C.grid + 1) / 2) * C.cell
			local y = half + (j - (C.grid + 1) / 2) * C.cell
			table.insert(clouds.Carriers, {
				CFrame = frame(Kit.world(x, y, (zTop + zBase) / 2), wind, down:Cross(wind)),
				Size = Vector3.new(C.cell, zTop - zBase, C.cell),
				Rate = C.rate * (1 + C.rate_jitter * (2 * rng:NextNumber() - 1)),
			})
		end
	end
end

-- ---------------------------------------------------------------- the rain's carriers
local rain = table.clone(R)
rain.Drop = table.clone(R.Drop)
rain.Drop.Texture = Kit.Detail.HAZE_TEXTURE
rain.Carriers = {}
do
	local PLATE, G = Plan.PLATE, Plan.GLASS_IN
	local w = PLATE - G
	local Dr, St, Po = R.Drop, R.Streak, R.Portal
	local alongX, alongY = worldDir(1, 0, 0), worldDir(0, 1, 0)

	-- `n` equal pieces of a..b, none longer than `run`: calls piece(centre, length) for each
	local function pieces(a, b, run, piece)
		local n = math.ceil((b - a) / run)
		local len = (b - a) / n
		for k = 1, n do
			piece(a + (k - 0.5) * len, len)
		end
	end

	-- drop carriers outside a glass line: along plan `axis` ("x" or "y") at plan coordinate c, facing `outward`
	-- (+1 or -1 on the other axis), from a0 to a1, z0 to z1
	local function glass(axis, c, outward, a0, a1, z0, z1)
		local off = c + outward * (Kit.Detail.GLASS_T / 2 + Dr.off + Dr.depth / 2)
		local out = if axis == "x" then worldDir(0, outward, 0) else worldDir(outward, 0, 0)
		local along = if axis == "x" then alongX else alongY
		pieces(a0, a1, Dr.run, function(a, len)
			local pos = if axis == "x" then Kit.world(a, off, (z0 + z1) / 2) else Kit.world(off, a, (z0 + z1) / 2)
			table.insert(rain.Carriers, {
				kind = "Drop",
				CFrame = frame(pos, out, along),
				Size = Vector3.new(len, z1 - z0, Dr.depth),
				Rate = Dr.rate * len * (z1 - z0),
			})
		end)
	end
	-- the main floor's glass on all four sides, less the open portal's span on the south and north
	for _, side in { { "x", G, -1 }, { "x", w, 1 } } do
		glass(side[1], side[2], side[3], G, Plan.INT_X, Plan.Z_MAIN, Plan.Z_SOFFIT)
		glass(side[1], side[2], side[3], Plan.PORTAL_X1, w, Plan.Z_MAIN, Plan.Z_SOFFIT)
	end
	glass("y", G, -1, G, w, Plan.Z_MAIN, Plan.Z_SOFFIT)
	glass("y", w, 1, G, w, Plan.Z_MAIN, Plan.Z_SOFFIT)
	-- the lower floor's tinted runs, UMBRA's and ECLIPSE's ({x0, y0, x1, y1}, along x or along y), facing away
	-- from the plate's centre
	for _, t in Plan.TINTED_GLASS do
		if t[2] == t[4] then
			glass("x", t[2], math.sign(t[2] - PLATE / 2), math.min(t[1], t[3]), math.max(t[1], t[3]), Plan.Z_LOWER,
				Plan.Z_LOWER_CEIL)
		else
			glass("y", t[1], math.sign(t[1] - PLATE / 2), math.min(t[2], t[4]), math.max(t[2], t[4]), Plan.Z_LOWER,
				Plan.Z_LOWER_CEIL)
		end
	end

	-- streak strips round the plate's edge: plan rects {x0, y0, x1, y1}, cut along their long side
	local lean = math.rad(St.lean)
	local fall = (down * math.cos(lean) + wind * math.sin(lean)).Unit
	local o = St.out
	for _, r in { { -o, -o, PLATE + o, 0 }, { -o, PLATE, PLATE + o, PLATE + o }, { -o, 0, 0, PLATE },
		{ PLATE, 0, PLATE + o, PLATE } } do
		local alongLong = r[3] - r[1] > r[4] - r[2]
		local a0, a1 = if alongLong then r[1] else r[2], if alongLong then r[3] else r[4]
		local mid = if alongLong then (r[2] + r[4]) / 2 else (r[1] + r[3]) / 2
		pieces(a0, a1, St.run, function(a, len)
			local z = Plan.Z_DECK_TOP + St.depth / 2
			local pos = if alongLong then Kit.world(a, mid, z) else Kit.world(mid, a, z)
			table.insert(rain.Carriers, {
				kind = "Streak",
				CFrame = frame(pos, fall, if alongLong then alongX else alongY),
				Size = Vector3.new(len, o, St.depth),
				Rate = St.rate * len * o,
			})
		end)
	end

	-- a strip outside each open end of the portal, just under the soffit, slanting in
	local height = Plan.Z_SOFFIT - Plan.Z_MAIN
	local across = Po.speed * Po.reach / height -- studs/s in, so a streak falling `height` travels `reach` in
	for _, e in { { 0, 1 }, { PLATE, -1 } } do
		local edge, inward = e[1], e[2]
		local dir = (down * Po.speed + worldDir(0, inward, 0) * across)
		table.insert(rain.Carriers, {
			kind = "Portal",
			CFrame = frame(Kit.world((Plan.INT_X + Plan.PORTAL_X1) / 2, edge - inward * Po.depth / 2,
				Plan.Z_SOFFIT - St.depth / 2), dir.Unit, alongX),
			Size = Vector3.new(Plan.PORTAL_X1 - Plan.INT_X, Po.depth, St.depth),
			Rate = Po.rate * (Plan.PORTAL_X1 - Plan.INT_X) * Po.depth,
			Speed = dir.Magnitude,
			Lifetime = height / Po.speed,
		})
	end
end

-- ---------------------------------------------------------------- SkySync
local old = ReplicatedStorage:FindFirstChild("SkySync")
if old then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = "SkySync"

-- a table's values as attributes on `c`, and its tables as child Configurations of their names
local function fill(c, tbl)
	for name, value in tbl do
		if type(value) == "table" then
			local child = Instance.new("Configuration")
			child.Name = tostring(name)
			fill(child, value)
			child.Parent = c
		else
			c:SetAttribute(name, value)
		end
	end
end
fill(config, A.Client)
fill(config, { Keys = A.Keys, Segments = A.Segments, Skip = skip, City = city, Clouds = clouds, Rain = rain })

-- the server's own attributes, each named in Kit.Atmosphere.Attributes
local function put(name, value)
	assert(A.Attributes[name], "SkySync: " .. name .. " isn't in Kit.Atmosphere.Attributes")
	config:SetAttribute(name, value)
end
-- world heights: only the plan z matters, so the plan x and y are the origin's
put("LowerTop", Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y)
put("MainEye", Kit.world(0, 0, Plan.Z_MAIN + Plan.AVATAR_H).Y)

-- ---------------------------------------------------------------- the clock and the cues
local start = workspace:GetServerTimeNow()
local holdAt = nil -- seconds into the cycle while held
local applied = A.Cues.cycle -- the cue in force
put("CycleStart", start)
put("Cue", applied)

-- seconds into the cycle at server time `now`
local function position(now)
	return holdAt or (now - start) % period
end

local function known(cue)
	if keyAt[cue] then
		return true
	end
	for _, c in A.Cues do
		if c == cue then
			return true
		end
	end
	return false
end

-- The staff override's one entry point for the sky: the staff command calls it once isStaff has passed the sender.
-- The Cue handler below applies the cue.
local function setCue(cue)
	put("Cue", cue)
end

local function apply(cue)
	local now = workspace:GetServerTimeNow()
	local from = position(now)
	if cue == A.Cues.cycle then
		holdAt = nil
	elseif cue == A.Cues.hold then
		if from < cycleS then
			holdAt = from
		elseif from < switchS then
			holdAt = cycleS -- the skip's start: NightEnd, clear
		else
			holdAt = keyAt[A.Segments[1].from] -- the cycle's start: Golden
		end
	elseif cue == A.Cues.resume then
		if holdAt then
			start = now - holdAt
			holdAt = nil
		end
	else
		holdAt = keyAt[cue]
	end
	applied = cue
	put("CycleStart", start)
	put("HoldAt", holdAt)
	put("CueFrom", from)
	put("CueAt", now)
end

-- ---------------------------------------------------------------- the showers
local rainCues = { R.Cues.auto, R.Cues.on, R.Cues.off }
local rainCue = R.Cues.auto -- the rain cue in force
local planned = nil -- this cycle's shower, seconds into the cycle ({from, to}), or false for a dry cycle
local plannedFor = nil -- the cycle (start .. ":" .. its count) it was rolled for
local rng = Random.new()
put("RainCue", rainCue)

-- the shower that should be in force at `now`: {s, e} in server time (e nil: no end), or nil for dry
local function wanted(now)
	if rainCue == R.Cues.off then
		return nil
	elseif rainCue == R.Cues.on then
		return { s = now, e = nil }
	elseif holdAt then
		return nil
	end
	local n = (now - start) // period
	local cycle = start .. ":" .. n
	if cycle ~= plannedFor then
		plannedFor = cycle
		planned = false
		if rng:NextNumber() < R.chance then
			local len = rng:NextNumber(R.length.min, R.length.max)
			local from = rng:NextNumber(rainFrom, cycleS - R.outS - len)
			planned = { from = from, to = from + len }
		end
	end
	if not planned then
		return nil
	end
	local at = start + n * period
	local s, e = at + planned.from, at + planned.to
	if now >= e + R.outS then
		return nil
	end
	return { s = s, e = e }
end

-- bring RainStart and RainEnd to what should be falling, so the level carries on from where it is
local function reconcile()
	local now = workspace:GetServerTimeNow()
	local S, E = config:GetAttribute("RainStart"), config:GetAttribute("RainEnd")
	local level = rainLevel(config, now)
	local fading = type(E) == "number" and now >= E
	local function publish(s, e)
		put("RainStart", s)
		put("RainEnd", e)
	end
	-- fade out from the level shown (unless already fading); once dry, clear
	local function stop()
		if level <= 0 then
			publish(nil, nil)
		elseif not fading then
			publish(now - level * R.inS, now - (1 - level) * R.outS)
		end
	end
	local want = wanted(now)
	if not want then
		stop()
	elseif S == want.s and E == want.e then
		return -- in force already
	elseif want.s > now then
		-- a shower still to come: once the last has dried
		if level <= 0 then
			publish(want.s, want.e)
		else
			stop()
		end
	elseif want.e and now >= want.e then
		stop() -- the planned shower is fading out: follow it down from here
	elseif not (E == want.e and type(S) == "number" and S <= now and not fading) then
		-- it should be raining: rise from the level shown to the shower's end (unless already rising to it)
		publish(now - level * R.inS, want.e)
	end
end

-- The staff override's one entry point for the rain, as setCue for the sky.
local function setRainCue(cue)
	put("RainCue", cue)
end

config:GetAttributeChangedSignal("Cue"):Connect(function()
	local cue = config:GetAttribute("Cue")
	if cue == applied then
		return
	end
	if not known(cue) then
		warn("DalbitSky: no cue " .. tostring(cue) .. "; keeping " .. applied)
		setCue(applied)
		return
	end
	apply(cue)
	reconcile()
end)

config:GetAttributeChangedSignal("RainCue"):Connect(function()
	local cue = config:GetAttribute("RainCue")
	if cue == rainCue then
		return
	end
	if not table.find(rainCues, cue) then
		warn("DalbitSky: no rain cue " .. tostring(cue) .. "; keeping " .. rainCue)
		setRainCue(rainCue)
		return
	end
	rainCue = cue
	reconcile()
end)

config.Parent = ReplicatedStorage

task.spawn(function()
	while config.Parent do
		reconcile()
		task.wait(R.tick)
	end
end)

local commands = {} -- the staff's chat commands, below
script.Destroying:Connect(function()
	config:Destroy()
	for _, c in commands do
		c:Destroy()
	end
end)

-- ---------------------------------------------------------------- staff
-- the place's owner: the creating user, or the creating group's owner (read once; none if the read fails)
local ownerId = nil
if game.CreatorType == Enum.CreatorType.User then
	ownerId = game.CreatorId
else
	local ok, info = pcall(GroupService.GetGroupInfoAsync, GroupService, game.CreatorId)
	if ok and info.Owner then
		ownerId = info.Owner.Id
	else
		warn("DalbitSky: the creating group's owner couldn't be read; staff is Kit.Atmosphere.Staff.userIds only")
	end
end

-- The one staff check (a group rank and phase 6's staff UI extend it later).
local function isStaff(userId: number): boolean
	return userId == ownerId or table.find(A.Staff.userIds, userId) ~= nil
end

-- the cue among `cues` whose lower case is `word`
local function match(cues, word)
	for _, cue in cues do
		if string.lower(cue) == word then
			return cue
		end
	end
	return nil
end
local skyCues = {}
for _, seg in A.Segments do
	table.insert(skyCues, seg.from)
end
for _, cue in A.Cues do
	table.insert(skyCues, cue)
end

-- a chat command (server side, so Triggered carries the sender's TextSource): its first word after the alias, in
-- lower case, picks a cue among `cues`, set by `set` when the sender is staff
local function command(name, cues, set)
	local c = Instance.new("TextChatCommand")
	c.Name = "Dalbit_" .. name
	c.PrimaryAlias = A.Staff.commands[name]
	c.Triggered:Connect(function(source, text)
		if not isStaff(source.UserId) then
			return
		end
		local word = string.match(text, "^%S+%s+(%S+)")
		local cue = word and match(cues, string.lower(word))
		if cue then
			set(cue)
		end
	end)
	c.Parent = TextChatService
	table.insert(commands, c)
end
command("sky", skyCues, setCue)
command("rain", rainCues, setRainCue)
