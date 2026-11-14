--!strict
-- A DJ's body in the booth (ClubLife's DJs: Hina, the B2B DJs, a guest set's lent body): its role and slot for the
-- clients, its act each Tick and its scripted walks on the anchored root. State in the venue's ClubLifeState (S, first
-- in every call that reads it); the tempo is ClubLifeMusic's.
--
--   ClubLifeDj.setRole(npc, role)    -- npc.role and its DjRole attribute (Kit.ClubLife.Client's DjPrimary, DjHype,
--                                    -- DjLeaving)
--   ClubLifeDj.showSlot(npc)         -- where a DJ stands for the clients (DjSlot): its slot, or DjWalking while a
--                                    -- scripted walk moves it or it stands aside for the deck DJ's load (standAside:
--                                    -- no prep there)
--   ClubLifeDj.atSpot(S, feet) -> CFrame -- a DJ at a spot faces the crowd exactly (B.Facing, plan -x), so its gear
--                                    -- animations' targets hold
--   ClubLifeDj.djLoop(S, npc)           -- the DJ's act, by its role, each Tick, till its body goes or the club gives a
--                                    -- lent body back (npc.djStop): below
--   ClubLifeDj.djWalk(S, npc, pts, face?)
--       -- walks a DJ along pts (feet positions, the first where it stands) at WalkSpeed, its walk playing at the
--       -- stride's rate, facing the way it goes, or the world direction face throughout when given (a sidestep: the
--       -- booth is narrower than a body is wide); then it faces the crowd (atSpot). Its root is anchored: it moves by
--       -- CFrame (a tween per leg). A later walk (cancelWalk) supersedes it
--   ClubLifeDj.cancelWalk(npc)       -- stops a DJ's scripted walk where it is (the walk returns; the next takes over)
--   ClubLifeDj.djWalks(S, walks)        -- runs each walk ({ npc, pts, face }) at once and waits for them all
--
-- The act: the primary rotates the DjLoops every DjLoopTime seconds (never the same twice running); a hype DJ dances
-- (the club's Dances, its move changing every MoveChange seconds); either reacts now and then (a DjReacts move,
-- DjReactChance at each DjReactGap). A walking DJ (moving) leaves its animation to the walk, and picks again once it
-- stops. These are the base layer: each client's DjGear plays the gear over them (Action3); the deck's DjLoops stop
-- once the gear set is uploaded (B2B.deckLoops), its arms the gear layer's alone. The DJ's own loop is started on the
-- beat and locked to it every LockTick (ClubLifeMusic.djStart, djSteer); a hype DJ's dances are ClubDance's, which
-- plays and locks them.
-- With the clients playing the NPCs (ClubAnim.on, brief 61 item 242) the server plays none of these: the loop is
-- published as its record (ClubLifeMusic.djRecord, through NpcBody.setAction) and again each LockTick its track's key or
-- rate has changed, a react is a Server-clock one-shot (ClubAnim.shot), and a walk's legs are Path records (ClubAnim.walk:
-- the body set on each leg's start pose, and on its end pose once the leg's time is up; each client moves it between and
-- plays its gait from the leg's speed). A cancelled walk stops where its path has it (ClubAnim.cancel).
-- Mirror of studio/club/ClubLifeDj.luau in the project folder.
local TweenService = game:GetService("TweenService")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")
local Rules = require("./ClubLifeRules")
local Music = require("./ClubLifeMusic")
local Spots = require("./ClubLifeSpots")
local Dancer = require("./ClubLifeDancer")
local ClubAnim = require("./ClubAnim")

local Kit, NpcBody, B2B = D.Kit, D.NpcBody, D.B2B
local C = Kit.ClubLife
local CL = C.Client
local B = C.B2B
local HYPE, LEAVING = CL.DjHype, CL.DjLeaving

export type Walk = { npc: State.Npc, pts: { Vector3 }, face: Vector3? }
type Act = {
	loops: { [string]: AnimationTrack },
	reacts: { [string]: AnimationTrack },
	loopNames: { string },
	reactNames: { string },
	current: string?,
	acting: string?,
	stop: number,
	nextReact: number,
	nextLock: number,
	playing: AnimationTrack?,
	playingName: string?,
	published: { track: string?, rate: number }?, -- the clients' play: the loop's last record's song and rate
}

type S = State.State

local ClubLifeDj = {}

local function draw(S: S, lo: number, hi: number): number
	return S.rng:NextInteger(lo, hi)
end

function ClubLifeDj.setRole(npc: State.Npc, role: string?)
	npc.role = role
	npc.model:SetAttribute(CL.DjRole, role)
end

