--!strict
-- The Seoul plan's staff teleports on the sky panel (brief 42 answers 49 and 61): the towers' lobbies and sky decks
-- (TeleportGroup.Towers) and the levels below the stadium's street (TeleportGroup.Below), from the lifts'
-- ServerScriptService.DalbitLifts.SeoulBanks, added after Kit's chips (Kit.Atmosphere.Panel's Teleports,
-- TeleportLabels and TeleportGroupOf) under Kit's rules for ExtraTeleports (TeleportTargets.extend). Kit reads no
-- SeoulPlan, so the sky's server adds them before it publishes the Panel.
--   SkyTeleports.extend(Kit, panel) -> { Landing }   sets panel's (a clone of Kit.Atmosphere.Panel) three chip lists
--     with built house lobbies only and the Seoul chips after Kit's, each named tower's chips in its own group headed by the tower's name
--     (TeleportTargets.towerGroups: NEEDLE, GUST and SKY GATE in place of SEOUL TOWERS; TeleportGroupIds and
--     TeleportGroupLabels set with them), and returns each added target's key and world landing (Kit.world), for
--     SkyStaff; none where no SeoulPlan is. A chip refused warns, naming its key; the banks' and records' own problems
--     are the lifts' to warn of (LiftBanks.towers), so they are not repeated here.
-- Types: Landing.
-- ModuleScript at ServerScriptService.DalbitSky.SkyTeleports. Mirror of studio/sky/SkyTeleports.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local TeleportTargets = require(ReplicatedStorage.DalbitSky.TeleportTargets)

-- the types of Kit and the lifts' SeoulBanks, from their fixed places (types only)
type KitApi = typeof(require(ServerStorage.DalbitBuild.Kit))
type SeoulBanksApi = typeof(require(ServerScriptService.DalbitLifts.SeoulBanks))
type LiftBanksApi = typeof(require(ServerScriptService.DalbitLifts.LiftBanks))

local SkyTeleports = {}

-- an added target: its key and where a teleport to it lands
export type Landing = { key: string, teleport: Vector3 }

local O = N.Other
local SEP = N.ListSeparator -- between the entries of a list Kit publishes as one string

-- a published list's entries (none for an empty string)
local function split(list: string): { string }
	return if list == "" then {} else string.split(list, SEP)
end

function SkyTeleports.extend(Kit: KitApi, panel: { [string]: any }): { Landing }
	local folder = ServerScriptService:FindFirstChild(O.DalbitLifts)
	local banks = if folder ~= nil then folder:FindFirstChild(O.LiftBanks) else nil
	local floors: { string } = {}
	if banks ~= nil then
		local lifts = require(banks :: ModuleScript) :: LiftBanksApi
		floors = lifts.moonFloors()
	else
		warn("SkyTeleports: missing " .. O.LiftBanks .. ", no house landings")
	end
	local published = TeleportTargets.available({
		keys = split(panel.Teleports),
		labels = split(panel.TeleportLabels),
		groupOf = split(panel.TeleportGroupOf),
	}, Kit.Lifts.TeleportGroup.Moonlight, floors)
	panel.Teleports = table.concat(published.keys, SEP)
	panel.TeleportLabels = table.concat(published.labels, SEP)
	panel.TeleportGroupOf = table.concat(published.groupOf, SEP)
	local module = if folder ~= nil then folder:FindFirstChild(O.SeoulBanks) else nil
	if module == nil then
		warn("DalbitSky: no " .. O.DalbitLifts .. "." .. O.SeoulBanks .. "; the Seoul teleports are left off the panel")
		return {}
	end
	local seoul = require(module :: ModuleScript) :: SeoulBanksApi
	local _, chips = seoul.read(Kit)
	if #chips == 0 then
		return {}
	end
	local towers =
		TeleportTargets.towerGroups(chips, split(panel.TeleportGroupIds), split(panel.TeleportGroupLabels), SEP)
	if #towers.unheaded > 0 then
		warn(
			"DalbitSky: Seoul teleports whose tower's id or name holds the list separator stay under their group: "
				.. table.concat(towers.unheaded, " ")
		)
	end
	local out, accepted, refused = TeleportTargets.extend(published, towers.extras, towers.ids, SEP)
	if #refused > 0 then
		warn(
			"DalbitSky: Seoul teleports with a taken or unreadable key, label, group or landing: "
				.. table.concat(refused, " ")
		)
	end
	panel.Teleports = table.concat(out.keys, SEP)
	panel.TeleportLabels = table.concat(out.labels, SEP)
	panel.TeleportGroupOf = table.concat(out.groupOf, SEP)
	panel.TeleportGroupIds = table.concat(towers.ids, SEP)
	panel.TeleportGroupLabels = table.concat(towers.labels, SEP)
	local landings: { Landing } = {}
	for _, extra in accepted do
		table.insert(landings, { key = extra.key, teleport = Kit.world(extra.x, extra.y, extra.z) })
	end
	return landings
end

return table.freeze(SkyTeleports)
