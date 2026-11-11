--!strict
-- FrontSeams: the three front jobs that reach into another owner's module, each through that owner's one small seam (brief
-- 61 item 44): SECURITY's HOLD BACK (DalbitCeleb's Celeb.fans and Celeb.holdBack: a visit's fans and photographer step back),
-- the VIP HOST's SEAT VIP (HostDesk.vipBound and HostDesk.seatVip: a VIP pass holder's request walked to a free VIP booth) and
-- POUR TOWER (DalbitBars' Tower: Tower.attached() gives the runner, whose host, open, stack and pour the host drives). Each
-- module is found by a nil-safe watch (FrontJobs' hooks) and used only when it is there; a call into one is in a pcall and a
-- failure is said once. A job is offered only while its seam has something to do, only to a player on a chip with its verb,
-- and at most once per Gap (FrontConfig) per player. Nothing here moves a seated guest: a booth is only ever offered free, and
-- the tower waits for the host no longer than FrontConfig.AutoSeconds, then the house stacks it. ModuleScript at
-- ServerScriptService.DalbitWork.FrontSeams.
--
--   FrontSeams.new(ctx) -> Seams   ctx: Ctx below
--   seams.start(player, verbs)     the player works a chip whose jobs are verbs (a set of WorkNames.Verb): a VIP host's
--                                  presence puts the tower's runner on its host wait
--   seams.stop(player)             the player's gates and presence dropped; with no VIP host left the tower stacks what waits
--   seams.view(player, counter) -> View   which of the three offers are ready for the player now, and where each is offered
--                                  (HOLD BACK at the first fan, SEAT VIP at counter, POUR TOWER at the booth)
--   seams.press(player, offer) -> boolean   the job done: whether it was made (and paid through ctx.done)
-- Types: Seams, Ctx, Hooks, View.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local FrontConfig = require(ReplicatedStorage.DalbitWork.FrontConfig)
local FrontRules = require(ReplicatedStorage.DalbitWork.FrontRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local FrontBooths = require("./FrontBooths")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))

export type Fans = { { visit: unknown, models: { Model } } }
export type Request = { id: number, size: number }
export type OpenTower = { id: string, at: Vector3, stacked: boolean }
export type Runner = {
	host: (wait: number?) -> (),
	open: () -> { OpenTower },
	stack: (id: string) -> boolean,
	pour: (id: string, player: Player, byHost: boolean?) -> (boolean, string?),
}
export type CelebHook = { fans: () -> Fans, holdBack: (visit: unknown, back: number, hold: number) -> number }
export type DeskHook = {
	vipBound: (isVip: (Player) -> boolean) -> { Request },
	seatVip: (id: number, key: string, at: Vector3) -> (boolean, string?),
}
export type TowerHook = { attached: () -> Runner? }
export type ClaimsHook = { owner: (key: unknown) -> unknown }
export type Hooks = {
	celeb: CelebHook?,
	desk: DeskHook?,
	tower: TowerHook?,
	claims: ClaimsHook?,
}
export type Ctx = {
	Kit: KitT,
	W: WorkConfig.Config,
	say: (reason: string, message: string) -> (),
	hooks: Hooks,
	done: (player: Player, verb: string) -> (),
}
export type View = { ready: { [string]: boolean }, at: { [string]: Vector3 } }
export type Seams = {
	start: (player: Player, verbs: { [string]: boolean }) -> (),
	stop: (player: Player) -> (),
	view: (player: Player, counter: Vector3?) -> View,
	press: (player: Player, offer: string) -> boolean,
}

local FrontSeams = {}

local MODULE = "DalbitWork.FrontSeams: "

function FrontSeams.new(ctx: Ctx): Seams
	local F, hooks = ctx.W.Front, ctx.hooks
	local Offer, Gate = WorkNames.Offer, FrontConfig.Gate
	local workers: { [Player]: { [string]: boolean } } = {}
	local lastDone: { [Player]: { [string]: number } } = {}
	local synced: Runner? = nil

	local booths = FrontBooths.new({
		Kit = ctx.Kit,
		claimed = function(seat: Seat): boolean
			local claims = hooks.claims
			return claims ~= nil and claims.owner(seat) ~= nil
		end,
	})

	local function isVip(player: Player): boolean
		return player:GetAttribute(ctx.Kit.VipBooths.VipAttribute) == true
	end

	-- a call into another owner's module: its result, or nil with the failure said once
	local function ask<T>(label: string, fn: () -> T): T?
		local ok, result = pcall(fn)
		if not ok then
			ctx.say("seam:" .. label, MODULE .. label .. " failed: " .. tostring(result))
			return nil
		end
		return result
	end

	local function gateOpen(player: Player, gate: string): boolean
		local last = lastDone[player]
		return FrontRules.allow(if last ~= nil then last[gate] else nil, os.clock(), F.Gap[gate])
	end

	local function spend(player: Player, gate: string)
		local last = lastDone[player]
		if last ~= nil then
			last[gate] = os.clock()
		end
	end

	local function runner(): Runner?
		local tower = hooks.tower
		return if tower ~= nil then ask("Tower.attached", tower.attached) else nil
	end

	-- the tower holds a VIP booth's order for a host while a player works a chip with POUR TOWER, else not
	local function syncTower()
		local r = runner()
		if r == nil then
			return
		end
		synced = r
		local hosted = false
		for _, verbs in workers do
			hosted = hosted or verbs[WorkNames.Verb.PourTower] == true
		end
		ask("Tower.host", function(): boolean
			r.host(if hosted then F.AutoSeconds else nil)
			return true
		end)
	end

	local function rootOf(model: Model): Vector3?
		local part = model.PrimaryPart
		return if part ~= nil then part.Position else nil
	end

	local function view(player: Player, counter: Vector3?): View
		local out: View = { ready = {}, at = {} }
		local verbs = workers[player]
		if verbs == nil then
			return out
		end
		local celeb = hooks.celeb
		if verbs[WorkNames.Verb.HoldBack] == true and celeb ~= nil and gateOpen(player, Gate.Hold) then
			local fans = ask("Celeb.fans", celeb.fans)
			local first = if fans ~= nil and fans[1] ~= nil then fans[1].models[1] else nil
			local at = if first ~= nil then rootOf(first) else nil
			if at ~= nil then
				out.ready[Offer.HoldBack], out.at[Offer.HoldBack] = true, at
			end
		end
		local desk = hooks.desk
		if verbs[WorkNames.Verb.SeatVip] == true and desk ~= nil and counter ~= nil and gateOpen(player, Gate.Seat) then
			local asking = ask("HostDesk.vipBound", function()
				return desk.vipBound(isVip)
			end)
			local request = if asking ~= nil then asking[1] else nil
			if request ~= nil and booths.free(request.size) ~= nil then
				out.ready[Offer.SeatVip], out.at[Offer.SeatVip] = true, counter
			end
		end
		if verbs[WorkNames.Verb.PourTower] == true and gateOpen(player, Gate.Pour) then
			local r = runner()
			if r ~= synced then
				syncTower() -- the runner appeared after the host clocked in
			end
			local open = if r ~= nil then ask("Tower.open", r.open) else nil
			local first = if open ~= nil then open[1] else nil
			if first ~= nil then
				out.ready[Offer.PourTower], out.at[Offer.PourTower] = true, first.at
			end
		end
		return out
	end

	local function holdBack(_player: Player): boolean
		local celeb = hooks.celeb
		local fans = if celeb ~= nil then ask("Celeb.fans", celeb.fans) else nil
		if celeb == nil or fans == nil or fans[1] == nil then
			return false
		end
		local visit = fans[1].visit
		local stepped = ask("Celeb.holdBack", function()
			return celeb.holdBack(visit, F.HoldBack.Back, F.HoldBack.Hold)
		end)
		return stepped ~= nil and stepped > 0
	end

	local function seatVip(_player: Player): boolean
		local desk = hooks.desk
		if desk == nil then
			return false
		end
		local asking = ask("HostDesk.vipBound", function()
			return desk.vipBound(isVip)
		end)
		local request = if asking ~= nil then asking[1] else nil
		local found = if request ~= nil then booths.free(request.size) else nil
		if request == nil or found == nil then
			return false
		end
		local ok = ask("HostDesk.seatVip", function()
			return desk.seatVip(request.id, found.key, found.at)
		end)
		return ok == true
	end

	local function pourTower(player: Player): boolean
		local r = runner()
		local open = if r ~= nil then ask("Tower.open", r.open) else nil
		local first = if open ~= nil then open[1] else nil
		if r == nil or first == nil then
			return false
		end
		if not first.stacked then
			local stacked = ask("Tower.stack", function()
				return r.stack(first.id)
			end)
			if stacked ~= true then
				return false
			end
		end
		local poured = ask("Tower.pour", function()
			return (r.pour(first.id, player, true))
		end)
		return poured == true
	end

	local jobs: { [string]: { gate: string, verb: string, run: (Player) -> boolean } } = {
		[Offer.HoldBack] = { gate = Gate.Hold, verb = WorkNames.Verb.HoldBack, run = holdBack },
		[Offer.SeatVip] = { gate = Gate.Seat, verb = WorkNames.Verb.SeatVip, run = seatVip },
		[Offer.PourTower] = { gate = Gate.Pour, verb = WorkNames.Verb.PourTower, run = pourTower },
	}

	local function press(player: Player, offer: string): boolean
		local job = jobs[offer]
		if job == nil or workers[player] == nil or not gateOpen(player, job.gate) then
			return false
		end
		if not job.run(player) then
			return false
		end
		spend(player, job.gate)
		ctx.done(player, job.verb)
		return true
	end

	return {
		start = function(player: Player, verbs: { [string]: boolean })
			workers[player], lastDone[player] = verbs, {}
			syncTower()
		end,
		stop = function(player: Player)
			workers[player], lastDone[player] = nil, nil
			syncTower()
		end,
		view = view,
		press = press,
	}
end

return FrontSeams
