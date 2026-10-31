-- The DJ's DECKS on the server (phase 6c2; docs/detail-notes/6c/6c2-plan.md "DECKS"; 6c-design.md decisions 12-13):
-- a DJ on shift (the HALL DJ or ECLIPSE DJ chip, Kit.Work.Chips' deck: the zone) plays the zone's playlist through
-- ServerScriptService.DalbitSound.Playlists, found by a nil-safe watch (a place without the music runs the decks as
-- nothing: every request is refused NoMusic). The rules are ReplicatedStorage.DalbitWork.DeckRules'; the values
-- Kit.Work.Decks (D below).
-- The zone's music is read off its player, the AudioPlayer carrying Kit.Sound.Sync.tag named by the zone's
-- Kit.Sound.Playlists first key: its Track (the key playing), TrackStart (a server time), PausedAt (set while the
-- staff hold it) and TimeLength (the track's length, as Playlists measured it).
--   NEXT ("Next", key): a key of the zone's list (Playlists.list) is queued; the same key again unqueues it. It is
--     picked (Playlists.pick) D.NextLead before the playing track's end, so it starts about as that one ends
--     (Playlists starts a pick one reach after it loads); the pick is planned on the step whose Tick holds that time
--     and made on a timer, dropped if the track changed meanwhile. When the zone's Track turns to the deck's pick the
--     NEXT has played: ctx.done(player, "Decks") counts it (tracksPlayed). Any other track change (the admin STAFF
--     tools' skip or pick, or the shuffle) clears NEXT, and so does a pause (the staff tools override the deck).
--   SKIP ("Skip"): with a NEXT queued it plays now (and counts as it starts); else Playlists.skip.
--   CROSSFADE ("Crossfade", seconds): DeckRules.fade's value, kept for the view and published on
--     ReplicatedStorage.SoundSync as D.CrossfadeAttribute .. zone for MusicSync (which does not read it yet: the
--     plan's open question 4); cleared at stop.
--   Pads ("Pad", name): a pad not playing fires: SoundSync's D.PadAttribute .. zone .. "_" .. name is set to the
--     server time, and every client's DecksHud plays FILTER and ECHO on its copy of the zone's music for
--     D.PadSeconds (RISER has no sound yet: the plan's open question 5).
--   HYPE ("Hype"): at most one each D.HypeGap: SoundSync's D.HypeAttribute .. zone is set to the server time; every
--     client in ECLIPSE shakes its camera when the zone is D.ClubZone (DecksHud). The crowd's cheer is ClubLife's
--     (a seam, not here).
--   The DJ of D.ClubZone sets the club state's D.PlayerDjAttribute (ServerStorage.<Kit.Npc.Event.folder>, found
--     nil-safe) to its UserId while on, cleared at stop: ClubLife moves Hina aside while it is set (open question 6).
-- API (Work, ServerScriptService.DalbitWork.Work, calls it):
--   Decks.new(ctx) -> decks; ctx: Kit (the Kit table), done (function(player, verb): a finished job: the Shift event
--     and MOON), push (optional, function(player): send that player's State now, after a request), club (optional,
--     the club state folder; else found by name)
--   decks:start(player, chip)        -- the chip's deck zone opens for the player
--   decks:stop(player)               -- closes it: NEXT dropped, the zone's crossfade and PlayerDj cleared
--   decks:step(now)                  -- each Kit.Work.Tick: track changes, NEXT's pick, the pause; reads the server
--                                    -- clock itself (TrackStart is a server time), `now` only marks the call
--   decks:view(player) -> State.deck or nil: { zone, track (key or nil), title, start (server time), length (s or
--     nil), paused (seconds held, or nil), list = { key }, titles = { [key] = title }, next (key or nil), crossfade,
--     pads = { [name] = server time it ends }, hypeAt (server time HYPE may fire again, or nil) }
--   decks:request(player, verb, value) -> ok, reason?: verbs "Next", "Skip", "Crossfade", "Pad", "Hype"; reasons
--     "NotOn", "NoMusic", "NotListed", "Busy", "Bad"
-- ModuleScript at ServerScriptService.DalbitWork.Decks. Mirror of
-- studio/services/ServerScriptService/DalbitWork/Decks.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeckRules = require(ReplicatedStorage:WaitForChild("DalbitWork"):WaitForChild("DeckRules"))

local Decks = {}
Decks.__index = Decks

-- the instance at a dotted path, and again whenever it (or a folder on its path) is replaced; never waits
local function watch(path: string, onFound: (Instance) -> ())
	local names = string.split(path, ".")
	local function step(parent: Instance, i: number)
		if i > #names then
			onFound(parent)
			return
		end
		local conn
		local function try(child: Instance)
			if not conn or child.Name ~= names[i] then
				return
			end
			conn:Disconnect()
			conn = nil
			local gone
			gone = child.AncestryChanged:Connect(function()
				if child.Parent ~= parent then
					gone:Disconnect()
					step(parent, i)
				end
			end)
			step(child, i + 1)
		end
		conn = parent.ChildAdded:Connect(try)
		local found = parent:FindFirstChild(names[i])
		if found then
			try(found)
		end
	end
	step(game:GetService(names[1]), 2)
end

-- a ModuleScript's table with the functions `needs`, or nil (a module that errors is warned and left out)
local function module(m: Instance, needs: { string })
	if not m:IsA("ModuleScript") then
		return nil
	end
	local ok, t = pcall(require, m)
	if ok and type(t) == "table" then
		for _, fn in needs do
			if type(t[fn]) ~= "function" then
				return nil
			end
		end
		return t
	end
	warn("DalbitWork: " .. m:GetFullName() .. " not used: " .. tostring(t))
	return nil
end

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

function Decks.new(ctx)
	local self = setmetatable({}, Decks)
	self.Kit = ctx.Kit
	self.D = ctx.Kit.Work.Decks
	self.tick = ctx.Kit.Work.Tick
	self.done = ctx.done
	self.push = ctx.push
	self.club = ctx.club
	self.playlists = nil
	self.on = {} -- player -> { zone, deck (DeckRules), crossfade, seenTrack, seenStart, wasPaused, token }
	watch("ServerScriptService.DalbitSound.Playlists", function(m)
		self.playlists = module(m, { "skip", "pick", "list", "current" }) or self.playlists
	end)
	if not self.club then
		watch("ServerStorage." .. ctx.Kit.Npc.Event.folder, function(f)
			self.club = f
			-- a DJ already on when the club state appears
			for player, d in self.on do
				if d.zone == self.D.ClubZone then
					f:SetAttribute(self.D.PlayerDjAttribute, player.UserId)
				end
			end
		end)
	end
	return self
end

-- the zone's music player on the server, or nil
function Decks:player(zone: string): AudioPlayer?
	local name = self.Kit.Sound.Playlists[zone][1]
	for _, p in CollectionService:GetTagged(self.Kit.Sound.Sync.tag) do
		if p.Name == name and p:IsA("AudioPlayer") and p:IsDescendantOf(workspace) then
			return p
		end
	end
	return nil
end

-- the zone's music now: track, start, length, paused
function Decks:music(zone: string): (string?, number?, number?, number?)
	local p = self:player(zone)
	if not p then
		return nil, nil, nil, nil
	end
	local track, start, paused = p:GetAttribute("Track"), p:GetAttribute("TrackStart"), p:GetAttribute("PausedAt")
	local length = if p.TimeLength > 0 then p.TimeLength else nil
	return track, start, length, if type(paused) == "number" then paused else nil
end

local function sync(): Instance?
	return ReplicatedStorage:FindFirstChild("SoundSync")
end

local function setSync(name: string, value: any)
	local s = sync()
	if s then
		s:SetAttribute(name, value)
	end
end

function Decks:start(player: Player, chip)
	local zone = chip.deck
	assert(self.Kit.Sound.Playlists[zone], "Decks.start: no playlist zone " .. tostring(zone))
	self:stop(player)
	local track, start, _, paused = self:music(zone)
	local d = {
		zone = zone, deck = DeckRules.new(), crossfade = self.D.Crossfade.start, seenTrack = track, seenStart = start,
		wasPaused = paused ~= nil, token = 0,
	}
	self.on[player] = d
	setSync(self.D.CrossfadeAttribute .. zone, d.crossfade)
	if zone == self.D.ClubZone and self.club then
		self.club:SetAttribute(self.D.PlayerDjAttribute, player.UserId)
	end
end

function Decks:stop(player: Player)
	local d = self.on[player]
	if not d then
		return
	end
	self.on[player] = nil
	d.token += 1 -- a planned pick is dropped
	setSync(self.D.CrossfadeAttribute .. d.zone, nil)
	if self.club and self.club:GetAttribute(self.D.PlayerDjAttribute) == player.UserId then
		self.club:SetAttribute(self.D.PlayerDjAttribute, nil)
	end
end

-- the deck's pick plays now (SKIP with a NEXT, or the planned pick's timer)
function Decks:pick(d, key: string)
	d.deck.picked = key
	self.playlists.pick(d.zone, key)
end

function Decks:step(_now: number?)
	local now = serverNow()
	for player, d in self.on do
		local track, start, length, paused = self:music(d.zone)
		if DeckRules.changed(d.seenTrack, d.seenStart, track, start, d.deck.picked) then
			d.seenTrack, d.seenStart = track, start
			d.token += 1 -- a pick planned for the old track is dropped
			if DeckRules.seen(d.deck, track) then
				d.deck.picked = nil -- a change the deck didn't make: its pick, if loading, gave way to it
			elseif self.done then
				self.done(player, "Decks")
			end
		end
		d.seenStart = start
		if paused and not d.wasPaused then
			d.deck.next = nil -- the staff's pause overrides the deck
		end
		d.wasPaused = paused ~= nil
		if self.playlists and track and start and not paused then
			local key, delay = DeckRules.plan(d.deck, start, length, now, self.D.NextLead, self.tick)
			if key then
				local token = d.token
				task.delay(delay, function()
					local nowTrack, nowStart, _, nowPaused = self:music(d.zone)
					if self.on[player] == d and d.token == token and nowTrack == track and nowStart == start
						and not nowPaused then
						self:pick(d, key)
					elseif d.deck.picked == key then
						d.deck.picked = nil
					end
				end)
			end
		end
	end
end

function Decks:view(player: Player)
	local d = self.on[player]
	if not d then
		return nil
	end
	local track, start, length, paused = self:music(d.zone)
	local list = (self.playlists and self.playlists.list(d.zone)) or {}
	local titles = {}
	for _, key in list do
		titles[key] = self.Kit.trackTitle(key)
	end
	local assets = self.Kit.Sound.Assets
	return {
		zone = d.zone,
		track = track,
		title = if track and assets[track] then self.Kit.trackTitle(track) else nil,
		start = start,
		length = length,
		paused = paused,
		list = list,
		titles = titles,
		next = d.deck.next,
		crossfade = d.crossfade,
		pads = DeckRules.running(d.deck, serverNow(), self.D),
		hypeAt = DeckRules.hypeReady(d.deck, self.D),
	}
end

function Decks:request(player: Player, verb: string, value: any): (boolean, string?)
	local d = self.on[player]
	if not d then
		return false, "NotOn"
	end
	local D, zone, now = self.D, d.zone, serverNow()
	local ok, reason = true, nil
	if verb == "Crossfade" then
		if type(value) ~= "number" or value ~= value then
			return false, "Bad"
		end
		d.crossfade = DeckRules.fade(value, D)
		setSync(D.CrossfadeAttribute .. zone, d.crossfade)
	elseif verb == "Pad" then
		if type(value) ~= "string" then
			return false, "Bad"
		end
		if DeckRules.pad(d.deck, value, now, D) then
			setSync(D.PadAttribute .. zone .. "_" .. value, now)
		else
			ok, reason = false, if table.find(D.Pads, value) then "Busy" else "Bad"
		end
	elseif verb == "Hype" then
		if DeckRules.hype(d.deck, now, D) then
			setSync(D.HypeAttribute .. zone, now)
		else
			ok, reason = false, "Busy"
		end
	elseif not self.playlists then
		return false, "NoMusic"
	elseif verb == "Next" then
		if type(value) ~= "string" then
			return false, "Bad"
		end
		if d.deck.next == value then
			d.deck.next = nil
		elseif not DeckRules.queue(d.deck, value, self.playlists.list(zone) or {}) then
			ok, reason = false, "NotListed"
		end
	elseif verb == "Skip" then
		d.token += 1 -- a planned pick gives way
		local key = d.deck.next
		if key then
			d.deck.next = nil
			self:pick(d, key)
		else
			self.playlists.skip(zone)
		end
	else
		return false, "Bad"
	end
	if self.push then
		self.push(player)
	end
	return ok, reason
end

return Decks
