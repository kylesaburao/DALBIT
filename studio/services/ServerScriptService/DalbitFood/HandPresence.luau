--!strict
-- HandPresence: the items a player on foot may pick within reach, for HandOn (the user, 2026-11-01; contract C2 in
-- docs/detail-notes/6b/interfaces.md "6b3", HandRules.standingOn). Thin Roblox glue over HandRules, called by HandServer
-- once a Kit.Food.Hand.PresenceTick per player on foot with an empty hand, never per frame. The scan is kept cheap:
--   - a table whose Spots folder carries its top's extent (Spots.ATTR Pivot and Size) is skipped whole when the top lies
--     wholly beyond reach (HandRules.extentNear); a table with no extent is judged entry by entry;
--   - an entry counts when it is not Held, its Pivot lies within reach of the root (HandRules.reaches) and its table
--     passes mayPick (HandServer's: HandRules.mayPick over Tables.classOf and isMember), judged once per table per scan;
--   - the scan stops at cap (HandServer asks for 1: the hand only needs one).
--   The reach is cfg.Reach, or the one passed (HandServer's HandRules.standingReach: wider while the hand is on).
--
--   HandPresence.count(rootAt, mayPick, cap, cfg, rules, reach?) -> number   rootAt the root's position;
--       mayPick(key) -> boolean
-- cfg: Kit's names and reach (Cfg); rules: { HandRules, Spots } (ReplicatedStorage.DalbitFood's).
-- ModuleScript at ServerScriptService.DalbitFood.HandPresence. Mirror of
-- studio/services/ServerScriptService/DalbitFood/HandPresence.luau.

type HandRules = typeof(require("../../ReplicatedStorage/DalbitFood/HandRules"))
type Spots = typeof(require("../../ReplicatedStorage/DalbitFood/Spots"))

local HandPresence = {}

export type Cfg = {
	WorkspaceFolder: string, -- Kit.Food.Eat.WorkspaceFolder
	Roots: { string }, -- the entries' root folders: Kit.Food.Eat.TablesFolder, Kit.Food.Table.SettingsFolder
	SpotsFolder: string, -- Kit.Food.Hand.SpotsFolder
	PivotAttr: string, -- Kit.Food.Detail.Attr.Pivot
	HeldAttr: string, -- Kit.Food.Detail.Attr.Held
	Reach: number, -- Kit.Food.Eat.Reach
}

export type Rules = { HandRules: HandRules, Spots: Spots }

-- whether a table's top may hold a point within reach of rootAt: its extent's, else (no extent) true
local function tableNear(spotsRoot: Instance?, key: string, rootAt: Vector3, reach: number, rules: Rules): boolean
	local extent = if spotsRoot ~= nil then spotsRoot:FindFirstChild(key) else nil
	if extent == nil then
		return true
	end
	local SA = rules.Spots.ATTR
	local pivot, size = extent:GetAttribute(SA.Pivot), extent:GetAttribute(SA.Size)
	if typeof(pivot) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return true
	end
	local d = rootAt - pivot.Position
	return rules.HandRules.extentNear(d.X, d.Z, size.X, size.Z, reach)
end

-- the entries of one table folder within reach and not held, up to `left`
local function countIn(folder: Instance, rootAt: Vector3, left: number, reach: number, cfg: Cfg, rules: Rules): number
	local n = 0
	for _, entry in folder:GetChildren() do
		local pivot = entry:GetAttribute(cfg.PivotAttr)
		if entry:GetAttribute(cfg.HeldAttr) ~= true and typeof(pivot) == "CFrame" then
			if rules.HandRules.reaches((pivot.Position - rootAt).Magnitude, reach) then
				n += 1
				if n >= left then
					return n
				end
			end
		end
	end
	return n
end

function HandPresence.count(
	rootAt: Vector3,
	mayPick: (key: string) -> boolean,
	cap: number,
	cfg: Cfg,
	rules: Rules,
	reach: number?
): number
	local within = if reach ~= nil then reach else cfg.Reach
	local root = workspace:FindFirstChild(cfg.WorkspaceFolder)
	if root == nil then
		return 0
	end
	local spotsRoot = root:FindFirstChild(cfg.SpotsFolder)
	local judged: { [string]: boolean } = {}
	local n = 0
	for _, rootName in cfg.Roots do
		local tables = root:FindFirstChild(rootName)
		if tables ~= nil then
			for _, folder in tables:GetChildren() do
				local key = folder.Name
				if judged[key] ~= false and tableNear(spotsRoot, key, rootAt, within, rules) then
					local found = countIn(folder, rootAt, cap - n, within, cfg, rules)
					if found > 0 then
						local ok = judged[key]
						if ok == nil then
							ok = mayPick(key)
							judged[key] = ok
						end
						n += if ok then found else 0
						if n >= cap then
							return n
						end
					end
				end
			end
		end
	end
	return n
end

return table.freeze(HandPresence)
