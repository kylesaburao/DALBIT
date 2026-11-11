--!strict
-- Moments: the server's bought moments (brief 61 item 31): a drone show over the skyline and a confetti burst over
-- ECLIPSE. One runs at a time per server and the rest wait (MomentQueue); each shows its buyer's name as a banner for
-- everyone when it starts. A paid moment is recorded as owed by the store and cleared (store.momentDone) when it has run;
-- the owed ones in a buyer's profile are queued again when they join, never twice. A confetti may be bought only while
-- the buyer is in ECLIPSE (before the prompt: canBuy); a paid one that has arrived runs even if the buyer has left. The
-- VIP's free daily confetti (freeRequest) costs nothing and is used once per UTC day. All the outside world comes in as
-- ports (the runtime glue is MomentsRuntime), so tests/moments.luau drives it with fakes.
--   Moments.new(d) -> Moments    d: Ports below
--   moments.canBuy(kind, userId) -> (boolean, string?)   the pre-prompt check (the store's momentOk); reasons are
--                                MomentRules.Reason's
--   moments.bought(userId, kind, purchaseId)   the store's momentBought: queue it (accepted even over the max)
--   moments.playerReady(userId)  the buyer's profile is live: its owed moments not already queued are queued
--   moments.freeRequest(userId) -> (boolean, string?)   the FreeMoment action
--   moments.dronesEnded()        the sky's drone show ended (SkyMoments.onDronesEnded): finishes ours, or retries one
--                                that waited for a staff show
--   moments.view(v, staff) -> MomentRules.View   the State's `moments` for a player whose profile view is v
-- A drone show the sky refuses because a staff show is live waits for that show's end and starts again; any other
-- refusal is tried again after cfg.MomentRetry.Gap, cfg.MomentRetry.Tries times, then the moment is dropped with a
-- warning (a paid one stays owed in the profile and is queued again on the buyer's next join).
-- Types: Ports, Config, Moments. Owner: the profile server. Values: Kit.Store. Offline test: tests/moments.luau.
-- ModuleScript at ServerScriptService.DalbitProfile.Moments. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/Moments.luau in the project folder.
local MomentQueue = require("./MomentQueue")
local MomentRules = require("./MomentRules")

local Moments = {}

export type Config = {
	VipPass: string,
	MomentQueueMax: number,
	MomentWords: MomentRules.Words,
	MomentAnonymous: string,
	MomentNameMax: number,
	MomentRetry: { Tries: number, Gap: number },
	Moments: { [string]: any },
}
export type Owed = { kind: string, purchaseId: string }
export type Ports = {
	cfg: Config,
	startDrones: () -> string, -- a MomentRules.Start
	confetti: () -> boolean,
	confettiSeconds: () -> number,
	inEclipse: (userId: number) -> boolean,
	banner: (text: string) -> boolean,
	momentDone: (userId: number, purchaseId: string) -> boolean, -- may yield
	canUse: (userId: number, key: string) -> boolean, -- the store's: a pass held, or STAFF
	nameOf: (userId: number) -> string?,
	owed: (userId: number) -> { Owed }?, -- the buyer's owed moments, nil while their profile isn't live
	lastFree: (userId: number) -> number?,
	recordFree: (userId: number, day: number) -> boolean,
	today: () -> number, -- the UTC day number
	delay: (seconds: number, fn: () -> ()) -> (),
	spawn: (fn: () -> ()) -> (),
	changed: () -> (), -- the queue changed: each player's State is sent again
	warn: (reason: string, message: string) -> (),
}
export type Moments = {
	canBuy: (kind: string, userId: number) -> (boolean, string?),
	bought: (userId: number, kind: string, purchaseId: string) -> (),
	playerReady: (userId: number) -> (),
	freeRequest: (userId: number) -> (boolean, string?),
	dronesEnded: () -> (),
	view: (v: { passes: { [string]: boolean }, lastFreeMoment: number? }, staff: boolean) -> MomentRules.View,
}

local KIND, START = MomentRules.Kind, MomentRules.Start
-- what the slot is doing: nothing, starting (asking the sky or the club), waiting for a staff show to end, waiting to
-- ask again, or showing
local PHASE = table.freeze({ Idle = "Idle", Waiting = "Waiting", Retrying = "Retrying", Showing = "Showing" })

function Moments.new(d: Ports): Moments
	local cfg = d.cfg
	local queue = MomentQueue.new(cfg.MomentQueueMax)
	local phase = PHASE.Idle
	local token = 0 -- the moment in the slot now: a delayed step of an earlier one finds a new token and stops
	local attempts = 0
	local begin: (entry: MomentQueue.Entry) -> ()

	local function complete(done: boolean)
		local entry = queue.finish()
		token += 1
		phase = PHASE.Idle
		if entry ~= nil and done and entry.purchaseId ~= nil then
			local pid = entry.purchaseId
			d.spawn(function()
				if not d.momentDone(entry.userId, pid) then
					d.warn("done:" .. pid, "Moments: purchase " .. pid .. " ran but its owed record was not cleared")
				end
			end)
		end
		d.changed()
	end

	local function pump()
		if phase ~= PHASE.Idle then
			return
		end
		local entry = queue.startNext()
		if entry ~= nil then
			attempts = 0
			d.changed()
			begin(entry)
		end
	end

	local function showing(entry: MomentQueue.Entry, mine: number)
		phase = PHASE.Showing
		local text = MomentRules.banner(cfg.MomentWords, entry.kind, entry.name, cfg.MomentNameMax, cfg.MomentAnonymous)
		if text == nil or not d.banner(text) then
			d.warn("banner:" .. entry.kind, "Moments: the banner for " .. entry.kind .. " could not be shown")
		end
		if entry.kind == KIND.Confetti then
			d.delay(d.confettiSeconds(), function()
				if token == mine then
					complete(true)
					pump()
				end
			end)
		end
	end

	local function retry(entry: MomentQueue.Entry, mine: number)
		attempts += 1
		if attempts > cfg.MomentRetry.Tries then
			d.warn(
				"drop:" .. entry.kind,
				"Moments: " .. entry.kind .. " could not start: dropped (a paid one stays owed)"
			)
			complete(false)
			pump()
			return
		end
		phase = PHASE.Retrying
		d.delay(cfg.MomentRetry.Gap, function()
			if token == mine and phase == PHASE.Retrying then
				begin(entry)
			end
		end)
	end

	begin = function(entry: MomentQueue.Entry)
		local mine = token
		local result = START.Started
		if entry.kind == KIND.DroneShow then
			result = d.startDrones()
		elseif not d.confetti() then
			result = START.Unavailable
		end
		if result == START.Started then
			showing(entry, mine)
		elseif result == START.Live then
			phase = PHASE.Waiting
		else
			retry(entry, mine)
		end
	end

	local function nameFor(userId: number): string
		return d.nameOf(userId) or ""
	end

	local function queued(entry: MomentQueue.Entry): boolean
		if not queue.add(entry) then
			return false
		end
		d.changed()
		pump()
		return true
	end

	local function vipHeld(userId: number): boolean
		return d.canUse(userId, cfg.VipPass)
	end

	return {
		canBuy = function(kind: string, userId: number): (boolean, string?)
			return MomentRules.canBuy(kind, queue.isFull(), d.inEclipse(userId))
		end,
		bought = function(userId: number, kind: string, purchaseId: string)
			if cfg.Moments[kind] == nil then
				d.warn("kind:" .. kind, "Moments: purchase " .. purchaseId .. " is of an unknown moment " .. kind)
				return
			end
			queued({ kind = kind, userId = userId, name = nameFor(userId), purchaseId = purchaseId, free = false })
		end,
		playerReady = function(userId: number)
			local owed = d.owed(userId)
			if owed == nil then
				d.warn("owed:" .. userId, "Moments: the owed moments of " .. userId .. " could not be read")
				return
			end
			for _, m in owed do
				if cfg.Moments[m.kind] ~= nil then
					queued({
						kind = m.kind,
						userId = userId,
						name = nameFor(userId),
						purchaseId = m.purchaseId,
						free = false,
					})
				end
			end
		end,
		freeRequest = function(userId: number): (boolean, string?)
			local today = d.today()
			local ok, reason = MomentRules.canFree({
				vip = vipHeld(userId),
				last = d.lastFree(userId),
				today = today,
				full = queue.isFull(),
				inEclipse = d.inEclipse(userId),
			})
			if not ok then
				return false, reason
			end
			if not d.recordFree(userId, today) then
				return false, MomentRules.Reason.Saving
			end
			queued({ kind = KIND.Confetti, userId = userId, name = nameFor(userId), purchaseId = nil, free = true })
			return true, nil
		end,
		dronesEnded = function()
			local entry = queue.running()
			if entry == nil or entry.kind ~= KIND.DroneShow then
				return
			end
			if phase == PHASE.Showing then
				complete(true)
				pump()
			elseif phase == PHASE.Waiting then
				begin(entry)
			end
		end,
		view = function(v, staff: boolean): MomentRules.View
			local vip = staff or v.passes[cfg.VipPass] ~= nil
			local free = MomentRules.freeConfetti(vip, v.lastFreeMoment, d.today())
			return MomentRules.view(queue.running(), queue.waiting(), queue.isFull(), free)
		end,
	}
end

return table.freeze(Moments)
