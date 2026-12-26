--!strict
-- A DJ visit through Celeb's adapter, the house and ECLIPSE. The player hand, animation and rail walks
-- are controlled here. Each trip can wake after a new visit has borrowed the very same body.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/guestloan.luau kit studio/npc/tests/kit.luau studio/npc/LifeCelebParty.luau studio/club/ClubLifeTrip.luau studio/club/ClubLifeGuest.luau studio/services/ServerScriptService/DalbitCeleb/Celeb.luau studio/club/ClubLifeSetup.luau studio/club/ClubLifeBooth.luau
local kitSrc, host, houseSrc, tripSrc, guestSrc, celebSrc, setupSrc, boothSrc = ...
local Kit, Plan = require("./KitShim")(kitSrc, host)
local Board = require("../GuestSet")
local Flag = require("../GuestSetFlag")
local Names = require("../ClubLifeNames")
local B2B = require("../B2B")
local Life = require("../../npc/LifeNames")
local Rules = require("../../services/ServerScriptService/DalbitCeleb/CelebRules")
local C, CL = Kit.Celeb, Kit.ClubLife.Client
local STAR = "hexa"
local GROUP = C.Stars[STAR].guestSet.rail

local function nop() end
local function attributes(): any
	local attrs: { [string]: unknown } = {}
	return {
		GetAttribute = function(_: any, name: string)
			return attrs[name]
		end,
		SetAttribute = function(_: any, name: string, value: unknown)
			attrs[name] = value
		end,
	}
end

local function resume(t: thread)
	local ok, err = coroutine.resume(t)
	assert(ok, tostring(err))
end

