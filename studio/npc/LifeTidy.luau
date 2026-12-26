--!strict
-- The servers' tidy (brief 37 answers 29 and 81): NPC servers collect the empty glasses and cups left at any table or
-- place food is served (grill tables, bars, the cart, lounges, the Sky Garden) on their rounds. The runtime of
-- TidyRules (the pure part: grouping, the nearest pick, stale jobs, the collection).
--
-- The vessels: every TableItems entry (a Configuration) the food side tags Kit.Food.Tools.EmptyTag, with the string
-- attribute Kit.Food.Tools.SpotKeyAttribute naming its table or place key (a grill key or a TabletPlace Key) and its
-- place in the CFrame attribute Kit.Food.Detail.Attr.Pivot, kept in S.empties from the tag's signals (their connections
-- in S.connections, disconnected at the teardown).
-- The rounds: each controller pass (LifeTidy.step) every server idle at its post (AtPost, no job, no act at the post)
-- whose role may take a CollectEmpties job (Kit.Npc.JobRoles) picks the nearest table with empties that no CollectEmpties
-- job is open at and whose job would land in one of its zones (LifeJobs.resolve: the table's area, or the ride-along
-- area for a floor whose trays a server rides with, the Sky Garden's), and posts one there (LifeJobs.postAt) at
-- Kit.Npc.Priority.Tidy, below every other job, so the server takes it at its next step only when nothing else waits.
-- One open job per table (TableJobs' party) is the claim: no two servers go for the same table. The server walks there
-- as for any table job (LifeStaff.serverWant), plays Kit.Npc.StaffAct.CollectEmpties for Kit.Npc.ActTime.CollectEmpties
-- and, as the job is finished, FoodBus.collectEmpty(its body, vessel) runs for every vessel then at that table (one trip
-- takes them all); a false answer (gone, or taken by a player) is skipped. A job whose table has no vessel left is
-- dropped (its walker turns back). With FoodBus.collectEmpty not filled, servers do not tidy, warned. Loose dropped
-- items (not tagged) are not the servers': they clear on their own.
-- Warnings (rate-limited, Kit.Npc.JobWarnGap per reason over S.jobWarned): collectEmpty not filled or failing, a
-- vessel with no key, no Pivot or not a Configuration, a table nobody covers, a taker with no body.
--
--   LifeTidy.init()   -- the tag's signals connected and the vessels already tagged booked
--   LifeTidy.step()   -- the rounds' pass: stale jobs dropped, idle servers sent to the nearest empties
-- Kit values: Kit.Food.Tools (EmptyTag, SpotKeyAttribute), Kit.Food.Detail.Attr.Pivot, Kit.Npc (Priority.Tidy,
-- JobRoles, JobWarnGap).
-- Mirror of studio/npc/LifeTidy.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local WorkerShift = require("./WorkerShift")

local D = require("./LifeDeps")
local S = require("./LifeState")
local LifeJobs = require("./LifeJobs")
local TableJobs = require("./TableJobs")
local TidyRules = require("./TidyRules")
local FoodBus = require("./FoodBus")

local Kit, Service, Staff = D.Kit, D.Service, D.Staff
local C = Kit.Npc
local TOOLS = Kit.Food.Tools
local PIVOT = Kit.Food.Detail.Attr.Pivot
local KIND = Service.KIND.CollectEmpties
local AT_POST = Staff.STATE.AtPost

type Entry = TidyRules.Entry<Configuration>
type Groups = { [string]: { Entry } }

local LifeTidy = {}

-- the warnings' reasons (a table's key is added where one is per table)
local WARN = table.freeze({
	NoCollect = "Tidy:NoCollect",
	Failed = "Tidy:Failed",
	NoKey = "Tidy:NoKey",
	NoPivot = "Tidy:NoPivot",
	NotConfiguration = "Tidy:NotConfiguration",
	NoZone = "Tidy:NoZone:",
	NoBody = "Tidy:NoBody",
})

local function warnOnce(reason: string, message: string)
	if TableJobs.warnDue(S.jobWarned, reason, os.clock(), C.JobWarnGap) then
		warn(message)
	end
end

-- a vessel's place: its Pivot attribute's position, or nil when the attribute is missing or not a CFrame
local function placeOf(vessel: Configuration): TidyRules.Point?
	local pivot = vessel:GetAttribute(PIVOT)
	if typeof(pivot) ~= "CFrame" then
		return nil
	end
	local p = pivot.Position
	return { x = p.X, y = p.Y, z = p.Z }
end

-- the booked vessels still in the world, with their keys and places; a vessel with no key or no Pivot is warned and
-- left out
local function entries(): { Entry }
	local out: { Entry } = {}
	for vessel in S.empties do
		if vessel.Parent == nil then
			S.empties[vessel] = nil
		else
			local e, why = TidyRules.entry(vessel, vessel:GetAttribute(TOOLS.SpotKeyAttribute), placeOf(vessel))
			if e ~= nil then
				table.insert(out, e)
			elseif why == TidyRules.WHY.NoKey then
				warnOnce(
					WARN.NoKey,
					"LifeTidy: " .. vessel:GetFullName() .. " has no " .. TOOLS.SpotKeyAttribute .. ": left"
				)
			else
				warnOnce(WARN.NoPivot, "LifeTidy: " .. vessel:GetFullName() .. " has no CFrame " .. PIVOT .. ": left")
			end
		end
	end
	return out
end

local function partyOf(key: string): string
	return TableJobs.party(KIND, key, nil)
end

-- the keys a CollectEmpties job is open at
local function openKeys(): { string }
	local out: { string } = {}
	for party, at in S.tableJobs do
		if party == partyOf(at.key) then
			table.insert(out, at.key)
		end
	end
	return out
end

-- a server free for its rounds: at its post with no job and nothing at the post, a body, a role that tidies
local function idle(s: any): boolean
	local m = s.m
	return WorkerShift.ready(S, s)
		and m ~= nil
		and m.state == AT_POST
		and m.job == nil
		and #m.acts == 0
		and Service.mayTake(m.role, KIND, C)
end

-- the vessels at key now, collected as the job is finished, by the taker's body
local function collectAt(done: TableJobs.Done, taker: any?)
	local body = if taker ~= nil and taker.npc ~= nil then taker.npc.model else nil
	if body == nil then
		warnOnce(WARN.NoBody, "LifeTidy: the empties at " .. done.key .. " were tidied by a taker with no body: left")
		return
	end
	local vessels: { Configuration } = {}
	for _, e in entries() do
		if e.key == done.key then
			table.insert(vessels, e.item)
		end
	end
	local fn = FoodBus.collectEmpty
	local collect = if fn ~= nil
		then function(vessel: Configuration): boolean
			return fn(body, vessel)
		end
		else nil
	local out = TidyRules.collect(vessels, collect)
	if out.why == TidyRules.WHY.NoCollect then
		warnOnce(WARN.NoCollect, "LifeTidy: FoodBus.collectEmpty is not filled: the empties at " .. done.key .. " stay")
	elseif out.why == TidyRules.WHY.Failed then
		warnOnce(WARN.Failed, "LifeTidy: FoodBus.collectEmpty failed at " .. done.key .. ": " .. tostring(out.err))
	end
end

-- where a CollectEmpties job at each key goes, resolved once a pass: at its placing, or in none (nowhere, warned)
type Placings = { at: { [string]: LifeJobs.Placing }, none: { [string]: boolean } }

local function placingOf(placings: Placings, key: string): LifeJobs.Placing?
	if placings.none[key] then
		return nil
	end
	local got = placings.at[key]
	if got ~= nil then
		return got
	end
	local at = LifeJobs.resolve(KIND, key, nil)
	if at == nil or at.zone == nil then
		if at ~= nil then
			warnOnce(WARN.NoZone .. key, "LifeTidy: no server covers table " .. key .. ": its empties stay")
		end
		placings.none[key] = true
		return nil
	end
	placings.at[key] = at
	return at
end

-- an idle server sent to the nearest table with empties it covers that no job is open at
local function sendOut(s: any, groups: Groups, placings: Placings)
	local from = s.npc.root.Position
	local key = TidyRules.nearest(groups, { x = from.X, y = from.Y, z = from.Z }, function(k: string): boolean
		if S.tableJobs[partyOf(k)] ~= nil then
			return true
		end
		local at = placingOf(placings, k)
		return at == nil or not s.m.zones[at.zone]
	end)
	local at = if key ~= nil then placingOf(placings, key) else nil
	if key ~= nil and at ~= nil then
		LifeJobs.postAt(KIND, key, nil, at, C.Priority.Tidy, collectAt)
	end
end

function LifeTidy.step()
	local groups: Groups = TidyRules.group(entries())
	for _, key in TidyRules.stale(openKeys(), groups) do
		LifeJobs.dropJob(KIND, key, nil)
	end
	if next(groups) == nil then
		return
	end
	if FoodBus.collectEmpty == nil then
		warnOnce(WARN.NoCollect, "LifeTidy: FoodBus.collectEmpty is not filled: servers leave the empties")
		return
	end
	local placings: Placings = { at = {}, none = {} }
	for _, s in S.servers do
		if idle(s) then
			sendOut(s, groups, placings)
		end
	end
end

-- a tagged Instance booked when it is a Configuration (a TableItems entry), warned otherwise
local function book(inst: Instance)
	if inst:IsA("Configuration") then
		S.empties[inst] = true
	else
		warnOnce(
			WARN.NotConfiguration,
			"LifeTidy: " .. inst:GetFullName() .. " is tagged empty but is not a Configuration: left"
		)
	end
end

local function unbook(inst: Instance)
	if inst:IsA("Configuration") then
		S.empties[inst] = nil
	end
end

function LifeTidy.init()
	table.insert(S.connections, CollectionService:GetInstanceAddedSignal(TOOLS.EmptyTag):Connect(book))
	table.insert(S.connections, CollectionService:GetInstanceRemovedSignal(TOOLS.EmptyTag):Connect(unbook))
	for _, inst in CollectionService:GetTagged(TOOLS.EmptyTag) do
		book(inst)
	end
end

return LifeTidy
