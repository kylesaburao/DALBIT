--!strict
-- The PlayKit (brief 70 item 2; docs/builders/quality.md "Step 2: playtest efficiency"): tools a Play-test agent calls
-- with one short execute_luau each, in place of hand-written payloads. Synced into MOONLIGHT and the test places, server
-- only (ServerStorage never replicates), Studio-guarded (PlayKitGuard), ModuleScripts only: nothing runs at server
-- start. This module is the run envelope; every entry returns one compact JSON string (PlayKitJson).
-- In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKit).open()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKit).stageClient()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKit).log()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKit).close()
-- In the Client data model, after stageClient (PlayKitClient's header):
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitClient).log()
--
--   PlayKit.open(opts?) -> string   opens the run (PlayKitRun; a repeated call keeps the first mark) and never waits:
--                                   JSON { ready, player, pos, errors, warnings, dropped, droppedSample, since }.
--                                   droppedSample is a few of the dropped noise's pattern names with counts
--                                   (PlayKitNoise). ready is false at once while the first player has no character root, so the agent calls again. errors are
--                                   the server's whole log history (start-up included, `at` seconds from the mark,
--                                   negative before it), noise dropped (PlayKitNoise); warnings their count
--   PlayKit.log(opts?) -> string    JSON { since, errors, warnings, dropped, droppedSample }: the server's log
--                                   since the mark, noise dropped; warnings listed with opts.warnings = true. { open = false } with no run
--   PlayKit.stageClient(player?) -> string   copies the client half (PlayKitNames.ClientModules) into one Folder,
--                                   PlayerGui.<PlayKitNames.ClientFolder>, stamped with the run's mark, replacing an
--                                   earlier copy, and records it for undo: JSON { staged, player, path }. player defaults
--                                   to the first player; errors with no run open or no PlayerGui
--   PlayKit.close(opts?) -> string  undoes everything the run recorded (PlayKitUndo.runAll, newest first), then removes
--                                   the run folder: JSON { undone, failed, errors, warnings, dropped, droppedSample } with
--                                   the server's log since the mark. { open = false } with no run
-- Every entry calls PlayKitGuard.assertPlay first (errors outside Studio or outside Play). opts.maxChars on open, log
-- and close raises the reply's length limit (PlayKitJson.DEFAULT_MAX_CHARS) when a reply ends in PlayKitJson's trim
-- marker; a reply's scalar fields always come before its lists, so a cut keeps them.
--
-- Play recipes (brief 83 item 5): a feature's Play checks as committed recipes, one call each, PASS or FAIL lines from
-- live state: PlayKitRecipe's header. They need the client staged (stageClient) and armed once
-- (PlayKitRecipeClient.arm in the Client data model); PlayKitRecipe.report("food") runs the food mesh recipes.
--
-- Adding a tool: one new module per tool beside this one (PlayKit<Tool>.luau), each entry calling
-- PlayKitGuard.assertPlay (or assertStudio for an Edit tool) first. Before each side effect in Play it calls
-- PlayKitUndo.record(kind, { target, field }) (an attribute or property it changes, an instance it makes), so close()
-- undoes it; client-visible changes are made from the server through something that replicates (an attribute on the
-- Player, an instance in its PlayerGui). Its names go in PlayKitNames, and it returns PlayKitJson.encode(...), passing
-- an opts.maxChars through. A tool
-- the client runs is added to PlayKitNames.ClientModules with the modules it requires.
-- Test: the pure parts are tests/playkit_json.luau, tests/playkit_noise.luau and tests/playkit_undo_rules.luau; this
-- glue is proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKit. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKit.luau.

local Players = game:GetService("Players")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitLog = require("./PlayKitLog")
local PlayKitNames = require("./PlayKitNames")
local PlayKitNoise = require("./PlayKitNoise")
local PlayKitRun = require("./PlayKitRun")
local PlayKitUndo = require("./PlayKitUndo")

export type Options = { maxChars: number? }
export type LogOptions = { warnings: boolean?, maxChars: number? }

local Attr = PlayKitNames.Attr
-- no log entry is older than this, so a read from it is the whole history
local ALL_HISTORY = -math.huge

local PlayKit = {}

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

local function closed(): string
	return reply({ open = false }, nil)
end

local function rootOf(player: Player?): BasePart?
	local character = if player ~= nil then player.Character else nil
	local root = if character ~= nil then character:FindFirstChild(PlayKitNames.Part.Root) else nil
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function logFields(read: PlayKitNoise.Filtered, listWarnings: boolean): { [string]: any }
	return {
		errors = read.errors,
		warnings = if listWarnings then read.warnings else #read.warnings,
		dropped = read.dropped,
		droppedSample = read.droppedSample,
	}
end

function PlayKit.open(opts: Options?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.ensure()
	local since = PlayKitRun.openedAt(run)
	local player = Players:GetPlayers()[1]
	local root = rootOf(player)
	local out = logFields(PlayKitLog.read(ALL_HISTORY, since), false)
	out.ready = root ~= nil
	out.player = if player ~= nil then player.Name else nil
	out.pos = if root ~= nil then root.Position else nil
	out.since = since
	return reply(out, opts)
end

function PlayKit.log(opts: LogOptions?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	if run == nil then
		return closed()
	end
	local since = PlayKitRun.openedAt(run)
	local out = logFields(PlayKitLog.read(since), opts ~= nil and opts.warnings == true)
	out.since = since
	return reply(out, opts)
end

function PlayKit.stageClient(player: Player?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	if run == nil then
		error("PlayKit.stageClient: no run is open; call PlayKit.open() first", 2)
	end
	local who = if player ~= nil then player else Players:GetPlayers()[1]
	local gui = if who ~= nil then who:FindFirstChildOfClass(PlayKitNames.Class.PlayerGui) else nil
	if who == nil or gui == nil then
		error("PlayKit.stageClient: no player with a PlayerGui", 2)
	end
	local earlier = gui:FindFirstChild(PlayKitNames.ClientFolder)
	if earlier ~= nil then
		earlier:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = PlayKitNames.ClientFolder
	folder:SetAttribute(Attr.OpenedAt, PlayKitRun.openedAt(run))
	local kit: Instance = assert(script.Parent, "PlayKit sits in its folder")
	for _, name in PlayKitNames.ClientModules do
		local module = kit:FindFirstChild(name)
		if module == nil then
			error("PlayKit.stageClient: the client module " .. name .. " is missing from " .. kit:GetFullName(), 2)
		end
		module:Clone().Parent = folder
	end
	PlayKitUndo.record(PlayKitNames.UndoKind.Destroy, { target = folder })
	folder.Parent = gui
	return reply({ staged = true, player = who.Name, path = folder:GetFullName() }, nil)
end

function PlayKit.close(opts: Options?): string
	PlayKitGuard.assertPlay()
	local run = PlayKitRun.get()
	if run == nil then
		return closed()
	end
	local since = PlayKitRun.openedAt(run)
	local tally = PlayKitUndo.runAll()
	local out = logFields(PlayKitLog.read(since), false)
	out.undone = tally.done
	out.failed = tally.failed
	PlayKitRun.remove()
	return reply(out, opts)
end

return table.freeze(PlayKit)
