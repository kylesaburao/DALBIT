--!strict
-- The day's clock (phase 5d, a 24 h day in 20 minutes; docs/detail-notes/5d/time-of-day.md section 7), on the
-- server: it publishes Kit.Atmosphere and the context's sky values on ReplicatedStorage.SkySync (a Configuration),
-- keeps the one clock every client's SkyCycle runs from, plans the showers and takes the staff's cues. It never
-- touches Lighting or a part, so the saved place keeps today's look, Kit.Atmosphere.Keys.Golden, and neither
-- snapshot changes.
--
-- Published: SkySync carries Kit.Atmosphere.Client as attributes (same names and values), and Keys, Segments and
-- Sun as child Configurations of the same names: a nested table is a nested Configuration (a list's entries named
-- by their index) and each value an attribute of its own name. It also carries the floor heights from Plan as world
-- heights on the building frame (Kit.Building), LowerTop (Plan.Z_LOWER_CEIL) and MainEye (Plan.Z_MAIN +
-- Plan.AVATAR_H, a standing avatar's top, as Plan has no eye height), between which SkyCycle blends the lower floor's
-- exposure into the main floor's. Every value is set before SkySync is parented, and every key is checked to carry
-- Golden's groups and properties.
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
-- The clock: CycleStart is a server time at which the cycle was at Golden (its first key), workspace:GetServerTimeNow()
-- at start, so a client's place in the day is the server time since CycleStart, modulo the period (the Segments'
-- seconds, which loop with no break): the same for every player and a late joiner, with nothing sent per frame. The
-- segments are asserted to loop and their keys' ClockTimes to go once round the day.
--
-- Cues: the Cue attribute is the staff override. The server turns each new value into the clock attributes HoldAt
-- and CycleStart, which are all SkyCycle reads for the clock:
--   Cycle (the default): the automatic day on the shared clock from CycleStart. From a staff jump's hold it carries on
--     from the held place: CycleStart is re-based (SkyClock.resume, the cycle's count kept) so the clock stands where
--     the hold did, and the time shown before and after is the same. From a staff event's own hold (the count ran on
--     the clock beneath it, NightCount.onClock) it rejoins the clock where it stands, so the event nights stay on the
--     clock's nights. Cycle from Cycle changes nothing.
--   Sunrise, Noon, Golden, Sunset, Blue, Night (Kit.Atmosphere.Jumps, each a key): go to that key and hold it
--     (HoldAt, the key's start in the cycle) until the next cue.
-- Each applied cue sets CueFrom (where the cycle stood just before it) and CueAt (the server time), and each client
-- eases from the look it showed to the new one over Kit.Atmosphere.Client.Ease seconds. An unknown value is put back.
--
-- Rain: RainStart and RainEnd (server times) are the shower in force; ReplicatedStorage.DalbitSky.RainLevel turns
-- them into the level every reader uses. RainCue (Rain.Cues) is the staff's rain override:
--   Auto (the default): once per cycle (keyed on the server's first CycleStart and the cycle's count, which a
--     re-base keeps, so a re-base never rolls it again) the server rolls Rain.chance; a shower lasts Rain.length,
--     starts fading in no earlier than the Rain.night `from` key and is dry (RainEnd + outS) by its `to` key, so it
--     falls only at night (the longest is asserted to fit). While a jump holds the sky none falls.
--   On: rain from now, with no end, held or not, until another rain cue.
--   Off: dry, and this cycle's planned shower is dropped.
-- Every Rain.tick seconds and on every cue the server reconciles RainStart and RainEnd with what should be falling,
-- rewriting them only so the level carries on from where it is (ReplicatedStorage.DalbitSky.RainFade): a stop fades
-- out from the level shown over Rain.outS's pace, a start fades in from it, and a shower still to come waits until
-- the last has dried.
-- Storm (brief 34; ReplicatedStorage.DalbitSky.WeatherConfig, SkyStorm): an automatic shower is a storm by
-- SkyStorm.isStorm on the server's first CycleStart (the storm plan's seed, fixed) and the cycle's count (Storm.chance
-- of them); the rain cue Storm.cue (the RAIN row's STORM chip, "/rain storm"), published after Kit's rain cues in
-- the Panel's RainCues, is a storm from now with no end, as On is rain. At every reconcile SkyStorm follows the
-- wanted shower: SkySync's Storm, the flashes (FlashStrength then FlashAt) and MistNight, the night whose dawn is
-- misty. The weather's attributes are WeatherConfig.Attributes,
-- which `put` accepts beside Kit's; its world heights and frame are the WeatherWorld Configuration (SkyStorm.world).
--
-- Staff (Kit.Atmosphere.Staff; SkyStaff): mark(player), the one check, passes the place's owner (game.CreatorId when a
-- user created it; the group's owner when a group did) and any member of the community Staff.group
-- (Player:IsInGroupAsync, kept for the session once it answers; a failed call passes no one, asked again Staff.retry
-- seconds on, at join too), and sets Staff.attribute true on them for their sky panel (DalbitSky.SkyPanel).
-- Two ways in, both through one `request(player, attribute, value)`: SkySync's RemoteEvent Staff.remote
-- (the panel's ("Cue", a sky cue), ("RainCue", a rain cue), ("Teleport", a key of Panel.Teleports) and the rest
-- below) and the chat commands (TextChatCommands, Staff.commands) "/sky sunrise|noon|golden|sunset|blue|night|cycle",
-- "/rain auto|on|off|storm" and "/tp g|150|151|181", any case. Its checks, in order, each before any work on the
-- value: StaffRules.admit (both strings, the attribute a request, the value at most Staff.valueMax bytes, then the
-- player's DalbitShared.Limiter, one per attribute per Staff.requestGap, a nearer one dropped: scripted spam never
-- reaches the staff check); the player staff; the value one its target reads. A refusal before the staff check warns
-- once per reason (StaffRules.Refusal). Each control (the attribute, with the action inside it for MUSIC: zone and
-- verb; LIGHTS: FOG and CONFETTI each, the cue kinds together; VISIT: the chip's key; else one setting, not its value)
-- has its own pace, Staff.gap: a repeat within it waits and is applied when the gap ends (checked again), a newer one
-- replacing it, so one waits per control at most and only a repeat under requestGap is dropped (StaffRules.press).
-- The teleport (to the key's landing: Kit.Lifts.Floors[key].teleport, on that floor's lift lobby floor just outside the
-- west bank's doors, a Kit.Lifts.ExtraTeleports entry's, or SkyTeleports' Seoul targets) is refused while
-- the player's Kit.Lifts.PlayerAttribute (LiftCar) is set, while their Humanoid is seated (SeatPart), without a living
-- character, or while their last teleport is still under way. Otherwise the server fires Staff.remote back at the
-- player with ("Fade", "Out"), and their SkyPanel fades the screen to black over
-- Panel.TeleportFadeOut; it waits that long, checks again, streams the spot in (RequestStreamAroundAsync), stands
-- the character's root on it (PivotTo, facing into the lobby), and fires ("Fade", "In") whatever happened, so the
-- screen comes back over Panel.TeleportFadeIn. A refusal fires nothing.
-- The staff tools (phase 5q, README section 15), through the same `request` and its checks, each value read by
-- ServerScriptService.DalbitSky.StaffRules (anything it can't read is dropped): ("Music", "<zone> Skip|Pause|Resume"
-- or "<zone> Pick <key>", a Kit.Sound.Staff zone and a key on its list in force) calls the zone playlists' staff
-- entry point (ServerScriptService.DalbitSound.Playlists.staff(verb, zone, key), which refuses a zone handed to a player
-- DJ; nothing where it is absent); ("Dj", Remove|Bar) and "/dj remove [bar]" remove the player DJ (SkyDj, through
-- DalbitWork.DeckHooks.remove); ("Crowd", Low|Normal|Busy) writes the
-- crowd level's attribute on ReplicatedStorage.<Kit.Npc.Crowd folder>.<name>, which the NPCs' server makes and owns
-- (nothing where it is absent), ending the event mode first while it is on (StaffRules.crowd: what it kept is put
-- back, with the crowd at that level), so the levels and the event are one choice; ("Banner", text) folds the text onto one line of at most Banner.Max characters,
-- filters it for broadcast (TextService:FilterStringAsync, then GetNonChatStringForBroadcastAsync) and sets SkySync's
-- BannerText and BannerAt, which every client's Banner shows; a filter that fails refuses it. The sender is answered
-- ("BannerAnswer", SkyNames.BannerAnswer's Taken or Refused), and their panel clears its field only for Taken. ("Event", On|Off) is the
-- event mode (Kit.Atmosphere.Event): on, it keeps what is in force (the sky cue, the Kit.Sound.Party zones' lists, the
-- crowd level and ServerStorage.<Kit.Npc.Event folder>'s Event) and sets the sky cue to Event.sky, those zones to
-- their party lists, the crowd to Event.crowd and the club's Event true; off, it puts back what it kept. SkySync's
-- Event is true while it is on. The chat commands "/music hall skip", "/music eclipse pick dark techno" (a zone by
-- key or label, a track by key or title), "/crowd busy", "/banner <text>" and "/event [on|off]" ("/event" alone flips
-- it) go through the same request. ("Visit", key) is the STAFF panel's VISIT row (phase 6b2, decision 70): key one of
-- the Panel's VisitKeys (RANDOM, UNBROKEN or a star's id), handed to the celebrity visits' runtime
-- (ServerScriptService.DalbitCeleb.Celeb's visit: a visit starts, or the one in goes home; nothing where it is
-- absent); "/visit <key or chip label>" (StaffRules.chatVisit: "/visit seoah", "/visit random") the same. The
-- runtime's answer (ok and a CelebRules.REASON) goes back to the asking player as ("VisitAnswer", text): "" for a
-- press it took, else Kit.Celeb.ReasonText's word for the refusal, which their panel shows on the VISIT heading.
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
-- The drone light show (SkyDrones, brief 34): every EventNights.tick the server hands the night and the count's place
-- to SkyDrones, which starts an event night's own show at the night's middle (SkyNames.Attr's DronesStart and
-- DronesEnd); ("Drones", On), the panel's DRONES START, and "/drones" (DroneConfig.Commands) start one now;
-- ("Drones", Off), the panel's DRONES STOP, and "/drones off" end the live one now (SkyDrones.stop).
-- Other server systems start a show, hear it end and put up a banner through SkyMoments, which this script registers.
-- The show venues' LIGHTS cues (b4 features design section 1): ("Lights", kind or "<venue id> <kind>"), the panel's
-- LIGHTS pane, and "/lights <kind>" (LightsRow.Commands; any case), kind one of
-- ReplicatedStorage.DalbitClub.ClubLightsNames.KINDS, go to the club's ServerScriptService.DalbitClub.ClubLights.request
-- with the venue named (one of Kit.ShowVenues' ids; SkyShowLights) or else the one the player stands in; never locked,
-- so event nights take them too. ("Lasers", level or "<venue id> <level>"), the panel's LASERS pane, level one of
-- ClubLightsNames.Laser.LEVELS, goes to ClubLights.laser the same way.
-- The show venues' crowds (SkyVenueCrowd, Kit.ShowCrowd; brief 42 answers 37, 49 and 50): ("VenueCrowd", "<id>
-- <setting>"), a venue's CROWD row (AUTO OFF LOW NIGHT FULL), sets its Setting_<id> on
-- ReplicatedStorage.DalbitShow.VenueCrowd, and its Level_<id> follows (VenueCrowdRules.resolve, again on each change of
-- SkySync's NightDark and Event); ("VenueEvent", "<id> On|Off") is the stadium's own event (Event_<id>, its zone's
-- party list on, its Rotation list off). Each venue paces on its own (its id is the control); neither is locked on event
-- nights. The house's event mode and event nights switch only the house's party zones (VenueCrowdRules.houseParty: never
-- a zone of a venue with its own event). The other staff requests and the chat commands (SkyCommands) are as above.
-- Nothing the client sends is trusted. Setting Cue or RainCue in Studio's server view does the same for tests.
-- Destroying this script removes SkySync (its RemoteEvent with it), the commands and the players' Staff.attribute.
-- The checks and derived values are ServerScriptService.DalbitSky.SkyValues', the carriers SkyCarriers', the staff
-- check and the teleport SkyStaff's, the Seoul teleports SkyTeleports', and every name SkyNames'.
-- Script at ServerScriptService.DalbitSky.Sky. Mirror of studio/sky/Sky.server.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local rainLevel = require(ReplicatedStorage.DalbitSky.RainLevel)
local NightCount = require(ReplicatedStorage.DalbitSky.NightCount)
local StaffRules = require("./StaffRules")
local SkyValues = require("./SkyValues")
local SkyCarriers = require("./SkyCarriers")
local SkyStaff = require("./SkyStaff")
local SkyTeleports = require("./SkyTeleports")
local SkyVisit = require("./SkyVisit")
local SkyCommands = require("./SkyCommands")
local SkyVenueCrowd = require("./SkyVenueCrowd")
local SkyDj = require("./SkyDj")
local SkyShowLights = require("./SkyShowLights")
local VenueCrowdRules = require(ReplicatedStorage.DalbitSky.VenueCrowdRules)
local SkyDrones = require("./SkyDrones")
local SkyMoments = require("./SkyMoments")
local DroneShow = require(ReplicatedStorage.DalbitSky.DroneShow)
local DroneConfig = require(ReplicatedStorage.DalbitSky.DroneConfig)
local SkyStorm = require("./SkyStorm")
local SkyClock = require(ReplicatedStorage.DalbitSky.SkyClock)
local RainFade = require(ReplicatedStorage.DalbitSky.RainFade)
local WeatherConfig = require(ReplicatedStorage.DalbitSky.WeatherConfig)
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local O, ATTR, REQ = N.Other, N.Attr, N.Request

local DalbitBuild = ServerStorage:WaitForChild(O.DalbitBuild)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanApi = typeof(require(ServerStorage.DalbitBuild.Plan))
type ContextPlanApi = typeof(require(ServerStorage.DalbitContext.ContextPlan))
type ContextApi = typeof(require(ServerStorage.DalbitContext.Context))
type PlaylistsApi = typeof(require(ServerScriptService.DalbitSound.Playlists))
type ClubLightsNamesApi = typeof(require(ReplicatedStorage.DalbitClub.ClubLightsNames))
type ClubLightsApi = typeof(require(ServerScriptService.DalbitClub.ClubLights))
local Kit = require(DalbitBuild:WaitForChild(O.Kit)) :: KitApi
local Plan = require(DalbitBuild:WaitForChild(O.Plan)) :: PlanApi
local DalbitContext = ServerStorage:WaitForChild(O.DalbitContext)
local CP = require(DalbitContext:WaitForChild(O.ContextPlan)) :: ContextPlanApi
local Context = require(DalbitContext:WaitForChild(O.Context)) :: ContextApi
local LightsNames =
	require(ReplicatedStorage:WaitForChild(O.DalbitClub):WaitForChild(O.ClubLightsNames)) :: ClubLightsNamesApi

type State = StaffRules.State
type Mode = StaffRules.Mode

local A = Kit.Atmosphere
local R = A.Rain
local EN = A.EventNights
local LIST_SEPARATOR = N.ListSeparator -- between the entries of a list Kit publishes as one string

-- ---------------------------------------------------------------- the published values
local cycle = SkyValues.cycle(Kit)
local keyAt, period, dusk, dawn = cycle.keyAt, cycle.period, cycle.dusk, cycle.dawn
local clouds = SkyValues.clouds(Kit, CP)
clouds.Carriers = SkyCarriers.clouds(Kit, Plan, CP)
local rain = SkyValues.rain(Kit)
rain.Carriers = SkyCarriers.rain(Kit, Plan)

-- ---------------------------------------------------------------- SkySync
local old = ReplicatedStorage:FindFirstChild(N.Inst.SkySync)
if old ~= nil then
	old:Destroy()
end

local config = Instance.new("Configuration")
config.Name = N.Inst.SkySync

-- a table's values as attributes on `c`, and its tables as child Configurations of their names
local function fill(c: Instance, tbl: { [any]: any })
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
-- the RAIN row's chips with the storm's (WeatherConfig.Storm.cue) after Kit's
local panel: { [string]: any } = table.clone(A.Panel)
panel.RainCues ..= LIST_SEPARATOR .. WeatherConfig.Storm.cue
local seoulLandings = SkyTeleports.extend(Kit, panel) -- the Seoul plan's teleport chips after Kit's
fill(config, {
	Keys = A.Keys,
	Segments = A.Segments,
	City = SkyValues.city(Kit, CP, Context),
	Clouds = clouds,
	Rain = rain,
	Cues = A.Cues,
	Panel = panel,
	Moonrise = cycle.moonrise,
	Moonset = cycle.moonset,
	Sun = A.Sun,
	DayNight = SkyValues.dayNight(Kit, CP),
	Interiors = A.Interiors,
	Banner = A.Banner,
	[N.Inst.WeatherWorld] = SkyStorm.world(Kit, Plan, CP),
})

-- the server's own attributes, each named in Kit.Atmosphere.Attributes or the weather's WeatherConfig.Attributes
local function put(name: string, value: any)
	assert(
		A.Attributes[name] ~= nil or WeatherConfig.Attributes[name] ~= nil,
		"SkySync: " .. name .. " isn't in Kit.Atmosphere.Attributes or WeatherConfig.Attributes"
	)
	config:SetAttribute(name, value)
end
-- world heights on the Building: a plan z on the building frame (Kit.Building) stands at its y0 plus z
put(ATTR.LowerTop, Kit.Building.y0 + Plan.Z_LOWER_CEIL)
put(ATTR.MainEye, Kit.Building.y0 + (Plan.Z_MAIN + Plan.AVATAR_H))

-- ---------------------------------------------------------------- the clock and the cues
local seed = workspace:GetServerTimeNow() -- fixed: the shower and storm plans' seed, the first CycleStart
local start = seed -- CycleStart: the shared clock, re-based when Cycle releases a staff jump's hold
local holdAt: number? = nil -- seconds into the cycle while a jump holds it
local applied: string = A.Cues.cycle -- the cue in force
local rejoin = false -- whether the hold in force is a staff event's own, the count on the clock beneath it
put(ATTR.CycleStart, start)
put(ATTR.Cue, applied)

-- seconds into the cycle at server time `now`
local function position(now: number): number
	return NightCount.at(holdAt, start, now, period)
end

-- the event mode: what it kept while on, who started it (StaffRules.AUTO or STAFF) and the last event night it took
local mode: Mode = { kept = nil, source = nil, night = nil }

-- the night count (NightCount): the dusks passed since the start, on the sky, or on the clock while a staff event
-- holds its own sky (NightCount.onClock, on what SkySync publishes: Event, EventLocked and Cue)
local nights = NightCount.new(position(start))
local function onClock(): boolean
	return NightCount.onClock(mode.kept ~= nil, mode.source == StaffRules.AUTO, applied, A.Event.sky)
end
-- follow the count to `now`, counting a dusk its place passed, and publish the count and whether its place is dark
local function follow(now: number)
	local clock = NightCount.at(nil, start, now, period)
	local at = NightCount.follow(nights, position(now), clock, onClock(), period, dusk, dawn)
	put(EN.CountAttribute, nights.count)
	put(EN.DarkAttribute, NightCount.dark(at, period, dusk, dawn))
end
follow(start)

-- the sky cues: the Jumps (each a key), then the others
local skyCues: { string } = {}
for _, key in A.Jumps do
	assert(keyAt[key] ~= nil, "Kit.Atmosphere.Jumps: " .. key .. " starts no segment")
	table.insert(skyCues, key)
end
for _, cue in A.Cues do
	table.insert(skyCues, cue)
end
local function known(cue: unknown): boolean
	return type(cue) == "string" and table.find(skyCues, cue) ~= nil
end

-- The staff override's one entry point for the sky: `request` below calls it once the sender and the cue pass.
-- The Cue handler below applies the cue.
local function setCue(cue: string)
	put(ATTR.Cue, cue)
end

local function apply(cue: string)
	local now = workspace:GetServerTimeNow()
	follow(now) -- the cycle's running up to the jump
	local from = position(now)
	if cue == A.Cues.cycle then
		if holdAt ~= nil and not rejoin then
			-- carry on from the held place: the clock re-based to stand there now, the cycle's count kept
			start = SkyClock.resume(start, holdAt, now, period)
			put(ATTR.CycleStart, start)
		end
		holdAt = nil
	else
		holdAt = keyAt[cue]
	end
	applied = cue
	rejoin = holdAt ~= nil and onClock()
	put(ATTR.HoldAt, holdAt)
	put(ATTR.CueFrom, from)
	put(ATTR.CueAt, now)
	follow(now) -- the jump
end

-- ---------------------------------------------------------------- the showers
-- server times: its start and its end (nil: no end), and whether it is a storm
type Shower = { s: number, e: number?, storm: boolean }
type Planned = { from: number, to: number, storm: boolean } -- seconds into the cycle
local STORM = WeatherConfig.Storm
local rainCues: { string } = { R.Cues.auto, R.Cues.on, R.Cues.off, STORM.cue }
local rainCue: string = R.Cues.auto -- the rain cue in force
local planned: Planned? = nil -- this cycle's shower, nil for a dry cycle (or none rolled yet)
local plannedFor: string? = nil -- the cycle (seed .. CYCLE_SEPARATOR .. its count) it was rolled for
local CYCLE_SEPARATOR = ":"
local rng = Random.new()
put(ATTR.RainCue, rainCue)

-- the cycle running at `now`: its count since CycleStart (which a re-base keeps), and its key for plannedFor
local function cycleAt(now: number): (number, string)
	local n = (now - start) // period
	return n, seed .. CYCLE_SEPARATOR .. n
end

-- this cycle's shower (rolled once per cycle): Rain.chance of one, Rain.length long, inside the night; a storm by
-- StormPlan.isStorm on the plans' seed and the cycle `n` (WeatherConfig.Storm.chance of the showers)
local function plannedIn(n: number, cycleKey: string): Planned?
	if cycleKey ~= plannedFor then
		plannedFor = cycleKey
		planned = nil
		if rng:NextNumber() < R.chance then
			local len = rng:NextNumber(R.length.min, R.length.max)
			local from = rng:NextNumber(cycle.rainFrom, cycle.rainBy - R.outS - len)
			planned = { from = from, to = from + len, storm = SkyStorm.isStorm(seed, n) }
		end
	end
	return planned
end

-- the shower that should be in force at `now`, or nil for dry
local function wanted(now: number): Shower?
	if rainCue == R.Cues.off then
		return nil
	elseif rainCue == R.Cues.on or rainCue == STORM.cue then
		return { s = now, e = nil, storm = rainCue == STORM.cue }
	elseif holdAt ~= nil then
		return nil
	end
	local n, cycleKey = cycleAt(now)
	local shower = plannedIn(n, cycleKey)
	if shower == nil then
		return nil
	end
	local at = start + n * period
	local s, e = at + shower.from, at + shower.to
	if now >= e + R.outS then
		return nil
	end
	return { s = s, e = e, storm = shower.storm }
end

-- the storm, its flashes and the misty dawn's mark (SkyStorm), followed at every reconcile
local storm = SkyStorm.start({
	config = config,
	put = put,
	seed = seed,
	level = function(now: number): number
		return rainLevel(config, now)
	end,
})

-- bring RainStart and RainEnd to what should be falling, so the level carries on from where it is
local function reconcile()
	local now = workspace:GetServerTimeNow()
	local S, E = config:GetAttribute(ATTR.RainStart), config:GetAttribute(ATTR.RainEnd)
	local level = rainLevel(config, now)
	local fading = type(E) == "number" and now >= E
	local function publish(s: number?, e: number?)
		put(ATTR.RainStart, s)
		put(ATTR.RainEnd, e)
	end
	-- fade out from the level shown (unless already fading); once dry, clear
	local function stop()
		if level <= 0 then
			publish(nil, nil)
		elseif not fading then
			publish(RainFade.stop(level, now, R.inS, R.outS))
		end
	end
	local want = wanted(now)
	storm.follow(now, want, level)
	if want ~= nil and S == want.s and E == want.e then
		return -- in force already
	end
	if want == nil or (want.e ~= nil and now >= want.e) then
		stop() -- dry, or the planned shower is fading out: follow it down from here
	elseif want.s > now then
		-- a shower still to come: once the last has dried
		if level <= 0 then
			publish(want.s, want.e)
		else
			stop()
		end
	elseif not (E == want.e and type(S) == "number" and S <= now and not fading) then
		-- it should be raining: rise from the level shown to the shower's end (unless already rising to it)
		publish(RainFade.rise(level, now, R.inS), want.e)
	end
end

-- The staff override's one entry point for the rain, as setCue for the sky.
local function setRainCue(cue: string)
	put(ATTR.RainCue, cue)
end

local connections: { RBXScriptConnection } = {}
local function connect(c: RBXScriptConnection)
	table.insert(connections, c)
end

connect(config:GetAttributeChangedSignal(ATTR.Cue):Connect(function()
	local cue = config:GetAttribute(ATTR.Cue)
	if cue == applied then
		return
	end
	if not known(cue) then
		warn("DalbitSky: no cue " .. tostring(cue) .. "; keeping " .. applied)
		setCue(applied)
		return
	end
	apply(cue :: string)
	reconcile()
end))

connect(config:GetAttributeChangedSignal(ATTR.RainCue):Connect(function()
	local cue = config:GetAttribute(ATTR.RainCue)
	if cue == rainCue then
		return
	end
	if type(cue) ~= "string" or table.find(rainCues, cue) == nil then
		warn("DalbitSky: no rain cue " .. tostring(cue) .. "; keeping " .. rainCue)
		setRainCue(rainCue)
		return
	end
	rainCue = cue
	if cue == R.Cues.off then
		-- this cycle's shower is dropped: the cycle counts as rolled dry, so Auto later in it doesn't roll again
		planned = nil
		plannedFor = select(2, cycleAt(workspace:GetServerTimeNow()))
	end
	reconcile()
end))

-- the sky panel's way in: a child of SkySync, so it goes with it (SkyRead skips it); connected under staff, below
local remote = Instance.new("RemoteEvent")
remote.Name = A.Staff.remote
remote.Parent = config

-- the drone light show (SkyDrones): its Drones Configuration, then the shows on DronesStart and DronesEnd
local drones = SkyDrones.start(Kit, config, period, dusk, dawn)

config.Parent = ReplicatedStorage

task.spawn(function()
	while config.Parent ~= nil do
		reconcile()
		task.wait(R.tick)
	end
end)

connect(script.Destroying:Connect(function()
	for _, c in connections do
		c:Disconnect()
	end
	storm.stop()
	config:Destroy()
	for _, p in Players:GetPlayers() do
		p:SetAttribute(A.Staff.attribute, nil)
	end
end))

-- ---------------------------------------------------------------- staff: the check and the teleport (SkyStaff)
local staff = SkyStaff.start(Kit, remote, function(): boolean
	return config.Parent ~= nil
end, seoulLandings)
connect(script.Destroying:Connect(staff.stop))
local mark, teleport, floors = staff.mark, staff.teleport, staff.floors
-- each player's controls by attribute and control key (StaffRules.Control: next free time in os.clock, and the value
-- waiting), and the threads of the repeats waiting
type Turns = { controls: { [string]: { [string]: StaffRules.Control } }, waiting: { [thread]: true } }
local turns: { [Player]: Turns } = {}
local function forget(player: Player)
	local t = turns[player]
	turns[player] = nil
	if t ~= nil then
		for thread in t.waiting do
			task.cancel(thread)
		end
	end
end
connect(Players.PlayerRemoving:Connect(forget))
connect(script.Destroying:Connect(function()
	for player in turns do
		forget(player)
	end
end))

-- ---------------------------------------------------------------- the staff's music, crowd, banner, event and visits
local P, M, E, B = A.Panel, Kit.Sound.Staff, A.Event, A.Banner
local CROWD = Kit.Npc.Crowd
local CLUB = Kit.Npc.Event
-- the house event's party lists: Kit.Sound.Party without the zones of the venues with their own event (the stadium's)
local party = VenueCrowdRules.houseParty(Kit.Sound.Party, Kit.ShowCrowd.Venues)
local absentWarned: { [string]: true } = {} -- the other systems found absent and warned of, once each

-- a module of another system's folder in ServerScriptService, found on each use; nil (warned of once) where it is
-- absent, and every request it serves with it
local function serverModule(folderName: string, moduleName: string): Instance?
	local folder = ServerScriptService:FindFirstChild(folderName)
	local module = if folder ~= nil then folder:FindFirstChild(moduleName) else nil
	if module == nil and absentWarned[moduleName] == nil then
		absentWarned[moduleName] = true
		warn("DalbitSky: no " .. folderName .. "." .. moduleName .. "; the staff requests it serves do nothing")
	end
	return module
end

-- the zone playlists' module (ServerScriptService.DalbitSound.Playlists), found on each use; nil where it is absent
local function playlists(): PlaylistsApi?
	local module = serverModule(O.DalbitSound, O.Playlists)
	return if module ~= nil then require(module :: ModuleScript) :: PlaylistsApi else nil
end

-- a zone's list in force, for a pick's key
local function listOf(zone: string): { string }?
	local pl = playlists()
	return if pl ~= nil then pl.list(zone) else nil
end

-- The music verbs (request's entry point for "Music"): skip, pause, resume or pick on a staff zone (Kit.Sound.Staff),
-- through Playlists.staff, which warns of a call it can't make
local function music(value: string)
	local pl = playlists()
	local zone, verb, key = StaffRules.music(value, M.zones, M.verbs, listOf)
	if pl ~= nil and zone ~= nil and verb ~= nil then
		pl.staff(verb, zone, key)
	end
end

-- the crowd level's Configuration (Kit.Npc.Crowd), the NPCs' server's: written here, never made
local function crowdConfig(): Instance?
	local folder = ReplicatedStorage:FindFirstChild(CROWD.folder)
	return if folder ~= nil then folder:FindFirstChild(CROWD.name) else nil
end
local crowdLevels = string.split(P.CrowdLevels, LIST_SEPARATOR)

-- The crowd level (request's entry point for "Crowd"): one of the panel's levels, where the NPCs' server keeps it
local function setCrowd(level: string)
	local c = crowdConfig()
	if c ~= nil then
		c:SetAttribute(CROWD.attribute, level)
	else
		warn("DalbitSky: no " .. CROWD.folder .. "." .. CROWD.name .. " to set the crowd level on")
	end
end

-- show `text` (already fit to show) on every client's Banner from now
local function publishBanner(text: string)
	put(ATTR.BannerText, text)
	put(ATTR.BannerAt, workspace:GetServerTimeNow())
end

-- the moments other server systems ask for (SkyMoments): the drone show and the banner, through this script's handles
SkyMoments.register({
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
	isLive = function(now: number): boolean
		return DroneShow.live(now, config:GetAttribute(ATTR.DronesStart), config:GetAttribute(ATTR.DronesEnd))
	end,
	begin = drones.begin,
	length = drones.length,
	dronesEnd = function(): number?
		return tonumber(config:GetAttribute(ATTR.DronesEnd))
	end,
	publishBanner = publishBanner,
	delay = task.delay,
})
connect(config:GetAttributeChangedSignal(ATTR.DronesEnd):Connect(SkyMoments.noteEnd))

-- The banner (request's entry point for "Banner"): the sender's text filtered for broadcast (TextService), then set on
-- SkySync with the time, for every client's Banner. A filter that fails refuses it. The sender is answered with
-- ("BannerAnswer", Taken or Refused), so their panel clears the field only for a banner that is up. Yields.
local function banner(text: string, player: Player)
	local line = StaffRules.banner(text, B.Max)
	if line == nil then
		remote:FireClient(player, REQ.BannerAnswer, N.BannerAnswer.Refused)
		return -- not one line of at most Banner.Max characters: request's `ok` already refused it
	end
	local ok, shown = pcall(function(): string
		local result = TextService:FilterStringAsync(line, player.UserId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(shown) ~= "string" or shown == "" then
		warn("DalbitSky: the banner from " .. player.Name .. " could not be filtered; not shown")
		remote:FireClient(player, REQ.BannerAnswer, N.BannerAnswer.Refused)
		return
	end
	publishBanner(shown)
	remote:FireClient(player, REQ.BannerAnswer, N.BannerAnswer.Taken)
end

-- the club's state folder (Kit.Npc.Event), the NPCs' servers': written here, never made
local function clubState(): Instance?
	return ServerStorage:FindFirstChild(CLUB.folder)
end

-- what is in force, for the event mode (StaffRules.event)
local function inForce(): State
	local lists: { [string]: { string } } = {}
	for zone in party do
		local list = listOf(zone)
		if list ~= nil then
			lists[zone] = list
		end
	end
	local c, club = crowdConfig(), clubState()
	local crowd = if c ~= nil then c:GetAttribute(CROWD.attribute) else nil
	return {
		sky = applied,
		crowd = if type(crowd) == "string" then crowd else nil,
		lists = lists,
		club = club ~= nil and club:GetAttribute(CLUB.event) == true,
	}
end

-- put a state in force (each part only where its owner is running)
local function enforce(state: State)
	if state.sky ~= nil and state.sky ~= applied then
		setCue(state.sky)
	end
	local pl = playlists()
	if pl ~= nil then
		for zone, keys in state.lists do
			pl.setList(zone, keys)
		end
	end
	if state.crowd ~= nil then
		setCrowd(state.crowd)
	end
	local club = clubState()
	if club ~= nil then
		club:SetAttribute(CLUB.event, state.club == true)
	end
end

-- put a step's state in force and publish the mode; the count followed up to it by the mode in force, and again by
-- the new one (a staff event's own hold puts it on the clock, its end back on the sky)
local function step(state: State?, new: Mode)
	local now = workspace:GetServerTimeNow()
	follow(now)
	mode = new
	if state ~= nil then
		enforce(state)
	end
	put(ATTR.Event, mode.kept ~= nil)
	put(EN.LockAttribute, mode.source == StaffRules.AUTO)
	follow(now)
end

-- The event mode (request's entry point for "Event"): E.on or E.off
local function event(value: string)
	step(StaffRules.staffEvent(value == E.on, mode, inForce(), E, party))
end
step(nil, mode)

-- the show venues' crowd levels and own events (SkyVenueCrowd), resolved again as NightDark and Event change
local venues = SkyVenueCrowd.start({
	show = Kit.ShowCrowd,
	sync = config,
	darkAttribute = EN.DarkAttribute,
	eventAttribute = ATTR.Event,
	party = Kit.Sound.Party,
	rotation = Kit.Sound.Rotation,
	playlists = playlists,
})
connect(script.Destroying:Connect(venues.stop))

-- the event nights' banner: Kit's own text, fit to show
local nightBanner: string = EN.Banner
assert(
	StaffRules.banner(nightBanner, B.Max) == nightBanner,
	"Kit.Atmosphere.EventNights.Banner: not one line of at most Banner.Max characters"
)

-- the clock's step, every EventNights.tick seconds; none while a staff event holds its own sky, so an event night
-- wholly inside it is counted and folded into it, and its release into an event night takes that night's own step
local function nightStep()
	local now = workspace:GetServerTimeNow()
	follow(now)
	-- an event night's drone show at its middle, on the count's place (the clock's while a staff event holds its sky)
	local countAt = if onClock() then NightCount.at(nil, start, now, period) else position(now)
	drones.tick(NightCount.night(nights.count, countAt, period, dusk, dawn, EN.Cadence), countAt, now)
	if onClock() then
		return
	end
	local night = NightCount.night(nights.count, position(now), period, dusk, dawn, EN.Cadence)
	local state, new, dusked = StaffRules.nightEvent(night, mode, inForce(), E, party)
	if state ~= nil or new ~= mode then
		step(state, new)
	end
	if dusked then
		publishBanner(nightBanner)
	end
end
task.spawn(function()
	while config.Parent ~= nil do
		nightStep()
		task.wait(EN.tick)
	end
end)

-- The crowd level (request's entry point for "Crowd"): while the event mode is on it ends it first, putting back what
-- it kept (the sky, the party zones' lists, the club) with the crowd at `level` (StaffRules.crowd), so LOW, NORMAL,
-- BUSY and EVENT are one choice. Nothing while an event night's lock holds (StaffRules.staffCrowd)
local function crowd(level: string)
	local ok, restore, new = StaffRules.staffCrowd(level, mode)
	if not ok then
		return -- locked: StaffRules.refused already refuses a request while it holds
	elseif restore ~= nil then
		step(restore, new)
	else
		setCrowd(level)
	end
end

local visitKeys = string.split(P.VisitKeys, LIST_SEPARATOR)
local visitLabels = string.split(P.VisitLabels, LIST_SEPARATOR)
-- The VISIT row (request's entry point for "Visit"; SkyVisit): the key to the celebrity runtime's visit, its answer back
local visit = SkyVisit.new({
	module = function(): Instance?
		return serverModule(O.DalbitCeleb, O.Celeb)
	end,
	reasons = Kit.Celeb.ReasonText,
	answer = function(player: Player, text: string)
		remote:FireClient(player, REQ.VisitAnswer, text)
	end,
})

-- The LIGHTS pane (request's entry point for "Lights"): one of ClubLightsNames.KINDS with the venue the target read (its
-- `ok` checked both), to the club's ClubLights.request (ServerScriptService.DalbitClub) with that venue, or the one the
-- player stands in (ClubLights.venueOf) where the request names none; it publishes the cue and warns when it can't (its
-- Configuration missing); nothing where the module is absent (serverModule warned of it once). Never locked.
local function clubLights(): ClubLightsApi?
	local module = serverModule(O.DalbitClub, LightsNames.Module.ClubLights)
	return if module ~= nil then require(module :: ModuleScript) :: ClubLightsApi else nil
end
local function lights(kind: string, venueId: string?, player: Player)
	local club = clubLights()
	if club ~= nil then
		club.request(kind, if venueId ~= nil then venueId else club.venueOf(player))
	end
end
-- The LASERS pane (request's entry point for "Lasers"): one of ClubLightsNames.Laser.LEVELS, to ClubLights.laser as above
local function lasers(level: string, venueId: string?, player: Player)
	local club = clubLights()
	if club ~= nil then
		club.laser(level, if venueId ~= nil then venueId else club.venueOf(player))
	end
end

-- what a request may set: SkySync's attribute, the teleport or a staff tool; `ok` reads a request's value (nil if it
-- isn't one), `chat` a chat command's words after its alias, and `set` is the one entry point that takes it (with the
-- requesting player)
type Target = {
	ok: (string) -> string?,
	chat: (string) -> string?,
	set: (string, Player) -> (),
	-- what a request changes within its attribute (nil: the attribute is the one control)
	control: ((string) -> string?)?,
}
-- a target taking one of `list`'s values, by itself or as a chat command's first word
local function cues(list: { string }, set: (string, Player) -> ()): Target
	return {
		ok = function(value: string): string?
			return StaffRules.cue(list, value)
		end,
		chat = function(rest: string): string?
			return StaffRules.word(list, rest)
		end,
		set = set,
		control = nil,
	}
end
-- LIGHTS and LASERS, each venue its own control (SkyShowLights): LIGHTS' cue kinds share one; FOG and CONFETTI run on
-- their own channels, one control each
local showIds: { string } = {}
for id in Kit.ShowVenues do
	table.insert(showIds, id)
end
local SEP = VenueCrowdRules.SEPARATOR
local LK = LightsNames.Kind
local lightsTarget = SkyShowLights.target(LightsNames.KINDS, showIds, { LK.Fog, LK.Confetti }, SEP, lights)
local eventValues = { E.on, E.off }
local droneValues = { DroneConfig.On, DroneConfig.Off }
local targets: { [string]: Target } = {
	[REQ.Cue] = cues(skyCues, setCue),
	[REQ.RainCue] = cues(rainCues, setRainCue),
	[REQ.Teleport] = cues(floors, teleport),
	[REQ.Crowd] = cues(crowdLevels, crowd),
	[REQ.Lights] = lightsTarget,
	[REQ.Lasers] = SkyShowLights.target(LightsNames.Laser.LEVELS, showIds, {}, SEP, lasers),
	[REQ.Music] = {
		set = music,
		control = function(value: string): string?
			local zone, verb = StaffRules.music(value, M.zones, M.verbs, listOf)
			return if zone ~= nil and verb ~= nil then zone .. " " .. verb else nil
		end,
		ok = function(value: string): string?
			return if StaffRules.music(value, M.zones, M.verbs, listOf) ~= nil then value else nil
		end,
		chat = function(rest: string): string?
			return StaffRules.chatMusic(rest, M.zones, M.labels, M.verbs, listOf, P.TrackTitles)
		end,
	},
	[REQ.Banner] = {
		control = nil,
		set = banner,
		ok = function(value: string): string?
			return StaffRules.banner(value, B.Max)
		end,
		chat = function(rest: string): string?
			return StaffRules.banner(rest, B.Max)
		end,
	},
	[REQ.Event] = {
		control = nil,
		set = event,
		ok = function(value: string): string?
			return StaffRules.cue(eventValues, value)
		end,
		-- "/event" alone flips it
		chat = function(rest: string): string?
			local word = StaffRules.word(eventValues, rest)
			if word ~= nil then
				return word
			end
			return if mode.kept ~= nil then E.off else E.on
		end,
	},
	[REQ.VenueCrowd] = SkyVenueCrowd.target(venues.ids, Kit.ShowCrowd.order, venues.setting),
	[REQ.VenueEvent] = SkyVenueCrowd.target(venues.eventIds, eventValues, function(id: string, word: string)
		venues.event(id, word == E.on)
	end),
	[REQ.Dj] = SkyDj.target(),
	[REQ.Visit] = {
		control = function(key: string): string?
			return key -- each celebrity's chip is its own action
		end,
		set = visit,
		ok = function(value: string): string?
			return StaffRules.cue(visitKeys, value)
		end,
		chat = function(rest: string): string?
			return StaffRules.chatVisit(rest, visitKeys, visitLabels)
		end,
	},
	[REQ.Drones] = {
		control = nil,
		set = function(value: string)
			local now = workspace:GetServerTimeNow()
			if value == DroneConfig.Off then
				drones.stop(now)
			else
				drones.begin(now)
			end
		end,
		ok = function(value: string): string?
			return StaffRules.cue(droneValues, value)
		end,
		-- "/drones" alone starts one; "/drones off" ends the live one
		chat = function(rest: string): string?
			local word = StaffRules.word(droneValues, rest)
			return if word ~= nil then word else DroneConfig.On
		end,
	},
}

-- a request applied, now or at its turn: the player still here and staff, and not refused by an event night's lock
local function applyRequest(player: Player, attribute: string, read: string)
	if player.Parent ~= nil and mark(player) == true and StaffRules.refused(attribute, mode, EN) == nil then
		targets[attribute].set(read, player)
	end
end

-- a staff player's turns, and their controls for `attribute`, those free and waiting for nothing forgotten (so it holds
-- only the busy ones: a banner's every text isn't kept)
local function turnsOf(player: Player, attribute: string, now: number): (Turns, { [string]: StaffRules.Control })
	local t = turns[player]
	if t == nil then
		t = { controls = {}, waiting = {} }
		turns[player] = t
	end
	local controls = t.controls[attribute]
	if controls == nil then
		controls = {}
		t.controls[attribute] = controls
	end
	for key, control in controls do
		if control.free <= now and control.pending == nil then
			controls[key] = nil
		end
	end
	return t, controls
end

local say = SayOnce.new(warn) -- the limiter's unknown acts and the front's refusals (StaffRules.Refusal), once each
local requests: Limiter.Limiter<Player> = Limiter.new(StaffRules.requestGaps(targets, A.Staff.requestGap), say)
connect(Players.PlayerRemoving:Connect(requests.forget))
-- The one way a player's request is applied (the panel's remote and the chat commands), checked as the header's Staff
local function request(player: Player, rawAttribute: unknown, rawValue: unknown)
	local attribute, value, why =
		StaffRules.admit(rawAttribute, rawValue, targets, A.Staff.valueMax, requests.allow, player, os.clock())
	if attribute == nil or value == nil then
		say(tostring(why), "DalbitSky: a staff request was refused before the staff check: " .. tostring(why))
		return
	end
	local target = targets[attribute]
	local read = if mark(player) == true then target.ok(value) else nil
	if read == nil then
		return
	end
	local now = os.clock()
	local t, controls = turnsOf(player, attribute, now)
	local sub = if target.control ~= nil then target.control(read) else nil
	local key = if sub ~= nil then sub else attribute
	local applyNow, wait, control = StaffRules.press(controls[key], now, A.Staff.gap, read)
	controls[key] = control
	if applyNow ~= nil then
		applyRequest(player, attribute, applyNow)
	elseif wait ~= nil then
		local waiting = t.waiting
		local thread: thread
		thread = task.delay(wait, function()
			waiting[thread] = nil
			local waited = controls[key]
			if waited == nil then
				return -- a pending control is never cleared, so only a forgotten player lacks it
			end
			local due, after = StaffRules.release(waited, os.clock(), A.Staff.gap)
			controls[key] = after
			if due ~= nil then
				applyRequest(player, attribute, due)
			end
		end)
		waiting[thread] = true
	end
end
connect(remote.OnServerEvent:Connect(request))
for _, name in EN.Locks do
	assert(targets[name] ~= nil, "Kit.Atmosphere.EventNights.Locks: no staff request " .. name)
end

-- the staff's chat commands (SkyCommands), each through `request` as its sender
local stopCommands = SkyCommands.start({
	aliases = A.Staff.commands,
	chat = function(attribute: string, rest: string): string?
		return targets[attribute].chat(rest)
	end,
	request = request,
})
connect(script.Destroying:Connect(stopCommands))
