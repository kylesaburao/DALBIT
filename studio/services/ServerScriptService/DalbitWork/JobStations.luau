--!strict
-- JobStations: where a shift's jobs are done in the built world: the kitchen's stations and the pass's ticket rail
-- found in the Building by their parts' names (the nearest to the kitchen's centre), and a ticket's table: the point its
-- tray goes to and the table's number. ModuleScript at ServerScriptService.DalbitWork.JobStations.
--
--   JobStations.new(ctx) -> Stations   ctx: { Kit, Plan, W, hooks (the food's Tables and Setting modules when found), say }
--   stations.station(key) -> BasePart?   a WorkConfig.Cook.Stations key or WorkPaths.Station.Rail's part; the Building
--                                        scanned on first use and again whenever a found part has left it
--   stations.tableAt(ticket) -> Vector3?  where a ticket's tray goes: the seat it was ordered from (a player's), its table's
--                                        grill or tablet place, else its party's seat group (an NPC party at a lounge with
--                                        neither)
--   stations.numberOf(key) -> number?    the table's number (Setting.numberOf), nil without the food's Setting
--   stations.raised(point) -> Vector3?   a prompt's point over a stand on the floor (WorkConfig.OfferHeight)
-- Types: Hooks, Ctx, Stations.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame) -- Kit's sibling (ctx.Kit is DalbitBuild's)
local PlaceNames = require(ReplicatedStorage.DalbitShared.PlaceNames)
local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkPaths = require("./WorkPaths")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))

export type Hooks = {
	tables: { partOf: (key: string) -> Instance?, anchorOf: (key: string) -> Instance?, all: () -> { string } }?,
	setting: { numberOf: (key: string) -> number? }?,
}
export type Ctx = { Kit: KitT, Plan: PlanT, W: WorkConfig.Config, hooks: Hooks, say: SayOnce.Say }
export type Stations = {
	station: (key: string) -> BasePart?,
	tableAt: (ticket: { [string]: any }) -> Vector3?,
	numberOf: (key: unknown) -> number?,
	raised: (point: Vector3?) -> Vector3?,
}

local JobStations = {}

local function modelPoint(x: Instance?): Vector3?
	if x == nil then
		return nil
	elseif x:IsA("BasePart") then
		return x.Position
	elseif x:IsA("Attachment") then
		return x.WorldPosition
	end
	return nil
end

function JobStations.new(ctx: Ctx): Stations
	local W, Plan = ctx.W, ctx.Plan
	local kitchenCentre = BuildingFrame.toWorld(
		ctx.Kit.Building,
		(Plan.KITCHEN[1] + Plan.KITCHEN[3]) / 2,
		(Plan.KITCHEN[2] + Plan.KITCHEN[4]) / 2,
		Plan.Z_MAIN
	)
	local found: { [string]: BasePart }? = nil

	-- every station part by its key: the part nearest the kitchen's centre of each name
	local function scan()
		local out: { [string]: BasePart } = {}
		local root = workspace:FindFirstChild(PlaceNames.Root)
		local building = if root ~= nil then root:FindFirstChild(PlaceNames.Building) else nil
		if building == nil then
			ctx.say("building", "DalbitWork.JobStations: no Building yet, so no station is found")
			found = out
			return
		end
		local want: { [string]: string } = { [WorkPaths.Station.Rail] = WorkPaths.Station.Rail }
		for key, name in W.Cook.Stations do
			want[name] = key
		end
		local best: { [string]: number } = {}
		for _, d in building:GetDescendants() do
			local key = if d:IsA("BasePart") then want[d.Name] else nil
			if key ~= nil and d:IsA("BasePart") then
				local dist = (d.Position - kitchenCentre).Magnitude
				if best[key] == nil or dist < best[key] then
					out[key], best[key] = d, dist
				end
			end
		end
		found = out
	end

	local function station(key: string): BasePart?
		if found == nil then
			scan()
		end
		local p = if found ~= nil then found[key] else nil
		if p ~= nil and not p:IsDescendantOf(workspace) then
			scan()
			p = if found ~= nil then found[key] else nil
		end
		return p
	end

	local function numberOf(key: unknown): number?
		local setting = ctx.hooks.setting
		if setting == nil or type(key) ~= "string" then
			return nil
		end
		local ok, n = pcall(setting.numberOf, key)
		return if ok and type(n) == "number" then n else nil
	end

	local function tableAt(t: { [string]: any }): Vector3?
		local seat = t.seat
		if typeof(seat) == "Instance" and seat:IsA("BasePart") and seat.Parent ~= nil then
			return seat.Position
		end
		local tables = ctx.hooks.tables
		if tables ~= nil and type(t.key) == "string" then
			local p = modelPoint(tables.partOf(t.key)) or modelPoint(tables.anchorOf(t.key))
			if p ~= nil then
				return p
			end
		end
		local group = if type(t.owner) == "table" then t.owner.group else nil
		return if type(group) == "table" and typeof(group.centre) == "Vector3" then group.centre else nil
	end

	local function raised(v: Vector3?): Vector3?
		return if v ~= nil then v + Vector3.yAxis * W.OfferHeight else nil
	end

	return { station = station, tableAt = tableAt, numberOf = numberOf, raised = raised }
end

return JobStations
