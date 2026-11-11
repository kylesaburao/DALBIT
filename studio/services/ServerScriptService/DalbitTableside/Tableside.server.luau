--!strict
-- Tableside: binds a staff player's GRILL FOR GUESTS visit (brief 61 item 57, docs/detail-notes/61/phase3-design.md) to
-- DalbitWork's TablesideHooks. Thin wiring: TablesideVisit holds the visit state and decisions; this hands it the rules
-- (DalbitTableside's TablesideRules over TablesideConfig.from(Kit)), THE LINE's marks (LineRules.pieceMark, dishMark), the
-- grill's seam (FoodBus.grillSeam, filled by Food.server; read at each call), staff reach and ProfileApi.bump for a PERFECT
-- visit's perfectDishes. The request's close is the GrillFor job's own JobDone (FoodGrillFor.done), not this script's.
-- Staff on shift: FoodBus.grillStaff asks TablesideHooks.grillStaff when DalbitWork has it (false when not), and
-- FoodBus.grillCoverSeconds is WorkConfig.CoverSeconds (built here from Kit and Plan, as Work.server does): DalbitNpcs does
-- not require DalbitWork, so Life's servers leave a fresh GrillFor to a player on shift for that long.
-- Connections: none; the unbind from TablesideHooks.bind lasts as long as this script.
-- Script at ServerScriptService.DalbitTableside.Tableside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local TablesideVisit = require("./TablesideVisit")

type KitT = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type TablesideNamesT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideNames))
type TablesideRulesT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideRules))
type TablesideConfigT = typeof(require(game.ReplicatedStorage.DalbitTableside.TablesideConfig))
type TablesideHooksT = typeof(require(game.ServerScriptService.DalbitWork.TablesideHooks))
type FoodBusT = typeof(require(game.ServerScriptService.DalbitNpcs.FoodBus))
type ProfileApiT = typeof(require(game.ServerScriptService.DalbitProfile.ProfileApi))
type LineRulesT = typeof(require(game.ReplicatedStorage.DalbitLine.LineRules))
type PlanT = typeof(require(game.ServerStorage.DalbitBuild.Plan))
type LineNamesT = typeof(require(game.ReplicatedStorage.DalbitLine.LineNames))

local Names = require(ReplicatedStorage.DalbitTableside.TablesideNames) :: TablesideNamesT
local M = Names.Module
local tableside = ReplicatedStorage:WaitForChild(M.Tableside)

local build = ServerStorage:WaitForChild(M.Build)
local Kit = require(build:WaitForChild(M.Kit)) :: KitT
local Plan = require(build:WaitForChild(M.Plan)) :: PlanT
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local Rules = require(tableside:WaitForChild(M.TablesideRules)) :: TablesideRulesT
local Config = require(tableside:WaitForChild(M.TablesideConfig)) :: TablesideConfigT
local line = ReplicatedStorage:WaitForChild(M.Line)
local LineRules = require(line:WaitForChild(M.LineRules)) :: LineRulesT
local LineNames = require(line:WaitForChild(M.LineNames)) :: LineNamesT
local Hooks = require(ServerScriptService:WaitForChild(M.Work):WaitForChild(M.TablesideHooks)) :: TablesideHooksT
local FoodBus = require(ServerScriptService:WaitForChild(M.Npcs):WaitForChild(M.FoodBus)) :: FoodBusT
local ProfileApi = require(ServerScriptService:WaitForChild(M.Profile):WaitForChild(M.ProfileApi)) :: ProfileApiT

local cfg = Config.from(Kit)

-- each warning goes out once per reason
local said: { [string]: boolean } = {}
local function say(reason: string, message: string)
	if said[reason] then
		return
	end
	said[reason] = true
	warn(message)
end

-- the stat a PERFECT visit adds to must be one the profile counts
if table.find(Kit.Profile.Counters, Names.Stat.PerfectDishes) == nil then
	say(
		"stat",
		"Tableside: " .. Names.Stat.PerfectDishes .. " is not in Kit.Profile.Counters: a PERFECT visit counts nothing"
	)
end

local visit = TablesideVisit.new({
	seam = function()
		return FoodBus.grillSeam
	end,
	reach = function(player: Player, key: string): boolean
		local seam = FoodBus.grillSeam
		local character = player.Character
		return seam ~= nil and character ~= nil and seam.reach(character, key)
	end,
	actorOf = function(player: Player): number
		return player.UserId
	end,
	idOf = function(piece: any): number
		return piece.id
	end,
	turnPick = function(pieces, now: number): number?
		return Rules.turnPick(pieces, now, cfg)
	end,
	takePick = function(pieces, now: number): number?
		return Rules.takePick(pieces, now, cfg)
	end,
	markOf = function(piece, now: number): string
		return LineRules.pieceMark(piece, now, cfg.Grill)
	end,
	visitDone = function(taken: number): boolean
		return Rules.visitDone(taken, cfg)
	end,
	idleExpired = function(since: number, now: number): boolean
		return Rules.idleExpired(since, now, cfg)
	end,
	pays = function(requested: boolean, taken: number, lastPaid: number?, now: number): boolean
		return Rules.paysVisit(requested, taken, lastPaid, now, cfg)
	end,
	perfectVisit = function(marks: { string }, taken: number): boolean
		return Rules.visitDone(taken, cfg) and LineRules.dishMark(marks) == LineNames.Mark.Perfect
	end,
	perfect = function(player: Player)
		local ok, counted = pcall(ProfileApi.bump, player, Names.Stat.PerfectDishes, 1)
		if not ok or counted ~= true then
			say(
				"bump",
				"Tableside: a PERFECT visit's " .. Names.Stat.PerfectDishes .. " was not counted for " .. player.Name
			)
		end
	end,
	say = say,
})

-- a hooks module that has grillStaff (DalbitWork's, once it is there) answers; one that has not means no player to wait for
type StaffHooks = { grillStaff: (() -> boolean)? }
local staffHooks = Hooks :: TablesideHooksT & StaffHooks
FoodBus.grillStaff = function(): boolean
	local ask = staffHooks.grillStaff
	return ask ~= nil and ask()
end
FoodBus.grillCoverSeconds = WorkConfig.build(Kit :: WorkConfig.KitView, Plan).CoverSeconds

Hooks.bind({
	offerable = visit.offerable,
	start = visit.start,
	turn = visit.turn,
	take = visit.take,
	can = visit.can,
	done = visit.pressDone,
	finished = visit.finished,
	stopped = visit.stopped,
})
