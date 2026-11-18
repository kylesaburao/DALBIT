--!strict
-- The Probe tool, client half (brief 70 item 2, tool 2): the server half's entries (PlayKitProbe) read in the Client data
-- model, plus gui. The client reads what it has: a part streamed out is missing here though the server has it, and the
-- reply then carries streamedOut. Staged with the rest of the client (PlayKit.stageClient), then in the Client data model:
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitProbeClient).gui("LiftHud")
-- The other entries are called the same way: attrs(path), prompt(path), music(), lift(id?), cueLog(), kit(path); each is
-- the server half's (PlayKitProbe's header), each opts the same.
--   PlayKitProbeClient.gui(screenGui, opts?) -> string  { screenGui, objects, total, offset, limit, next?, viewport }: the
--                                  visible TextLabels and GuiButtons under PlayerGui.<screenGui> (shown through every
--                                  ancestor's Visible and the ScreenGui's Enabled), sorted top to bottom then left to
--                                  right, each with path (names below the ScreenGui), class, text, pos and size
--                                  (AbsolutePosition and AbsoluteSize), click (its centre plus the GUI inset, the viewport
--                                  point user_mouse_input takes) and onScreen (click inside the viewport); opts.offset and
--                                  opts.limit page. { screenGui, missing } when the ScreenGui is not in PlayerGui
-- Errors outside Studio or Play, and when not staged (stageClient first).
-- Test: the click point and paging are tests/playkit_probe_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitProbeClient (staged to PlayerGui.DalbitPlayKitClient). Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeClient.luau.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")
local PlayKitProbeNames = require("./PlayKitProbeNames")
local PlayKitProbeRead = require("./PlayKitProbeRead")
local PlayKitProbeRules = require("./PlayKitProbeRules")

export type Options = PlayKitProbeRead.Options

local Class = PlayKitProbeNames.Class
local NAME_JOIN = "."

local PlayKitProbeClient = {}

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

-- whether a gui object is shown: itself and every ancestor up to its ScreenGui visible, the ScreenGui enabled
local function isShown(item: GuiObject): boolean
	local node: Instance? = item
	while node ~= nil do
		if node:IsA(Class.ScreenGui) then
			return (node :: ScreenGui).Enabled
		elseif node:IsA(Class.GuiObject) and not (node :: GuiObject).Visible then
			return false
		end
		node = node.Parent
	end
	return true
end

-- the names from below the ScreenGui down to item
local function relativePath(item: Instance, screen: Instance): string
	local names: { string } = {}
	local node: Instance? = item
	while node ~= nil and node ~= screen do
		table.insert(names, 1, node.Name)
		node = node.Parent
	end
	return table.concat(names, NAME_JOIN)
end

local function textOf(item: GuiObject): string
	if item:IsA(Class.TextLabel) then
		return (item :: TextLabel).Text
	elseif item:IsA(Class.TextButton) then
		return (item :: TextButton).Text
	end
	return ""
end

local function objectRow(item: GuiObject, screen: Instance, inset: Vector2, viewport: Vector2): { [string]: any }
	local at, size = item.AbsolutePosition, item.AbsoluteSize
	local click = PlayKitProbeRules.clickPoint(at.X, at.Y, size.X, size.Y, inset.X, inset.Y)
	return {
		path = relativePath(item, screen),
		class = item.ClassName,
		text = textOf(item),
		pos = at,
		size = size,
		click = click,
		onScreen = PlayKitProbeRules.inside(click, viewport.X, viewport.Y),
	}
end

local function shownObjects(screen: Instance): { GuiObject }
	local found: { GuiObject } = {}
	for _, item in screen:GetDescendants() do
		local wanted = item:IsA(Class.TextLabel) or item:IsA(Class.GuiButton)
		if wanted and isShown(item :: GuiObject) then
			table.insert(found, item :: GuiObject)
		end
	end
	table.sort(found, function(a, b)
		local pa, pb = a.AbsolutePosition, b.AbsolutePosition
		if pa.Y ~= pb.Y then
			return pa.Y < pb.Y
		end
		return pa.X < pb.X
	end)
	return found
end

function PlayKitProbeClient.gui(screenGui: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass(PlayKitNames.Class.PlayerGui)
	local screen = if playerGui ~= nil then playerGui:FindFirstChild(screenGui) else nil
	if screen == nil then
		return reply({ screenGui = screenGui, missing = screenGui }, opts)
	end
	local camera = workspace.CurrentCamera
	local viewport = if camera ~= nil then camera.ViewportSize else Vector2.zero
	local inset = GuiService:GetGuiInset()
	local rows: { { [string]: any } } = {}
	for _, item in shownObjects(screen) do
		table.insert(rows, objectRow(item, screen, inset, viewport))
	end
	local page =
		PlayKitProbeRules.page(rows, if opts ~= nil then opts.offset else nil, if opts ~= nil then opts.limit else nil)
	return reply({
		screenGui = screenGui,
		objects = page.items,
		total = page.total,
		offset = page.offset,
		limit = page.limit,
		next = page.next,
		viewport = viewport,
	}, opts)
end

function PlayKitProbeClient.attrs(path: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.attrs(path), opts)
end

function PlayKitProbeClient.prompt(path: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.prompts(path, opts), opts)
end

function PlayKitProbeClient.music(opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.music(), opts)
end

function PlayKitProbeClient.lift(id: (string | number)?, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.lift(id, opts), opts)
end

function PlayKitProbeClient.cueLog(opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.cueLog(), opts)
end

function PlayKitProbeClient.kit(path: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.kit(path, opts), opts)
end

return table.freeze(PlayKitProbeClient)
