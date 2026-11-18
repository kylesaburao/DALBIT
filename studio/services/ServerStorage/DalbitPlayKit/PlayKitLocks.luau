--!strict
-- The PlayKit's structural-lock check (brief 70 item 2): the gate studio/gates/locks.luau as a kit module, read-only, in
-- Edit or Play. A part is structural when Kit.structural has marked it with the attribute named Kit.STRUCTURAL. For every
-- BasePart under each root it counts the structural parts and how many are Locked and Anchored (pass: all of them) and the
-- parts that are not structural but Locked (pass: 0, so furniture, fittings, props, lights and moving pieces stay
-- editable); a root with no structural parts fails. The judging is PlayKitLocksRules's (its header is the contract).
-- In the Server data model (Edit or Play):
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitLocks).locks()
--
--   PlayKitLocks.locks(roots?, opts?) -> string   roots is a list of Instances to gate (sibling rebuilds, say); by
--                                  default the live Building (PlaceNames.Root, PlaceNames.Building) and the context
--                                  (PlaceNames.Context). JSON { verdict (PASS only when every root passes), roots } where
--                                  each root is PlayKitLocksRules.row's: its full name, the counts, up to MAX_LISTED
--                                  failures by full name and its own verdict; a default root that isn't in the place is a
--                                  FAIL row. opts.maxChars raises the reply's length limit (PlayKitJson)
-- Needs ServerStorage.DalbitBuild (Kit, PlaceNames) with Kit.STRUCTURAL: it errors when the Kit has none (push the Kit
-- with Kit.structural first). Kit requires its sibling Plan, so the check requires a fresh copy of the whole kit folder.
-- Test: the counts and rows are tests/playkit_locks_rules.luau's; the walk is proved by running it in a place.
-- ModuleScript at ServerStorage.DalbitPlayKit.PlayKitLocks. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitLocks.luau.

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitLocksRules = require("./PlayKitLocksRules")

local PlaceNames = require(game.ServerStorage.DalbitBuild.PlaceNames)

type KitApi = typeof(require(game.ServerStorage.DalbitBuild.Kit))
export type Options = { maxChars: number? }

local PlayKitLocks = {}

-- the live Building and the context, each as { name, instance or nil }
local function defaults(): { { name: string, root: Instance? } }
	local place = workspace:FindFirstChild(PlaceNames.Root)
	return {
		{
			name = PlaceNames.Root .. "." .. PlaceNames.Building,
			root = if place ~= nil then place:FindFirstChild(PlaceNames.Building) else nil,
		},
		{ name = PlaceNames.Context, root = workspace:FindFirstChild(PlaceNames.Context) },
	}
end

local function rowOf(root: Instance, structural: string): PlayKitLocksRules.Row
	local tally = PlayKitLocksRules.newTally()
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			PlayKitLocksRules.add(tally, {
				path = p:GetFullName(),
				structural = p:GetAttribute(structural) == true,
				locked = p.Locked,
				anchored = p.Anchored,
			})
		end
	end
	return PlayKitLocksRules.row(root:GetFullName(), tally)
end

function PlayKitLocks.locks(roots: { Instance }?, opts: Options?): string
	PlayKitGuard.assertStudio()
	-- a fresh require, so a Kit pushed since this session started is the one read
	local structural = (require(game.ServerStorage.DalbitBuild:Clone().Kit) :: KitApi).STRUCTURAL
	assert(structural, "PlayKitLocks: DalbitBuild.Kit has no STRUCTURAL; push the Kit with Kit.structural first")
	local rows: { PlayKitLocksRules.Row } = {}
	if roots ~= nil then
		for _, root in roots do
			table.insert(rows, rowOf(root, structural))
		end
	else
		for _, d in defaults() do
			table.insert(rows, if d.root ~= nil then rowOf(d.root, structural) else PlayKitLocksRules.missing(d.name))
		end
	end
	return PlayKitJson.encode(
		{ verdict = PlayKitLocksRules.verdict(rows), roots = rows },
		{ maxChars = if opts ~= nil then opts.maxChars else nil }
	)
end

return table.freeze(PlayKitLocks)