function ClubLifeDj.showSlot(npc: State.Npc)
	npc.model:SetAttribute(CL.DjSlot, if npc.moving or npc.aside then CL.DjWalking else npc.slot)
end

function ClubLifeDj.atSpot(S: S, feet: Vector3): CFrame
	return NpcBody.facing(feet, feet + S.geo.boothFacing)
end

-- the DJ's loops and reacts, loaded; its dances and drop move too
local function loadAct(npc: State.Npc): Act
	local loops = NpcBody.loadSet(npc, C.DjLoops, Enum.AnimationPriority.Action, true)
	local reacts = NpcBody.loadSet(npc, C.DjReacts, Enum.AnimationPriority.Action2, false)
	Spots.loadDances(npc)
	npc.dropTrack = NpcBody.loadTrack(npc.animator, C.Anim[B.DropMove], Enum.AnimationPriority.Action2, false)
	-- the deck's loops: none once the gear set is uploaded (B2B.deckLoops); the clients' gear layer covers its time
	local loopNames, reactNames = {}, {}
	for _, n in B2B.deckLoops(C.DjLoops, C.Anim, C.Gear.Uploaded) do
		-- loadSet's map holds only the loaded names: a lookup of another name is nil
		if (loops[n] :: AnimationTrack?) ~= nil then
			table.insert(loopNames, n)
		end
	end
	for _, n in C.DjReacts do
		-- as above: a react that did not load is absent
		if (reacts[n] :: AnimationTrack?) ~= nil then
			table.insert(reactNames, n)
		end
	end
	return {
		loops = loops,
		reacts = reacts,
		loopNames = loopNames,
		reactNames = reactNames,
		current = nil,
		acting = nil,
		stop = 0,
		nextReact = 0,
		nextLock = 0,
		playing = nil,
		playingName = nil,
		published = nil,
	}
end

-- the DJ's own loop playing (a DjLoops move), started on the beat
local function play(S: S, npc: State.Npc, a: Act, track: AnimationTrack?, name: string?)
	if ClubAnim.on() then
		local rec = if track ~= nil and name ~= nil then Music.djRecord(S, name) else nil
		if rec ~= nil then
			ClubAnim.mark(npc, S.venue.id)
		end
		NpcBody.setAction(npc, track, rec)
		a.playing, a.playingName = track, name
		a.published = if rec ~= nil then { track = rec.track, rate = rec.rate } else nil
		return
	end
	NpcBody.setAction(npc, track)
	a.playing, a.playingName = track, name
	if track ~= nil and name ~= nil then
		Music.djStart(S, track, name)
	end
end

-- a new act: by its role, the next dance (hype) or loop (primary)
local function newAct(S: S, npc: State.Npc, a: Act, now: number)
	a.acting = npc.role
	if a.acting == HYPE then
		Dancer.danceTrack(S, npc)
		a.playing, a.playingName = nil, nil
		a.stop = now + S.rng:NextNumber(C.MoveChange[1], C.MoveChange[2])
	else
		if #a.loopNames == 0 then
			play(S, npc, a, nil, nil)
		else
			local current = Rules.pickLoop(a.loopNames, a.current, function(lo: number, hi: number): number
				return draw(S, lo, hi)
			end)
			a.current = current
			play(S, npc, a, a.loops[current], current)
		end
		a.stop = now + S.rng:NextNumber(C.DjLoopTime[1], C.DjLoopTime[2])
	end
	a.nextReact = now + S.rng:NextNumber(C.DjReactGap[1], C.DjReactGap[2])
end

