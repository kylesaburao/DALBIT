--!strict
-- The street's shopkeepers and posts (phase 5o; brief 15 §1, brief 34), for the Streets script: one keeper in each
-- enterable shop (DistrictPlan.KEEPERS: its spot behind the counter, the point it faces and its floor height), in its
-- shop's look (StreetLooks.SHOPKEEPERS), anchored at the spot facing the counter, now and then playing a work animation
-- (Kit.Streets.KeeperWork). A keeper has a body by the pedestrians' rule (StreetStream.want on its spot), so it is
-- there whenever its shop streams in near a player. The street life's busker and market vendor are posted the same way
-- (StreetPerformers' posts, in StreetState's keepers), each with its own work and a rule for when it may gain a body.
-- A body that fails to build or enter is warned and not tried again; one whose work errors is warned.
--
--   StreetKeepers.new(st) -> Keepers -- the keepers for the Streets script's state st (StreetState), which owns the
--                                    -- object
--     .stream(players, inRadius)     -- give a body to each keeper within inRadius of a player (world { x, y, z }) and
--                                    -- may be shown, and remove each past inRadius plus Kit.Streets.OutMargin
-- State: the object owns its Random (the work's picks and gaps); the keepers' records are st.keepers.
-- ModuleScript at ServerScriptService.DalbitStreets.StreetKeepers. Mirror of studio/streets/StreetKeepers.luau in the
-- project folder.
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require("./StreetNames")
local StreetLooks = require("./StreetLooks")
local StreetStream = require("./StreetStream")
local StreetState = require("./StreetState")
-- other systems' modules, found at run time by StreetNames' names and typed from their static paths
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type NpcBodyApi = typeof(require(ServerScriptService.DalbitNpcs.NpcBody))
local Kit = require(ServerStorage:WaitForChild(N.Module.Build):WaitForChild(N.Module.Kit)) :: KitApi
local NpcBody = require(ServerScriptService:WaitForChild(N.Module.Npcs):WaitForChild(N.Module.NpcBody)) :: NpcBodyApi

type Npc = StreetState.Npc
type Keeper = StreetState.Keeper
export type Keepers = { stream: (players: { { number } }, inRadius: number) -> () }

local S = Kit.Streets

local StreetKeepers = {}

function StreetKeepers.new(st: StreetState.State): Keepers
	local cfg, folder, keepers, worldOf = st.cfg, st.folder, st.keepers, st.worldOf
	local rng = Random.new()

	-- a weighted pick from { [name] = weight }
	local function pick(weights: { [string]: number }): string?
		local total = 0
		for _, w in weights do
			total += w
		end
		local r = rng:NextNumber() * total
		for name, w in weights do
			r -= w
			if r <= 0 then
				return name
			end
		end
		return (next(weights))
	end

	local function keeperWork(kp: Keeper, gen: number)
		local npc = kp.npc
		if npc == nil then
			warn("Streets: shopkeeper " .. kp.name .. " has no body to work")
			return
		end
		local own = kp.work
		if own ~= nil then
			own(npc, function(): boolean
				return st.alive and kp.gen == gen and npc.model.Parent ~= nil
			end)
			return
		end
		local work = S.KeeperWork
		local tracks = NpcBody.loadSet(npc, work.anims, Enum.AnimationPriority.Action, true)
		local warnedNoWork = false
		while st.alive and kp.gen == gen and npc.model.Parent ~= nil do
			local name = pick(work.weights)
			if name == nil and not warnedNoWork then
				warnedNoWork = true
				warn("Streets: shopkeeper " .. kp.name .. " has no work weights; it stands without an action")
			end
			NpcBody.setAction(npc, if name ~= nil then tracks[name] else nil)
			NpcBody.animate(npc)
			task.wait(rng:NextNumber(work.gap[1], work.gap[2]))
		end
	end

	local function giveKeeper(kp: Keeper)
		kp.spawning = true
		local gen = kp.gen
		task.spawn(function()
			local npc: Npc?, err: any = NpcBody.spawn(kp.look, StreetLooks.build, cfg)
			kp.spawning = false
			if npc == nil then
				warn("Streets: shopkeeper " .. kp.name .. " has no body: " .. tostring(err))
				kp.failed = true
				return
			end
			if not st.alive or kp.gen ~= gen or kp.wanted ~= true then
				npc.model:Destroy()
				return
			end
			npc.model.Name = kp.name
			CollectionService:AddTag(npc.model, Kit.Npc.Tag)
			local feet = worldOf(kp.at)
			local ok, enterErr: unknown = pcall(NpcBody.enter, npc, NpcBody.facing(feet, worldOf(kp.faces)), folder)
			if not ok then
				warn("Streets: shopkeeper " .. kp.name .. " could not enter: " .. tostring(enterErr))
				npc.model:Destroy()
				return
			end
			NpcBody.hold(npc, true)
			kp.npc = npc
			task.spawn(function()
				local worked: boolean, workErr: any = pcall(keeperWork, kp, gen)
				if not worked then
					warn("Streets: shopkeeper " .. kp.name .. ": " .. tostring(workErr))
				end
			end)
		end)
	end

	local function streamKeepers(players: { { number } }, inRadius: number)
		local points: { { number } }, bodied: { [number]: boolean } = {}, {}
		for k, kp in keepers do
			local npc = kp.npc
			if npc ~= nil and npc.model.Parent == nil then
				kp.gen += 1
				kp.npc = nil
			end
			local p = worldOf(kp.at)
			points[k] = { p.X, p.Y, p.Z }
			if kp.npc ~= nil or kp.spawning == true then
				bodied[k] = true
			end
		end
		local want = StreetStream.want(points, players, bodied, inRadius, inRadius + S.OutMargin)
		for k, kp in keepers do
			local wanted = want[k] == true
			kp.wanted = wanted
			local npc = kp.npc
			local shown = kp.shown
			if wanted and npc == nil and kp.spawning ~= true and kp.failed ~= true and (shown == nil or shown()) then
				giveKeeper(kp)
			elseif not wanted and npc ~= nil then
				kp.gen += 1
				npc.model:Destroy()
				kp.npc = nil
			end
		end
	end

	return { stream = streamKeepers }
end

return table.freeze(StreetKeepers)
