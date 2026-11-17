--!strict
-- The PlayKit's HUD overlap check (brief 70 item 2): the gate of docs/ops/ui-loop.md stage 4 as a client module. The
-- engine's real layout of the open screen as a pass or fail, read-only: it walks the visible GuiObjects under a root (an
-- element is visible when it and every GuiObject above it are Visible and its ScreenGui is Enabled) and hands each leaf
-- to HudOverlapRules (pure; its header is the maths' contract, offline tests studio/player/tests/hud_overlap.luau):
--   leaves: every GuiButton and TextBox, and every TextLabel with words; decorative frames and images are not leaves
--   panes: the nearest GuiObject above a leaf whose HudNames.Attr.HudPane attribute is true, else the root: the root
--     GuiObject when the path names one, else the ScreenGui's area (HudViewport.area, so under Studio's phone override
--     the override's screen)
--   scrollers: a leaf inside a ScrollingFrame is cut to its window, and dropped when scrolled out of it
--   faults: two leaves overlapping (unless one sits inside the other), a leaf outside its pane, a TextLabel whose
--     words don't fit or whose TextBounds exceed its box; HudOverlapRules.TOLERANCE (sub-pixel rounding) is the only
--     threshold
-- A root that isn't found, a disabled ScreenGui or a walk with no leaves is a FAIL.
-- In the Client data model, after PlayKit.open() and PlayKit.stageClient() on the server (PlayKitClient's header):
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitHud).hudOverlap("<ScreenGui>")
--   return require(game:GetService("Players").LocalPlayer.PlayerGui.DalbitPlayKitClient.PlayKitHud).hudOverlap("<ScreenGui>.<Frame>", { "<Name>" })
-- studio/gates/hud_overlap.luau is the same call as a paste.
--   PlayKitHud.hudOverlap(target, skips?, opts?) -> string   target is a ScreenGui in PlayerGui by name, or a root
--                                  GuiObject by its path from PlayerGui as it stands then (a ScreenGui, a ".", the names
--                                  down); skips lists names whose subtrees, at any depth, are skipped. JSON { verdict
--                                  (PASS, or FAIL with the fault count), lines }: lines are the root, the camera's
--                                  viewport, the Studio override (Kit.Display.ViewportOverrideAttribute) when set, the
--                                  area, the leaf and pane counts, then up to HudOverlapRules.MAX_LISTED fault lines
--                                  naming both paths and their boxes. opts.maxChars raises the reply's length limit
--                                  (PlayKitJson)
-- A root path names the tree as it is at the call: once Studio's phone override has been set, HudViewport.confine holds
-- a confined GUI's children in one Frame of its own, so pass the ScreenGui's name there, which every viewport shares.
-- Requires ReplicatedStorage.DalbitPlayer (HudOverlapRules, HudViewport, HudNames) and DalbitShared.Kit in the place.
-- Test: the verdict split is tests/playkit_hud_rules.luau's, the maths studio/player/tests/hud_overlap.luau's; the walk is
-- proved by a Play run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitHud (staged to PlayerGui.DalbitPlayKitClient).
-- Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitHud.luau.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitHudRules = require("./PlayKitHudRules")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")

local HudOverlapRules = require(ReplicatedStorage.DalbitPlayer.HudOverlapRules)
local HudViewport = require(ReplicatedStorage.DalbitPlayer.HudViewport)
local HudNames = require(ReplicatedStorage.DalbitPlayer.HudNames)
local Kit = require(ReplicatedStorage.DalbitShared.Kit)

type Rect = HudOverlapRules.Rect
type Leaf = HudOverlapRules.Leaf
type Pane = HudOverlapRules.Pane
export type Options = { maxChars: number? }

local PANE_ATTR = HudNames.Attr.HudPane
local OVERRIDE_ATTR = Kit.Display.ViewportOverrideAttribute
local PLAYER_GUI = PlayKitNames.Class.PlayerGui
local PATH_SEP = "." -- a root path's separator, as GetFullName writes it
local AREA = " (area)" -- the fallback pane's name: the ScreenGui's area
local FAIL = "FAIL"

local PlayKitHud = {}

local function boxOf(g: GuiBase2d): Rect
	return { x = g.AbsolutePosition.X, y = g.AbsolutePosition.Y, w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y }
end

local function isLeaf(g: GuiObject): boolean
	return g:IsA("GuiButton") or g:IsA("TextBox") or (g:IsA("TextLabel") and g.Text ~= "")
end

-- what a walk carries down: the path, the nearest leaf and pane above, and the scrollers' window
type Walk = { path: string, holder: number?, pane: number, clip: Rect? }

type State = { leaves: { Leaf }, panes: { Pane }, skip: { [string]: boolean } }

local function enter(s: State, g: GuiObject, at: Walk): Walk?
	local path = at.path .. PATH_SEP .. g.Name
	local pane = at.pane
	if g:GetAttribute(PANE_ATTR) == true then
		table.insert(s.panes, { path = path, box = boxOf(g) })
		pane = #s.panes
	end
	local holder = at.holder
	if isLeaf(g) then
		local leaf: Leaf = { path = path, box = boxOf(g), clip = at.clip, holder = holder, pane = pane }
		if g:IsA("TextLabel") then
			leaf.text = { fits = g.TextFits, w = g.TextBounds.X, h = g.TextBounds.Y }
		end
		table.insert(s.leaves, leaf)
		holder = #s.leaves
	end
	local clip = at.clip
	if g:IsA("ScrollingFrame") then
		local window = boxOf(g)
		clip = if clip ~= nil then HudOverlapRules.cut(clip, window) else window
		if clip == nil then
			return nil -- the scroller itself is scrolled out of view: nothing under it is on screen
		end
	end
	return { path = path, holder = holder, pane = pane, clip = clip }
end

local function walk(s: State, parent: Instance, at: Walk)
	for _, child in parent:GetChildren() do
		if s.skip[child.Name] == true or child:IsA("LayerCollector") then
			continue -- a skipped subtree, or another screen
		end
		if child:IsA("GuiObject") then
			if child.Visible then
				local inner = enter(s, child, at)
				if inner ~= nil then
					walk(s, child, inner)
				end
			end
		else
			walk(s, child, at) -- a Folder or a constraint: its GuiObjects draw in its parent's place
		end
	end
end

-- the root by its path from PlayerGui, or nil
local function find(target: string): Instance?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass(PLAYER_GUI)
	local at: Instance? = playerGui
	for _, name in string.split(target, PATH_SEP) do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end

-- whether the root and every GuiObject above it are Visible and its ScreenGui is Enabled
local function shown(root: Instance, screen: ScreenGui): boolean
	local at: Instance? = root
	while at ~= nil and at ~= screen do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return screen.Enabled
end

-- the root's pane: the nearest GuiObject from the root up marked as a pane, else the root GuiObject, else the
-- ScreenGui's area
local function above(target: string, root: Instance, screen: ScreenGui): Pane
	local at: Instance? = root
	while at ~= nil and at ~= screen do
		if at:IsA("GuiObject") and at:GetAttribute(PANE_ATTR) == true then
			return { path = if at == root then target else at:GetFullName(), box = boxOf(at) }
		end
		at = at.Parent
	end
	if root:IsA("GuiObject") then
		return { path = target, box = boxOf(root) }
	end
	local area = HudViewport.area(screen)
	return {
		path = target .. AREA,
		box = { x = screen.AbsolutePosition.X, y = screen.AbsolutePosition.Y, w = area.X, h = area.Y },
	}
end

-- the window of the scrollers above the root (not the root itself: walk cuts by its own), nil when none
local function scrolled(root: Instance, screen: ScreenGui): Rect?
	local clip: Rect? = nil
	local at = root.Parent
	while at ~= nil and at ~= screen do
		if at:IsA("ScrollingFrame") then
			local window = boxOf(at)
			local cut = if clip ~= nil then HudOverlapRules.cut(clip, window) else window
			-- scrolled out of view: an empty window, so every leaf is dropped and the report FAILs on no leaves
			clip = if cut ~= nil then cut else { x = window.x, y = window.y, w = 0, h = 0 }
		end
		at = at.Parent
	end
	return clip
end

local function viewportLines(screen: ScreenGui?): { string }
	local lines = {}
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		table.insert(lines, string.format("viewport %.0fx%.0f", camera.ViewportSize.X, camera.ViewportSize.Y))
	end
	local override = Players.LocalPlayer:GetAttribute(OVERRIDE_ATTR)
	if override ~= nil then
		table.insert(lines, string.format("override %s %s", OVERRIDE_ATTR, tostring(override)))
	end
	if screen ~= nil then
		local area = HudViewport.area(screen)
		table.insert(lines, string.format("area %.0fx%.0f", area.X, area.Y))
	end
	return lines
end

local function failed(lines: { string }, why: string): string
	table.insert(lines, "  " .. why)
	table.insert(lines, FAIL)
	return table.concat(lines, "\n")
end

-- the check's report text (HudOverlapRules.report's form)
local function check(target: string, skip: { string }?): string
	local lines = { "root " .. target }
	local root = find(target)
	if root == nil then
		return failed(lines, "no root at " .. PLAYER_GUI .. PATH_SEP .. target)
	end
	local screen = if root:IsA("ScreenGui") then root else root:FindFirstAncestorWhichIsA("ScreenGui")
	if screen == nil then
		return failed(lines, "the root is not in a ScreenGui")
	end
	for _, line in viewportLines(screen) do
		table.insert(lines, line)
	end
	if not shown(root, screen) then
		return failed(lines, "the root is hidden or its ScreenGui is disabled")
	end
	local s: State = { leaves = {}, panes = { above(target, root, screen) }, skip = {} }
	local clip = scrolled(root, screen)
	if skip ~= nil then
		for _, name in skip do
			s.skip[name] = true
		end
	end
	walk(s, root, { path = target, holder = nil, pane = 1, clip = clip })
	table.insert(lines, string.format("leaves %d  panes %d", #s.leaves, #s.panes))
	return HudOverlapRules.report(lines, s.leaves, s.panes, HudOverlapRules.check(s.leaves, s.panes))
end

function PlayKitHud.hudOverlap(target: string, skips: { string }?, opts: Options?): string
	PlayKitGuard.assertPlay()
	local split = PlayKitHudRules.split(check(target, skips))
	return PlayKitJson.encode(
		{ verdict = split.verdict, lines = split.lines },
		{ maxChars = if opts ~= nil then opts.maxChars else nil }
	)
end

return table.freeze(PlayKitHud)