-- one Tick of a DJ standing at its spot
local function actTick(S: S, npc: State.Npc, a: Act)
	local now = os.clock()
	if npc.role ~= a.acting or now >= a.stop then
		newAct(S, npc, a, now)
	end
	if now >= a.nextReact then
		a.nextReact = now + S.rng:NextNumber(C.DjReactGap[1], C.DjReactGap[2])
		if #a.reactNames > 0 and S.rng:NextNumber() < C.DjReactChance then
			local name = a.reactNames[S.rng:NextInteger(1, #a.reactNames)]
			if ClubAnim.on() then
				ClubAnim.shot(npc, C.Anim[name], {
					priority = ClubAnim.names().Priority.Action2,
					fade = C.Fade,
					rate = Music.djRate(S, name),
					name = name,
				})
			else
				a.reacts[name]:Play(C.Fade)
				a.reacts[name]:AdjustSpeed(Music.djRate(S, name))
			end
		end
	end
	-- the loop's rate and lock: an event or track change takes at once, drift is pulled back onto the beat
	local playing, playingName = a.playing, a.playingName
	if playing ~= nil and now >= a.nextLock then
		a.nextLock = now + C.LockTick
		if ClubAnim.on() then
			local rec = Music.djRecord(S, playingName :: string)
			local last = a.published
			if rec ~= nil and (last == nil or last.track ~= rec.track or last.rate ~= rec.rate) then
				play(S, npc, a, playing, playingName)
			end
		else
			Music.djSteer(S, playing, playingName :: string)
		end
	end
end

function ClubLifeDj.djLoop(S: S, npc: State.Npc)
	local a = loadAct(npc)
	NpcBody.animate(npc)
	npc.djStop = nil
	-- a lent body (the guest set's) stops once the club gives it back (djStop)
	while npc.model.Parent ~= nil and not npc.djStop do
		if npc.moving or npc.role == nil or npc.role == LEAVING then
			-- walking, or on its way in or out: the walk animates it
			a.acting, a.playing = nil, nil
		else
			actTick(S, npc, a)
		end
		task.wait(C.Tick)
	end
end

-- the walk animation at the stride's rate
local function startGait(npc: State.Npc)
	local name, rate = NpcBody.gait(C.WalkSpeed, npc.humanoid.HipHeight / C.StrideHipHeight, false, npc.cfg)
	NpcBody.setBase(npc, name)
	local track = npc.baseTracks[name]
	if track ~= nil then
		track:AdjustSpeed(rate)
	end
end

-- the clients' play: the walk's legs (ClubAnim.walk), then the crowd-facing pose at its end; false when cut short or
-- superseded
local function clientWalk(S: S, npc: State.Npc, id: number, pts: { Vector3 }, face: Vector3?): boolean
	local legs: { ClubAnim.Leg } = {}
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local d = (b - a).Magnitude
		if d > 0 then
			table.insert(
				legs,
				{ from = a, to = b, look = if face ~= nil then face else (b - a).Unit, seconds = d / C.WalkSpeed }
			)
		end
	end
	local done = ClubAnim.walk(npc, legs, function(): boolean
		return npc.walkId == id and npc.model.Parent ~= nil
	end)
	if done and npc.model.Parent ~= nil then
		ClubAnim.pose(npc, pts[#pts], S.geo.boothFacing)
	end
	return done or (npc.walkId == id and npc.model.Parent == nil)
end

function ClubLifeDj.djWalk(S: S, npc: State.Npc, pts: { Vector3 }, face: Vector3?)
	local id = (if npc.walkId ~= nil then npc.walkId else 0) + 1 -- a later walk (cancelWalk) supersedes this one
	npc.walkId = id
	npc.moving = true
	ClubLifeDj.showSlot(npc)
	NpcBody.setAction(npc, nil)
	startGait(npc)
	local up = Vector3.new(0, NpcBody.rootHeight(npc), 0)
	if ClubAnim.on() then
		if not clientWalk(S, npc, id, pts, face) then
			return
		end
		NpcBody.setBase(npc, N.Base.Idle)
		npc.moving = false
		ClubLifeDj.showSlot(npc)
		return
	end
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local d = (b - a).Magnitude
		if d > 0 and npc.model.Parent ~= nil then
			local dir = if face ~= nil then face else (b - a).Unit
			npc.root.CFrame = CFrame.lookAt(a, a + dir) + up
			local info = TweenInfo.new(d / C.WalkSpeed, Enum.EasingStyle.Linear)
			local tween = TweenService:Create(npc.root, info, { CFrame = CFrame.lookAt(b, b + dir) + up })
			npc.tween = tween
			tween:Play()
			tween.Completed:Wait()
			if npc.walkId ~= id then
				return
			end
		end
	end
	if npc.model.Parent ~= nil then
		npc.root.CFrame = ClubLifeDj.atSpot(S, pts[#pts]) + up
	end
	NpcBody.setBase(npc, N.Base.Idle)
	npc.moving = false
	ClubLifeDj.showSlot(npc)
end

function ClubLifeDj.cancelWalk(npc: State.Npc)
	npc.walkId = (if npc.walkId ~= nil then npc.walkId else 0) + 1
	if npc.tween ~= nil then
		npc.tween:Cancel()
		npc.tween = nil
	end
	if ClubAnim.on() then
		ClubAnim.cancel(npc)
	end
end

function ClubLifeDj.djWalks(S: S, walks: { Walk })
	local left = #walks
	for _, w in walks do
		task.spawn(function()
			ClubLifeDj.djWalk(S, w.npc, w.pts, w.face)
			left -= 1
		end)
	end
	while left > 0 do
		task.wait(C.Tick)
	end
end

return table.freeze(ClubLifeDj)