local function harness(): any
	Board.reset()
	local h: any = { handed = true, home = {}, cfg = {}, ended = 0, rail = {}, backs = 0, trips = {}, now = 0 }
	local npc: any = { model = attributes(), root = {}, cfg = h.cfg }
	npc.model.Parent = h.home
	local m: any = { name = STAR, star = STAR, npc = npc, want = { away = true } }
	local p: any = {
		members = { m },
		state = Life.State.Stay,
		clubVenue = C.GuestSet.venue,
		epoch = 1,
		itinerary = {
			C.GuestSet.venue,
		},
		leg = 1,
	}
	h.member, h.party, h.npc = m, p, npc
	local hina = { slot = CL.DjDeck, model = attributes(), root = {} }
	local function route(side: number)
		return B2B.route({ 0, 0 }, side, Plan, Kit.ClubLife.B2B)
	end
	local handover = 0
	for i, point in route(1) do
		if point.walk then
			handover = i
		end
	end
	local S: any = {
		djs = { hina },
		primary = 1,
		tripSide = {},
		trips = {},
		bodies = {},
		benched = {},
		early = {},
		kinds = {},
		gapLegs = {},
		npcs = {},
		clubDance = { npcs = {} },
		crowd = {},
		cfg = {},
		clubState = attributes(),
		guestEnded = {
			Fire = function(_: any, id: string, played: boolean)
				assert(id == STAR, "Ended named a different star")
				h.ended += 1
				h.played = played
			end,
		},
		geo = {
			route = route,
			routeFeet = function()
				return 0
			end,
			worldDir = nop,
			djSpot = function()
				return 0
			end,
			planOf = function()
				return 0, 0
			end,
			Route = { Handover = handover, Vestibule = 3 },
		},
		connections = {},
		config = { Destroy = nop },
	}
	h.S = S
	function S.crowd.Destroy()
		assert(npc.model.Parent == h.home and m.lent == nil, "crowd destroyed before return")
		h.destroyed = true
	end
	local deps = {
		Kit = Kit,
		ClubNames = {},
		GuestSet = Board,
		HouseRules = require("../../npc/HouseRules"),
		Machine = require("../../npc/Machine"),
		Lifts = {
			doors = function()
				return {}
			end,
		},
		CueClock = require("../CueClock"),
		B2B = B2B,
		Claims = {
			releaseAll = function()
				assert(not h.failClaims, "fixture: club claim release failed")
			end,
		},
		NpcBody = {
			hold = function(n: any, on: boolean)
				n.root.Anchored = on
			end,
			setAction = nop,
			rootHeight = function()
				return 0
			end,
		},
	}
	local modules: any = {
		LifeNames = Life,
		LifeState = { partySet = { [p] = true } },
		LifeDeps = deps,
		LifeBodies = { overlay = nop },
		["./NpcAnimNames"] = require("../../npc/NpcAnimNames"),
		["./NpcAnimSlots"] = { clearPath = nop },
		["./ClubLifeDeps"] = deps,
		["./ClubLifeNames"] = Names,
		["./ClubLifeRules"] = require("../ClubLifeRules"),
		["./ClubLifeAside"] = require("../ClubLifeAside"),
		["./GuestSetFlag"] = Flag,
		["./ClubLifeDeck"] = {
			lineAway = function()
				return false
			end,
		},
		["./ClubLifeHold"] = {
			handed = function()
				return h.handed
			end,
		},
		["./ClubLifeSpeech"] = { setEnd = nop },
		["./ClubLifeMusic"] = {
			PLAYERS = string.split(CL.DjPlayers, ","),
			playing = function()
				return h.playing
			end,
			swapAt = nop,
		},
		["./ClubLifeDoors"] = { stop = nop },
		["./ClubThrow"] = { stop = nop },
		["./ClubLifeDj"] = {
			atSpot = function()
				return 0
			end,
			showSlot = nop,
			setRole = function(n: any, r: string)
				n.role = r
				n.model:SetAttribute(CL.DjRole, r)
			end,
			djLoop = nop,
			djWalk = function(_: any, b: any)
				if h.pause then
					coroutine.yield()
				end
				if b.guestRequest ~= nil then
					b.moving = false
				end
			end,
			djWalks = nop,
			cancelWalk = nop,
		},
		["./CelebRules"] = Rules,
		["./CelebRuntime"] = require("../../services/ServerScriptService/DalbitCeleb/CelebRuntime"),
		["./CelebLookData"] = require("../../services/ServerScriptService/DalbitCeleb/CelebLookData"),
		["./CelebHeld"] = { new = nop },
		["./CelebPrompts"] = { new = nop },
		Kit = Kit,
		ClubNames = { Inst = { DalbitClub = "DalbitClub" } },
	}
	local boardModule = {
		IsA = function()
			return true
		end,
	}
	modules[boardModule] = Board
	local service: any = { DalbitBuild = { Kit = "Kit" }, DalbitClub = { ClubNames = "ClubNames" }, DalbitMix = {} }
	function service.FindFirstChild(_: any, key: string)
		if key == "GuestSet" then
			return if h.unavailable then nil else boardModule
		end
		return service
	end
	function service.IsA()
		return true
	end
	local function load(src: string): any
		local exe, issue = loadstring(src)
		assert(exe, tostring(issue))
		local env: any = {
			Vector3 = {
				new = function()
					return 0
				end,
			},
			game = {
				GetService = function()
					return service
				end,
			},
			Random = {
				new = function()
					return Rules.rng(1, 0)
				end,
			},
			os = {
				clock = function()
					return h.now
				end,
			},
			script = {
				Parent = setmetatable({}, {
					__index = function(_: any, k: string)
						return k
					end,
				}),
			},
			require = function(k: any)
				return modules[k] or {}
			end,
			warn = print,
			task = {
				wait = coroutine.yield,
				spawn = function(fn: any, ...: any)
					local th = coroutine.create(fn)
					local ok, err = coroutine.resume(th, ...)
					assert(ok, tostring(err))
					if coroutine.status(th) == "suspended" then
						table.insert(h.trips, th)
					end
				end,
			},
		}
		setmetatable(env, { __index = getfenv() })
		setfenv(exe, env)
		return exe()
	end
	modules["./ClubLifeBooth"] = load(boothSrc)
	modules["./ClubLifeTrip"] = load(tripSrc)
	h.Guest = load(guestSrc)
	modules["./ClubLifeGuest"] = h.Guest
	h.Setup = load(setupSrc)
	h.Visit = load(houseSrc)
	local R = load(celebSrc)
	h.R = R
	local function enter(act: string, handle: any): any
		assert(R.visit(act), "could not start " .. act)
		local v = R.waiting()[1]
		R.entered(v, handle)
		return v
	end
	local rail = enter(GROUP, {
		seated = function()
			return true
		end,
		seatPoints = nop,
		walking = nop,
		arrived = nop,
		away = function(id: string, _spot: any, _floor: any, _holds: any, o: any)
			assert(not h.rail[id], "duplicate rail claim")
			h.rail[id] = o.claim
			return true
		end,
		back = function(id: string)
			assert(h.rail[id], "rail released twice")
			h.rail[id] = nil
			h.backs += 1
		end,
	})
	h.count = #rail.stars
	function h.borrow()
		local handle = h.Visit.handleFor(p)
		handle.away = function()
			m.want = { away = true }
			return true
		end
		handle.arrived = function()
			return true
		end
		h.visit = enter(STAR, handle)
		R.step(nil)
		R.step(nil)
		R.step(nil)
	end
	return h
