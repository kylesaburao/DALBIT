-- The day's clock (phase 5d, a 24 h day in 20 minutes; docs/detail-notes/5d/time-of-day.md section 7), on the
-- server: it publishes Kit.Atmosphere and the context's sky values on ReplicatedStorage.SkySync (a Configuration),
-- keeps the one clock every client's SkyCycle runs from, plans the showers and takes the staff's cues. It never
-- touches Lighting or a part, so the saved place keeps today's look, Kit.Atmosphere.Keys.Golden, and neither
-- snapshot changes.
--
-- Published: SkySync carries Kit.Atmosphere.Client as attributes (same names and values), and Keys, Segments and
-- Sun as child Configurations of the same names: a nested table is a nested Configuration (a list's entries named
-- by their index) and each value an attribute of its own name. It also carries the floor heights from Plan in world
-- space, LowerTop (Plan.Z_LOWER_CEIL) and MainEye (Plan.Z_MAIN + Plan.AVATAR_H, a standing avatar's top, as Plan
-- has no eye height), between which SkyCycle blends the lower floor's exposure into the main floor's. Every value is
-- set before SkySync is parented, and every key is checked to carry Golden's groups and properties.
-- Moonrise (Kit.Atmosphere.Moonrise) and Moonset (its mirror about noon, by Sun) are child Configurations of early,
-- late and fade, all ClockTimes: the server turns fadeS into ClockTime at the pace of the segment each bracket falls
-- in. Cues (Kit.Atmosphere.Cues) and Panel
-- (Kit.Atmosphere.Panel) are child Configurations too, for the sky panel, and so is Interiors
-- (Kit.Atmosphere.Interiors), the interior zones SkyCycle darkens the ambient in; the staff's RemoteEvent
-- (Kit.Atmosphere.Staff.remote) is a child of SkySync (see Staff below).
-- For the sky clients (ReplicatedStorage.DalbitSky), four more Configurations, each with what the server derives:
--   City: ContextPlan.CITY (the city's lights), with Towers, one Configuration per skyline tower named as its
--     model, its tier an attribute (a tower not in it is the own tower), and Glow: the lit panels' night glow
--     (Context.Finish.NightGlow's Color, the Kit.Atmosphere.CityGlow keys' ClockTimes as from and to, and steps).
--     Each window is checked to end by the full_by key's ClockTime.
--   Clouds: ContextPlan.CLOUDS's look (the texture Kit.Detail.HAZE_TEXTURE, Colors as Color3 by key), and
--     Carriers: each bank's world CFrame (its look vector along Kit.Atmosphere.Wind, the puffs' drift), Size and
--     Rate.
--   Rain: Kit.Atmosphere.Rain (Drop's texture Kit.Detail.HAZE_TEXTURE), and Carriers derived from Plan, each with
--     its kind (Drop, Streak or Portal), world CFrame (its look vector the way its particles fly), Size and Rate at
--     full rain; a Portal carrier also its Speed and Lifetime. Drop: runs of Rain.Drop.run outside the main floor's
--     glass (the plate's edge Plan.GLASS_IN in, less the portal's span) and the lower floor's tinted runs
--     (Plan.TINTED_GLASS). Streak: strips round the plate's edge on Plan.Z_DECK_TOP, from Rain.Streak.out outside it
--     in to an inset on the sides the wind blows toward the plate, leaning Rain.Streak.lean toward the wind, so no
--     streak falls over the plate above Plan.Z_DECK_BOT (asserted). Portal: a strip outside each open end of the
--     portal under the soffit, slanting in so it lands Rain.Portal.reach in, its life the fall from Plan.Z_SOFFIT to
--     Plan.Z_MAIN, so each ends on the floor or within the main slab (asserted).
--   DayNight: Kit.Atmosphere.DayNight (the outdoor lights on the day) with `off` as Off, its Material by name, its
--     Color and its Reflectance; the street's hour is checked to be no earlier than City's full_by key, so the city wakes down to the
--     street.
--
-- The clock: CycleStart is workspace:GetServerTimeNow() at start (the cycle at Golden, its first key), so a client's
-- place in the day is the server time since CycleStart, modulo the period (the Segments' seconds, which loop with
-- no break): the same for every player and a late joiner, with nothing sent per frame. The segments are asserted
-- to loop and their keys' ClockTimes to go once round the day.
--
-- Cues: the Cue attribute is the staff override. The server turns each new value into the clock attribute HoldAt,
-- which with CycleStart is all SkyCycle reads for the clock:
--   Cycle (the default): the automatic day on the shared clock from CycleStart; from a jump, back to where the
--     cycle stands now. CycleStart is set once, at start, so every Cycle rejoins the same clock.
--   Sunrise, Noon, Golden, Sunset, Blue, Night (Kit.Atmosphere.Jumps, each a key): go to that key and hold it
--     (HoldAt, the key's start in the cycle) until the next cue.
-- Each applied cue sets CueFrom (where the cycle stood just before it) and CueAt (the server time), and each client
-- eases from the look it showed to the new one over Kit.Atmosphere.Client.Ease seconds. An unknown value is put back.
--
-- Rain: RainStart and RainEnd (server times) are the shower in force; ReplicatedStorage.DalbitSky.RainLevel turns
-- them into the level every reader uses. RainCue (Rain.Cues) is the staff's rain override:
--   Auto (the default): at each cycle's start the server rolls Rain.chance; a shower lasts Rain.length, starts
--     fading in no earlier than the Rain.night `from` key and is dry (RainEnd + outS) by its `to` key, so it falls
--     only at night (the longest is asserted to fit). While a jump holds the sky none falls.
--   On: rain from now, with no end, held or not, until another rain cue.
--   Off: dry, and this cycle's planned shower is dropped.
-- Every Rain.tick seconds and on every cue the server reconciles RainStart and RainEnd with what should be falling,
-- rewriting them only so the level carries on from where it is: a stop fades out from the level shown, a start
-- fades in from it, and a shower still to come waits until the last has dried.
--
-- Staff (Kit.Atmosphere.Staff): isStaff(player), the one check, passes the place's owner (game.CreatorId when a
-- user created it; the group's owner when a group did) and any member of the community Staff.group
-- (Player:IsInGroup, kept per player for the session once it answers; a failed call passes no one and is asked
-- again next time). Each player's Staff.attribute is set true once they pass, for their client's sky panel
-- (ReplicatedStorage.DalbitSky.SkyPanel); a failed check at join is retried every Staff.retry seconds while they
-- stay. Two ways in, both through one `request(player, attribute, value)`: the panel fires SkySync's RemoteEvent
-- Staff.remote with ("Cue", a sky cue), ("RainCue", a rain cue) or ("Teleport", a floor key of Panel.Teleports), and
-- the chat commands (TextChatCommands under TextChatService, Staff.commands) "/sky
-- sunrise|noon|golden|sunset|blue|night|cycle", "/rain auto|on|off" and "/tp g|150|151|181", case-insensitive. A
-- request is dropped unless both are strings, it comes Staff.gap seconds or more after that player's last, the
-- player is staff and the value is one of that attribute's cues; then setCue, setRainCue or teleport.
-- The teleport (to Kit.Lifts.Floors[key].teleport, on that floor's lift lobby floor just outside the west bank's
-- doors) is refused while the player's Kit.Lifts.PlayerAttribute (LiftCar) is set, while their Humanoid is seated
-- (SeatPart), without a living character, or while their last teleport is still under way. Otherwise the server fires
-- Staff.remote back at the player with ("Fade", "Out"), and their SkyPanel fades the screen to black over
-- Panel.TeleportFadeOut; it waits that long, checks again, streams the spot in (RequestStreamAroundAsync), stands
-- the character's root on it (PivotTo, facing into the lobby), and fires ("Fade", "In") whatever happened, so the
-- screen comes back over Panel.TeleportFadeIn. A refusal fires nothing.
-- The staff tools (phase 5q, README section 15), through the same `request` and its checks, each value read by
-- ServerScriptService.DalbitSky.StaffRules (anything it can't read is dropped): ("Music", "<zone> Skip|Pause|Resume"
-- or "<zone> Pick <key>", a Kit.Sound.Staff zone and a key on its list in force) calls the zone playlists' module
-- (ServerScriptService.DalbitSound.Playlists; nothing where it is absent); ("Crowd", Low|Normal|Busy) writes the
-- crowd level's attribute on ReplicatedStorage.<Kit.Npc.Crowd folder>.<name>, which the NPCs' server makes and owns
-- (nothing where it is absent), ending the event mode first while it is on (StaffRules.crowd: what it kept is put
-- back, with the crowd at that level), so the levels and the event are one choice; ("Banner", text) folds the text onto one line of at most Banner.Max characters,
-- filters it for broadcast (TextService:FilterStringAsync, then GetNonChatStringForBroadcastAsync) and sets SkySync's
-- BannerText and BannerAt, which every client's Banner shows; a filter that fails refuses it. ("Event", On|Off) is the
-- event mode (Kit.Atmosphere.Event): on, it keeps what is in force (the sky cue, the Kit.Sound.Party zones' lists, the
-- crowd level and ServerStorage.<Kit.Npc.Event folder>'s Event) and sets the sky cue to Event.sky, those zones to
-- their party lists, the crowd to Event.crowd and the club's Event true; off, it puts back what it kept. SkySync's
-- Event is true while it is on. The chat commands "/music hall skip", "/music eclipse pick dark techno" (a zone by
-- key or label, a track by key or title), "/crowd busy", "/banner <text>" and "/event [on|off]" ("/event" alone flips
-- it) go through the same request. ("Visit", key) is the STAFF panel's VISIT row (phase 6b2, decision 70): key one of
-- the Panel's VisitKeys (RANDOM, UNBROKEN or a star's id), handed to the celebrity visits' runtime
-- (ServerScriptService.DalbitCeleb.Celeb's visit: a visit starts, or the one in goes home; nothing where it is
-- absent); "/visit <key or chip label>" (StaffRules.chatVisit: "/visit seoah", "/visit random") the same.
-- Event nights (Kit.Atmosphere.EventNights): nights follow the sky (ReplicatedStorage.DalbitSky.NightCount). The
-- server counts a night each time the sky goes from day to night (Kit.Atmosphere.Night's from key): the cycle running
-- into it, a jump into it, or a hold's release into it; a hold stops the count, and a move within the night or the day
-- counts none. While a staff event holds its own sky (Event.sky; NightCount.onClock) the count runs on the clock
-- instead, as if the sky had cycled, and no night step is taken: an event night wholly inside it is counted and folded
-- into it, and when it ends inside an event night that night's own event takes over at the next step. Each server
-- counts from its own start, and publishes the count and whether its place is dark on SkySync (EventNights'
-- CountAttribute and DarkAttribute), following it at each cue, each change of the event mode and every
-- EventNights.tick seconds, when it also takes StaffRules.nightEvent's step on NightCount.night. At an event night's
-- dusk the event mode goes on by itself (the sky cue left as it is) or takes over a staff event already on whose sky
-- runs, and the server publishes
-- EventNights.Banner as BannerText and BannerAt, as a staff banner (the text is Kit's own, so it isn't filtered). When
-- the sky leaves that night (its dawn, or a jump into the day) the event ends; held in the night it goes on. While
-- that event runs SkySync's EventNights.LockAttribute is true and the requests named in EventNights.Locks (Crowd and
-- Event) are refused (StaffRules.refused), dropped as any other refusal; the STAFF panel shows the lock from the
-- attribute and LockReason on its Panel (EventNights' LockAttribute and LockReason). Sky cues are never locked.
-- Nothing the client sends is trusted. Setting Cue or RainCue in Studio's server view does the same for tests.
-- Destroying this script removes SkySync (its RemoteEvent with it), the commands and the players' Staff.attribute.
-- Script at ServerScriptService.DalbitSky.Sky. Mirror of studio/sky/Sky.server.luau in the project folder.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")

local DalbitBuild = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(DalbitBuild:WaitForChild("Kit"))
local Plan = require(DalbitBuild:WaitForChild("Plan"))
local DalbitContext = ServerStorage:WaitForChild("DalbitContext")
local CP = require(DalbitContext:WaitForChild("ContextPlan"))
local Context = require(DalbitContext:WaitForChild("Context"))
local rainLevel = require(ReplicatedStorage:WaitForChild("DalbitSky"):WaitForChild("RainLevel"))
local NightCount = require(ReplicatedStorage:WaitForChild("DalbitSky"):WaitForChild("NightCount"))
local StaffRules = require(script.Parent:WaitForChild("StaffRules"))

local A = Kit.Atmosphere
local R = A.Rain
local DAY = A.Sun.day -- hours in ClockTime's loop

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

-- each segment's start, seconds into the cycle, by its `from` key; period: the segments' whole length. The segments
-- loop: each starts where the last ended, the last ends where the first starts.
local keyAt, period = {}, 0
for i, seg in A.Segments do
	assert(A.Keys[seg.from] and A.Keys[seg.to], "Kit.Atmosphere.Segments: a key is missing")
	local nextSeg = A.Segments[i % #A.Segments + 1]
	assert(seg.to == nextSeg.from, "Kit.Atmosphere.Segments: " .. seg.to .. " doesn't lead on to " .. nextSeg.from)
	keyAt[seg.from] = period
	period += seg.seconds
end
-- the hours from ClockTime a forward to b, through midnight
local function ahead(a, b)
	return (b - a) % DAY
end
-- the ClockTimes round the day add up to one day, so each segment runs forward
local hours = 0
for _, seg in A.Segments do
	hours += ahead(A.Keys[seg.from].ClockTime, A.Keys[seg.to].ClockTime)
end
assert(math.abs(hours - DAY) < 1e-6, "Kit.Atmosphere.Segments: the keys' ClockTimes don't go once round the day")

-- The moonrise and its mirror, the moonset, in ClockTime: each bracket, and fadeS seconds turned into ClockTime at
-- the pace of the segment the bracket falls in, every fade inside that segment (so a jump to its keys never lands
-- in one).
local function bracket(name, early, late)
	for _, seg in A.Segments do
		local c0 = A.Keys[seg.from].ClockTime
		local span = ahead(c0, A.Keys[seg.to].ClockTime)
		local a, b = ahead(c0, early), ahead(c0, late)
		if a <= b and b <= span then
			local fade = A.Moonrise.fadeS * span / seg.seconds
			assert(a - fade >= 0 and b + fade <= span,
				"Kit.Atmosphere.Moonrise: the " .. name .. "'s fade reaches past the " .. seg.from .. " to " .. seg.to
					.. " segment")
			return { early = early, late = late, fade = fade }
		end
	end
	error("Kit.Atmosphere.Moonrise: the " .. name .. "'s bracket falls in no one segment")
end
local moonrise = bracket("moonrise", A.Moonrise.early, A.Moonrise.late)
local sun = A.Sun
local moonset = bracket("moonset", sun.rise + sun.set - A.Moonrise.late, sun.rise + sun.set - A.Moonrise.early)

-- the night, seconds into the cycle: a shower fades in from its start at the earliest and is dry by its end; the
-- longest must fit
local night = R.night
assert(keyAt[night.from] and keyAt[night.to] and keyAt[night.from] < keyAt[night.to],
	"Kit.Atmosphere.Rain.night: its keys don't run forward within the cycle")
local rainFrom, rainBy = keyAt[night.from], keyAt[night.to]
assert(rainFrom + R.length.max + R.outS <= rainBy, "Kit.Atmosphere.Rain: the longest shower doesn't fit the night")
-- the event nights' dusk and dawn, seconds into the cycle
local EN = A.EventNights
local cyclePeriod, dusk, dawn = NightCount.cycle(A)
assert(cyclePeriod == period and dusk == keyAt[A.Night.from] and dawn == keyAt[A.Night.to],
	"NightCount.cycle doesn't read Kit.Atmosphere's cycle as the server does")
assert(dusk and dawn and dusk < dawn, "Kit.Atmosphere.Night: its keys don't run forward within the cycle")
-- the staff event's held sky is in the night, so an event night held there keeps going
assert(NightCount.dark(keyAt[A.Event.sky], period, dusk, dawn), "Kit.Atmosphere.Event.sky: its key isn't in the night")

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
-- the lit panels' night glow: Context.Finish.NightGlow's colour, taken from the CityGlow keys' ClockTimes
do
	local g = A.CityGlow
	local from, to = A.Keys[g.from], A.Keys[g.to]
	assert(from and to and from.ClockTime < to.ClockTime, "Kit.Atmosphere.CityGlow: its keys don't run forward")
	city.Glow = { Color = Context.Finish.NightGlow[2], from = from.ClockTime, to = to.ClockTime, steps = g.steps }
end

-- ---------------------------------------------------------------- the outdoor lights on the day
local dayNight
do
	local DN = A.DayNight
	assert(DN.kinds[DN.street] >= fullBy.ClockTime,
		"Kit.Atmosphere.DayNight: the street lights before ContextPlan.CITY." .. city.full_by)
	dayNight = { tag = DN.tag, attribute = DN.attribute, kinds = DN.kinds, sound = DN.sound, fade = DN.fade,
		Off = { Material = DN.off[1].Name, Color = DN.off[2], Reflectance = DN.off.Reflectance or 0 } }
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

	-- half the world height a box of `size` spans at rotation `cf` (world up is +Y, Kit.world)
	local function rise(cf, size)
		return (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y
			+ math.abs(cf.LookVector.Y) * size.Z) / 2
	end
	-- studs the asserts below allow for rounding: the insets and the portal's life are solved so their worst corners
	-- end exactly on the line, and Vector3 and CFrame hold float32 (about 3e-5 at the plate's coordinates)
	local EPS = 1e-3
	-- a box's eight corners in world space
	local function corners(cf, size)
		local out = {}
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					table.insert(out, cf:PointToWorldSpace(size * Vector3.new(sx, sy, sz) / 2))
				end
			end
		end
		return out
	end

	-- Streak strips round the plate's edge, cut along the edge into pieces of at most St.run. Each is a box square
	-- to the fall, lifted to sit on the deck top (the tilt lifts its far corners: `rise`, for the largest piece), and
	-- runs from St.out outside its edge in to `inset` outside it. A streak drifts tan(lean) studs along the wind per
	-- stud of fall, so across an edge it moves `slope` studs toward the plate per stud (the wind's share across the
	-- edge toward the plate, 0 where it blows away): `inset` is the least for which the box's worst corner, at its
	-- start and where it reaches Plan.Z_DECK_BOT, stays on or outside the plate's edge (asserted after). Below the
	-- deck bottom the own tower's curtain wall (Context.ownTower, opaque) hides any that drift on into it.
	local lean = math.rad(St.lean)
	local fall = (down * math.cos(lean) + wind * math.sin(lean)).Unit
	local o = St.out
	local largest = Vector3.new(St.run, o, St.depth)
	-- each edge: its outward plan normal and the axis its pieces run along
	local edges = {
		S = { n = { 0, -1 }, along = alongX },
		N = { n = { 0, 1 }, along = alongX },
		W = { n = { -1, 0 }, along = alongY },
		E = { n = { 1, 0 }, along = alongY },
	}
	for name, e in edges do
		local rot = frame(Vector3.zero, fall, e.along)
		local m = worldDir(-e.n[1], -e.n[2], 0) -- across the edge toward the plate
		local slope = math.tan(lean) * math.max(0, wind:Dot(m))
		e.rise = rise(rot, largest)
		-- how far in a box axis reaches toward the plate per stud of half size, at its start or at the deck bottom
		local function k(axis)
			return math.max(math.abs(axis:Dot(m)), math.abs(axis:Dot(m) + slope * axis.Y))
		end
		local kR, kU, kB = k(rot.RightVector), k(rot.UpVector), k(rot.LookVector)
		-- the middle sits (inset + o) / 2 out; the worst corner (piece St.run, width o - inset) reaches in by
		-- (St.run * kR + (o - inset) * kU + St.depth * kB) / 2, and the fall from the middle to the deck bottom by
		-- slope * (its height above it): solved for inset
		local fallZ = Plan.Z_DECK_TOP + e.rise - Plan.Z_DECK_BOT
		e.inset = math.max(0, (St.run * kR + St.depth * kB + 2 * slope * fallZ - o * (1 - kU)) / (1 + kU))
		assert(e.inset < o, "Kit.Atmosphere.Rain.Streak.out: no " .. name .. " strip left past the upwind inset")
	end
	local S, N, W, E = edges.S, edges.N, edges.W, edges.E
	-- plan rects {x0, y0, x1, y1}: the south and north strips take the corners; the west and east run between them
	for _, s in {
		{ S, -o, -o, PLATE + o, -S.inset }, { N, -o, PLATE + N.inset, PLATE + o, PLATE + o },
		{ W, -o, -S.inset, -W.inset, PLATE + N.inset }, { E, PLATE + E.inset, -S.inset, PLATE + o, PLATE + N.inset },
	} do
		local e = s[1]
		local x0, y0, x1, y1 = s[2], s[3], s[4], s[5]
		local alongLong = e.along == alongX
		local a0, a1 = if alongLong then x0 else y0, if alongLong then x1 else y1
		local mid = if alongLong then (y0 + y1) / 2 else (x0 + x1) / 2
		local width = if alongLong then y1 - y0 else x1 - x0
		pieces(a0, a1, St.run, function(a, len)
			local z = Plan.Z_DECK_TOP + e.rise
			local pos = if alongLong then Kit.world(a, mid, z) else Kit.world(mid, a, z)
			table.insert(rain.Carriers, {
				kind = "Streak",
				CFrame = frame(pos, fall, e.along),
				Size = Vector3.new(len, width, St.depth),
				Rate = St.rate * len * width,
			})
		end)
	end
	-- no streak's start, nor where it reaches the deck bottom, is over the plate: on one side of it, both are outside
	local bottomY = Kit.world(0, 0, Plan.Z_DECK_BOT).Y
	local function outside(p)
		local x, y = p.X, -p.Z -- plan x, y (Kit.world)
		return { -x, x - PLATE, -y, y - PLATE }
	end
	for _, c in rain.Carriers do
		if c.kind == "Streak" then
			for _, p in corners(c.CFrame, c.Size) do
				local q = p + fall * ((p.Y - bottomY) / -fall.Y)
				local op, oq, clear = outside(p), outside(q), -math.huge
				for i = 1, 4 do
					clear = math.max(clear, math.min(op[i], oq[i]))
				end
				assert(clear >= -EPS, "DalbitSky: a rain streak falls over the plate above the deck bottom")
			end
		end
	end

	-- A strip outside each open end of the portal, its box's top at the soffit, slanting in: a streak falling the
	-- floor-to-soffit `height` travels Po.reach in, and lives that fall, so each ends on the floor or within the
	-- main slab below it (asserted).
	local height = Plan.Z_SOFFIT - Plan.Z_MAIN
	local across = Po.speed * Po.reach / height -- studs/s in, so a streak falling `height` travels `reach` in
	local spanX = Plan.PORTAL_X1 - Plan.INT_X
	for _, e in { { 0, 1 }, { PLATE, -1 } } do
		local edge, inward = e[1], e[2]
		local dir = (down * Po.speed + worldDir(0, inward, 0) * across)
		local size = Vector3.new(spanX, Po.depth, St.depth)
		local up = rise(frame(Vector3.zero, dir.Unit, alongX), size)
		local c = {
			kind = "Portal",
			CFrame = frame(Kit.world((Plan.INT_X + Plan.PORTAL_X1) / 2, edge - inward * Po.depth / 2,
				Plan.Z_SOFFIT - up), dir.Unit, alongX),
			Size = size,
			Rate = Po.rate * spanX * Po.depth,
			Speed = dir.Magnitude,
			Lifetime = height / Po.speed,
		}
		for _, p in corners(c.CFrame, c.Size) do
			local z = p.Y - origin.Y - height -- plan z at the end of its life
			assert(z <= Plan.Z_MAIN + EPS and z >= Plan.Z_LOWER_CEIL,
				"DalbitSky: a portal streak ends above the floor or below the main slab")
		end
		table.insert(rain.Carriers, c)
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
fill(config, {
	Keys = A.Keys, Segments = A.Segments, City = city, Clouds = clouds, Rain = rain,
	Cues = A.Cues, Panel = A.Panel, Moonrise = moonrise, Moonset = moonset, Sun = sun, DayNight = dayNight,
	Interiors = A.Interiors,
	Banner = A.Banner,
})

-- the server's own attributes, each named in Kit.Atmosphere.Attributes
local function put(name, value)
	assert(A.Attributes[name], "SkySync: " .. name .. " isn't in Kit.Atmosphere.Attributes")
	config:SetAttribute(name, value)
end
-- world heights: only the plan z matters, so the plan x and y are the origin's
put("LowerTop", Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y)
put("MainEye", Kit.world(0, 0, Plan.Z_MAIN + Plan.AVATAR_H).Y)

-- ---------------------------------------------------------------- the clock and the cues
local start = workspace:GetServerTimeNow() -- fixed: the shared clock every Cycle runs on
local holdAt = nil -- seconds into the cycle while a jump holds it
local applied = A.Cues.cycle -- the cue in force
put("CycleStart", start)
put("Cue", applied)

-- seconds into the cycle at server time `now`
local function position(now)
	return NightCount.at(holdAt, start, now, period)
end

-- the event mode: what it kept while on, who started it (StaffRules.AUTO or STAFF) and the last event night it took
local mode = { kept = nil, source = nil, night = nil }

-- the night count (NightCount): the dusks passed since the start, on the sky, or on the clock while a staff event
-- holds its own sky (NightCount.onClock, on what SkySync publishes: Event, EventLocked and Cue)
local nights = NightCount.new(position(start))
local function onClock()
	return NightCount.onClock(mode.kept ~= nil, mode.source == StaffRules.AUTO, applied, A.Event.sky)
end
-- follow the count to `now`, counting a dusk its place passed, and publish the count and whether its place is dark
local function follow(now)
	local at = NightCount.follow(nights, position(now), NightCount.at(nil, start, now, period), onClock(), period, dusk,
		dawn)
	put(EN.CountAttribute, nights.count)
	put(EN.DarkAttribute, NightCount.dark(at, period, dusk, dawn))
end
follow(start)

-- the sky cues: the Jumps (each a key), then the others
local skyCues = {}
for _, key in A.Jumps do
	assert(keyAt[key], "Kit.Atmosphere.Jumps: " .. key .. " starts no segment")
	table.insert(skyCues, key)
end
for _, cue in A.Cues do
	table.insert(skyCues, cue)
end
local function known(cue)
	return table.find(skyCues, cue) ~= nil
end

-- The staff override's one entry point for the sky: `request` below calls it once the sender and the cue pass.
-- The Cue handler below applies the cue.
local function setCue(cue)
	put("Cue", cue)
end

local function apply(cue)
	local now = workspace:GetServerTimeNow()
	follow(now) -- the cycle's running up to the jump
	local from = position(now)
	if cue == A.Cues.cycle then
		holdAt = nil
	else
		holdAt = keyAt[cue]
	end
	applied = cue
	put("HoldAt", holdAt)
	put("CueFrom", from)
	put("CueAt", now)
	follow(now) -- the jump
end

-- ---------------------------------------------------------------- the showers
local rainCues = { R.Cues.auto, R.Cues.on, R.Cues.off }
local rainCue = R.Cues.auto -- the rain cue in force
local planned = nil -- this cycle's shower, seconds into the cycle ({from, to}), or false for a dry cycle
local plannedFor = nil -- the cycle (start .. ":" .. its count) it was rolled for
local rng = Random.new()
put("RainCue", rainCue)

-- the cycle running at `now`: its count since CycleStart, and its key (start .. ":" .. that count) for plannedFor
local function cycleAt(now)
	local n = (now - start) // period
	return n, start .. ":" .. n
end

-- the shower that should be in force at `now`: {s, e} in server time (e nil: no end), or nil for dry
local function wanted(now)
	if rainCue == R.Cues.off then
		return nil
	elseif rainCue == R.Cues.on then
		return { s = now, e = nil }
	elseif holdAt then
		return nil
	end
	local n, cycle = cycleAt(now)
	if cycle ~= plannedFor then
		plannedFor = cycle
		planned = false
		if rng:NextNumber() < R.chance then
			local len = rng:NextNumber(R.length.min, R.length.max)
			local from = rng:NextNumber(rainFrom, rainBy - R.outS - len)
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
	if cue == R.Cues.off then
		-- this cycle's shower is dropped: the cycle counts as rolled dry, so Auto later in it doesn't roll again
		planned = false
		plannedFor = select(2, cycleAt(workspace:GetServerTimeNow()))
	end
	reconcile()
end)

-- the sky panel's way in: a child of SkySync, so it goes with it (SkyRead skips it); connected under staff, below
local remote = Instance.new("RemoteEvent")
remote.Name = A.Staff.remote
remote.Parent = config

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
	for _, p in Players:GetPlayers() do
		p:SetAttribute(A.Staff.attribute, nil)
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
		warn("DalbitSky: the creating group's owner couldn't be read; staff is the members of Kit.Atmosphere.Staff.group")
	end
end

-- each player's answer from the group service (true or false), kept for the session; none until it answers
local member = {}
-- each player's last request (os.clock), for Staff.gap
local last = {}
-- the players whose teleport is under way (from the fade out to the fade in)
local moving = {}
-- the players whose group check has failed and been warned of (once each, though it is retried)
local warned = {}
Players.PlayerRemoving:Connect(function(player)
	member[player] = nil
	last[player] = nil
	moving[player] = nil
	warned[player] = nil
end)

-- The one staff check: the owner, or a member of Staff.group. Yields while the group service answers; nil when it
-- couldn't (no access this time, asked again next time).
local function isStaff(player): boolean?
	if player.UserId == ownerId then
		return true
	end
	if member[player] == nil then
		local ok, inGroup = pcall(player.IsInGroup, player, A.Staff.group)
		if not ok then
			if not warned[player] and player.Parent then
				warned[player] = true
				warn("DalbitSky: the group check for " .. player.Name .. " failed (retrying): " .. tostring(inGroup))
			end
			return nil
		end
		if not player.Parent then
			return inGroup -- left while it was asked: nothing to keep
		end
		member[player] = inGroup
	end
	return member[player]
end

-- isStaff, and on a pass the player's Staff.attribute, so their client shows the panel
local function mark(player): boolean?
	local staff = isStaff(player)
	if staff then
		player:SetAttribute(A.Staff.attribute, true)
	end
	return staff
end

-- check each joining player (and those already in), again every Staff.retry seconds while the service fails
local function joined(player)
	while player.Parent and config.Parent and mark(player) == nil do
		task.wait(A.Staff.retry)
	end
end
Players.PlayerAdded:Connect(joined)
for _, p in Players:GetPlayers() do
	task.spawn(joined, p)
end

-- ---------------------------------------------------------------- the staff teleport
local L = Kit.Lifts
local floors = string.split(A.Panel.Teleports, ",") -- the floor keys a teleport may name
local into = Kit.world(L.Teleport.toward, 0, 0) - Kit.world(0, 0, 0) -- the way a landed teleporter faces

-- the player's Humanoid and root while they may teleport: alive, not seated and not in a lift car; else nil
local function free(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not root or humanoid.Health <= 0 or humanoid.SeatPart or player:GetAttribute(L.PlayerAttribute) ~= nil then
		return nil
	end
	return humanoid, root
end

-- fire the fade at the player's screen while they are still here
local function fade(player, way)
	if player.Parent then
		remote:FireClient(player, "Fade", way)
	end
end

-- The teleport (request's entry point for "Teleport"): to floor's spot behind the screen's fade. Yields.
local function teleport(floor, player)
	if moving[player] or not free(player) then
		return
	end
	moving[player] = true
	fade(player, "Out")
	task.wait(A.Panel.TeleportFadeOut)
	local spot = L.Floors[floor].teleport
	pcall(player.RequestStreamAroundAsync, player, spot)
	local humanoid, root = free(player)
	if humanoid and player.Parent then
		local character = player.Character
		-- the root stands HipHeight and half its height over the floor; the model pivots so the root lands there
		local at = CFrame.lookAt(spot, spot + into) + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
		character:PivotTo(at * root.CFrame:ToObjectSpace(character:GetPivot()))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	fade(player, "In")
	moving[player] = nil
end

-- ---------------------------------------------------------------- the staff's music, crowd, banner, event and visits
local P, M, E, B = A.Panel, Kit.Sound.Staff, A.Event, A.Banner
local CROWD = Kit.Npc.Crowd
local CLUB = Kit.Npc.Event

-- the zone playlists' module (ServerScriptService.DalbitSound.Playlists), found on first use; nil where it is absent,
-- and every music request with it
local function playlists()
	local folder = ServerScriptService:FindFirstChild("DalbitSound")
	local module = folder and folder:FindFirstChild("Playlists")
	return module and require(module)
end

-- a zone's list in force, for a pick's key
local function listOf(zone)
	local pl = playlists()
	return pl and pl.list(zone)
end

-- The music verbs (request's entry point for "Music"): skip, pause, resume or pick on a staff zone (Kit.Sound.Staff)
local function music(value)
	local pl = playlists()
	local zone, verb, key = StaffRules.music(value, M.zones, M.verbs, listOf)
	if pl and zone then
		pl[verb](zone, key)
	end
end

-- the crowd level's Configuration (Kit.Npc.Crowd), the NPCs' server's: written here, never made
local function crowdConfig()
	local folder = ReplicatedStorage:FindFirstChild(CROWD.folder)
	return folder and folder:FindFirstChild(CROWD.name)
end
local crowdLevels = string.split(P.CrowdLevels, ",")

-- The crowd level (request's entry point for "Crowd"): one of the panel's levels, where the NPCs' server keeps it
local function setCrowd(level)
	local c = crowdConfig()
	if c then
		c:SetAttribute(CROWD.attribute, level)
	else
		warn("DalbitSky: no " .. CROWD.folder .. "." .. CROWD.name .. " to set the crowd level on")
	end
end

-- show `text` (already fit to show) on every client's Banner from now
local function publishBanner(text)
	put("BannerText", text)
	put("BannerAt", workspace:GetServerTimeNow())
end

-- The banner (request's entry point for "Banner"): the sender's text filtered for broadcast (TextService), then set on
-- SkySync with the time, for every client's Banner. A filter that fails refuses it. Yields.
local function banner(text, player)
	local line = StaffRules.banner(text, B.Max)
	if not line then
		return
	end
	local ok, result = pcall(TextService.FilterStringAsync, TextService, line, player.UserId,
		Enum.TextFilterContext.PublicChat)
	local shown
	if ok then
		ok, shown = pcall(result.GetNonChatStringForBroadcastAsync, result)
	end
	if not ok or type(shown) ~= "string" or shown == "" then
		warn("DalbitSky: the banner from " .. player.Name .. " could not be filtered; not shown")
		return
	end
	publishBanner(shown)
end

-- the club's state folder (Kit.Npc.Event), the NPCs' servers': written here, never made
local function clubState()
	return ServerStorage:FindFirstChild(CLUB.folder)
end

-- what is in force, for the event mode (StaffRules.event)
local function inForce()
	local lists = {}
	for zone in Kit.Sound.Party do
		lists[zone] = listOf(zone)
	end
	local c, club = crowdConfig(), clubState()
	return {
		sky = applied,
		crowd = c and c:GetAttribute(CROWD.attribute),
		lists = lists,
		club = club ~= nil and club:GetAttribute(CLUB.event) == true,
	}
end

-- put a state in force (each part only where its owner is running)
local function enforce(state)
	if state.sky ~= applied then
		setCue(state.sky)
	end
	local pl = playlists()
	for zone, keys in state.lists do
		if pl then
			pl.setList(zone, keys)
		end
	end
	if state.crowd then
		setCrowd(state.crowd)
	end
	local club = clubState()
	if club then
		club:SetAttribute(CLUB.event, state.club == true)
	end
end

-- put a step's state in force and publish the mode; the count followed up to it by the mode in force, and again by
-- the new one (a staff event's own hold puts it on the clock, its end back on the sky)
local function step(state, new)
	local now = workspace:GetServerTimeNow()
	follow(now)
	mode = new
	if state then
		enforce(state)
	end
	put("Event", mode.kept ~= nil)
	put(EN.LockAttribute, mode.source == StaffRules.AUTO)
	follow(now)
end

-- The event mode (request's entry point for "Event"): E.on or E.off
local function event(value)
	step(StaffRules.staffEvent(value == E.on, mode, inForce(), E, Kit.Sound.Party))
end
step(nil, mode)

-- the event nights' banner: Kit's own text, fit to show
local nightBanner = StaffRules.banner(EN.Banner, B.Max)
assert(nightBanner == EN.Banner, "Kit.Atmosphere.EventNights.Banner: not one line of at most Banner.Max characters")

-- the clock's step, every EventNights.tick seconds; none while a staff event holds its own sky, so an event night
-- wholly inside it is counted and folded into it, and its release into an event night takes that night's own step
local function nightStep()
	local now = workspace:GetServerTimeNow()
	follow(now)
	if onClock() then
		return
	end
	local night = NightCount.night(nights.count, position(now), period, dusk, dawn, EN.Cadence)
	local state, new, dusked = StaffRules.nightEvent(night, mode, inForce(), E, Kit.Sound.Party)
	if state or new ~= mode then
		step(state, new)
	end
	if dusked then
		publishBanner(nightBanner)
	end
end
task.spawn(function()
	while config.Parent do
		nightStep()
		task.wait(EN.tick)
	end
end)

-- The crowd level (request's entry point for "Crowd"): while the event mode is on it ends it first, putting back what
-- it kept (the sky, the party zones' lists, the club) with the crowd at `level` (StaffRules.crowd), so LOW, NORMAL,
-- BUSY and EVENT are one choice. Nothing while an event night's lock holds (StaffRules.staffCrowd)
local function crowd(level)
	local ok, restore, new = StaffRules.staffCrowd(level, mode)
	if not ok then
		return
	elseif restore then
		step(restore, new)
	else
		setCrowd(level)
	end
end

-- the celebrity visits' runtime (ServerScriptService.DalbitCeleb.Celeb), found on first use; nil where it is absent,
-- and every visit request with it
local celebModule = nil
local function celeb()
	if celebModule == nil then
		local folder = ServerScriptService:FindFirstChild("DalbitCeleb")
		local module = folder and folder:FindFirstChild("Celeb")
		if not module then
			return nil
		end
		local ok, m = pcall(require, module)
		if not ok then
			warn("Sky: the celebrity visits: " .. tostring(m))
		end
		celebModule = if ok then m else false
	end
	return celebModule or nil
end
local visitKeys, visitLabels = string.split(P.VisitKeys, ","), string.split(P.VisitLabels, ",")

-- The VISIT row (request's entry point for "Visit"): RANDOM, a group's key or a star's id, to the runtime's visit
local function visit(key)
	local c = celeb()
	if c then
		c.visit(key)
	end
end

-- what a request may set: SkySync's attribute, the teleport or a staff tool; `ok` reads a request's value (nil if it
-- isn't one), `chat` a chat command's words after its alias, and `set` is the one entry point that takes it (with the
-- requesting player)
local function cues(list)
	return function(value)
		return StaffRules.cue(list, value)
	end, function(rest)
		return StaffRules.word(list, rest)
	end
end
local targets = {}
targets.Cue = { set = setCue }
targets.Cue.ok, targets.Cue.chat = cues(skyCues)
targets.RainCue = { set = setRainCue }
targets.RainCue.ok, targets.RainCue.chat = cues(rainCues)
targets.Teleport = { set = teleport }
targets.Teleport.ok, targets.Teleport.chat = cues(floors)
targets.Crowd = { set = crowd }
targets.Crowd.ok, targets.Crowd.chat = cues(crowdLevels)
targets.Music = {
	set = music,
	ok = function(value)
		return if StaffRules.music(value, M.zones, M.verbs, listOf) then value else nil
	end,
	chat = function(rest)
		return StaffRules.chatMusic(rest, M.zones, M.labels, M.verbs, listOf, P.TrackTitles)
	end,
}
targets.Banner = {
	set = banner,
	ok = function(value)
		return StaffRules.banner(value, B.Max)
	end,
	chat = function(rest)
		return StaffRules.banner(rest, B.Max)
	end,
}
targets.Event = { set = event }
targets.Event.ok = cues({ E.on, E.off })
targets.Visit = {
	set = visit,
	ok = function(value)
		return StaffRules.cue(visitKeys, value)
	end,
	chat = function(rest)
		return StaffRules.chatVisit(rest, visitKeys, visitLabels)
	end,
}
-- "/event" alone flips it
targets.Event.chat = function(rest)
	return StaffRules.word({ E.on, E.off }, rest) or (if mode.kept then E.off else E.on)
end

-- The one way a player's request is applied (the panel's remote and the chat commands): both values strings, the
-- attribute a target and the value one its `ok` reads, Staff.gap or more since the player's last request, and the
-- player staff, and the request not refused by an event night's lock (StaffRules.refused). Anything else is dropped
-- without a word.
local function request(player, attribute, value)
	if type(attribute) ~= "string" or type(value) ~= "string" then
		return
	end
	local target = targets[attribute]
	value = target and target.ok(value)
	if not value then
		return
	end
	local now = os.clock()
	if last[player] and now - last[player] < A.Staff.gap then
		return
	end
	last[player] = now
	if mark(player) and not StaffRules.refused(attribute, mode, EN) then
		target.set(value, player)
	end
end
remote.OnServerEvent:Connect(request)
for _, name in EN.Locks do
	assert(targets[name], "Kit.Atmosphere.EventNights.Locks: no staff request " .. name)
end

-- a chat command (server side, so Triggered carries the sender's TextSource): its words after the alias, read by
-- `attribute`'s target's `chat`, requested as the sender
local function command(name, attribute)
	local c = Instance.new("TextChatCommand")
	c.Name = "Dalbit_" .. name
	c.PrimaryAlias = A.Staff.commands[name]
	c.Triggered:Connect(function(source, text)
		local player = Players:GetPlayerByUserId(source.UserId)
		local value = targets[attribute].chat(string.match(text, "^%S+%s*(.-)$") or "")
		if player and value then
			request(player, attribute, value)
		end
	end)
	c.Parent = TextChatService
	table.insert(commands, c)
end
command("sky", "Cue")
command("rain", "RainCue")
command("tp", "Teleport")
command("music", "Music")
command("crowd", "Crowd")
command("banner", "Banner")
command("event", "Event")
command("visit", "Visit")