end

local function returned(h: any, ended: number)
	local S, n = h.S, h.npc
	assert(not h.Visit.lent(h.party) and not Board.showing(STAR), "loan still held")
	assert(
		S.guest == nil and S.trips[STAR] == nil and S.bodies[STAR] == nil and S.kinds[STAR] == nil,
		"trip still registered"
	)
	assert(not S.clubState:GetAttribute(Flag.Attr) and h.ended == ended, "flag or Ended count after return")
	assert(next(h.rail) == nil and h.backs == h.count, "every rail member must return once")
	assert(n.model.Parent == h.home and n.cfg == h.cfg and not n.root.Anchored, "body not restored to the house")
	assert(
		not n.model:GetAttribute(CL.DjRole) and table.find(S.djs, n) == nil and n.guestRequest == nil,
		"guest still in booth"
	)
end

local function held(h: any)
	local S, n = h.S, h.npc
	assert(h.Visit.lent(h.party) and Board.showing(STAR), "loan lost during hold")
	assert(S.guest.phase == Names.Phase.In and S.trips[STAR] and S.bodies[STAR] == n, "guest not waiting in booth")
	assert(S.clubState:GetAttribute(Flag.Attr) and S.djs[2] == n, "guest flag or slot lost")
	assert(n.model.Parent == S.crowd and n.cfg == S.cfg and n.root.Anchored, "club lost body during hold")
	assert(next(h.rail) ~= nil and h.backs == 0, "rail released too soon")
end

local function start(): any
	local h = harness()
	h.borrow()
	h.Guest.step(h.S)
	h.Guest.step(h.S)
	return h
end
local due = C.LentLimit + 1
do
	local h = start()
	h.handed = false
	h.Guest.step(h.S)
	for i = 0, C.Stars[STAR].guestSet.tracks do
		h.playing = { key = tostring(i), pos = 0, now = i, paused = false, length = 1 }
		h.Guest.step(h.S)
	end
	assert(h.played == true and h.Visit.lent(h.party), "a complete set should walk out before hand-back")
	resume(h.trips[1])
	h.Guest.step(h.S)
	returned(h, 1)
	print("PASS  a full guest set hands back the deck and walks out")
end
do
	local h = start()
	h.failClaims = true
	for _ = 1, 2 do
		assert(h.Visit.reclaim(h.party, due) == 0, "failed restoration released the loan")
		assert(h.Visit.lent(h.party) and Board.showing(STAR) and h.ended == 0, "failed cleanup lost exclusion")
	end
	h.failClaims = false
	assert(h.Visit.reclaim(h.party, due) == 1, "cleanup retry did not restore body")
	returned(h, 1)
	print("PASS  a failed restoration does not permit a partial hand-back")
end
do
	local h = start()
	local trader = { slot = 2, model = attributes() }
	table.insert(h.S.djs, trader)
	h.handed = false
	h.pause = true
	local swap = coroutine.create(function()
		h.Guest.step(h.S)
	end)
	resume(swap)
	assert(trader.slot ~= h.S.djs[1].slot, "a handover claimed the trader's occupied slot")
	assert(h.Visit.reclaim(h.party, due) == 1, "handover retained guest")
	resume(swap)
	returned(h, 1)
	assert(h.S.djs[2] == trader and trader.slot == 2, "interrupted handover moved the trader")
	print("PASS  interrupted handover keeps the trader's occupied slot")
end
do
	local h = start()
	local loan = h.member.lent.loan
	local oldTrip = h.S.guest.releaseTrip
	for _, now in { C.LentLimit - 1, C.LentLimit } do
		h.now = now
		assert(h.Visit.reclaim(h.party, now) == 0, "loan reclaimed early")
		h.Guest.step(h.S)
		resume(h.trips[1])
		held(h)
	end
	h.now = due
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	returned(h, 1)
	assert(
		h.handed and h.member.want.kind == Life.Want.Club and h.played == false,
		"player hand changed or guest did not resume"
	)
	h.R.gone(h.visit)
	h.backs = 0
	h.borrow()
	h.Guest.step(h.S)
	resume(h.trips[1])
	loan.returned()
	oldTrip()
	assert(not Board.revoke(loan), "stale revoke accepted")
	held(h)
	print("PASS  held through limit, returned immediately after, stale wake and callback after reloan")
end

do
	local h = harness()
	h.borrow()
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	returned(h, 0)
	h = harness()
	h.borrow()
	for side in Kit.ClubLife.B2B.Wait do
		table.insert(h.S.djs, { slot = side })
	end
	h.Guest.step(h.S)
	assert(h.S.guest.phase == Names.Phase.Wait, "full booth should keep guest waiting")
	h.Setup.teardown(h.S)
	assert(h.destroyed, "crowd survived shutdown")
	returned(h, 1)
	print("PASS  queued expiry and waiting guest shutdown")
end

do
	local h = start()
	local gather = {}
	h.member.want = gather
	h.Visit.takeBack(h.party)
	assert(h.member.want == gather, "gather walk changed")
	returned(h, 1)
	h = start()
	h.Setup.teardown(h.S)
	assert(h.destroyed, "crowd survived shutdown")
	returned(h, 1)
	h = start()
	h.npc.model.Parent = nil
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	assert(
		h.npc.model.Parent == nil and not h.Visit.lent(h.party) and not Board.showing(STAR),
		"missing body resurrected or still lent"
	)
	assert(
		h.backs == h.count and h.S.guest == nil and h.member.want.away,
		"missing guest resumed movement or retained rail"
	)
	print("PASS  departure preserves gather, teardown returns before destruction, missing body stays gone")
end

do
	local h = start()
	h.handed = false
	h.Guest.step(h.S)
	assert(h.S.guest.phase == Names.Phase.Deck, "guest never took the deck")
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	returned(h, 1)
	assert(h.S.primary == 1 and h.S.djs[1].slot == CL.DjDeck, "Hina did not recover the deck")
	h = start()
	h.R.sendHome(STAR)
	h.Guest.step(h.S)
	assert(h.S.guest.phase == Names.Phase.Out and h.Visit.lent(h.party), "stopped trip must walk out")
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	returned(h, 1)
	h = start()
	h.R.sendHome(STAR)
	h.Guest.step(h.S)
	resume(h.trips[1])
	h.Guest.step(h.S)
	returned(h, 1)
	print("PASS  deck expiry, interrupted walkout and normal stopped walkout")
end

do
	local h = harness()
	h.pause = true
	h.borrow()
	h.Guest.step(h.S)
	assert(h.S.gapLegs[h.npc] ~= nil, "trip failed to enter gap")
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	resume(h.trips[1])
	assert(h.S.gapLegs[h.npc] == nil, "trip left gap occupied")
	returned(h, 1)
	h = start()
	h.unavailable = true
	assert(h.Visit.reclaim(h.party, due) == 0, "no club confirmation yet")
	h.R.step(nil)
	held(h)
	h.unavailable = false
	assert(h.Visit.reclaim(h.party, due) == 1, "due loan did not return exactly once")
	returned(h, 1)
	print("PASS  suspended movement and failed release retain exclusive ownership")
end

do
	local h = harness()
	assert(Board.start(h.npc, STAR), "initial request refused")
	h.borrow()
	assert(not h.Visit.lent(h.party) and h.member.want.kind == Life.Want.Club, "declined loan stalled the house")
	assert(Board.showing(STAR) and next(h.rail) == nil and h.ended == 0, "refusal affected existing request")
	Board.reset()
	print("PASS  refused start leaves the existing request intact")
end
