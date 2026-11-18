--!strict
-- The Probe tool's pure rules (brief 70 item 2, tool 2): path splitting and resolving over a tree interface, paging,
-- the click point of a GUI object, whether a sampled sound advanced, and a lift car's name from an id. Pure Luau, no
-- Roblox API: the glue (PlayKitProbeRead) passes FindFirstChild as the tree, a Kit table is walked with tableChild,
-- and the offline test drives both with plain tables. One of the modules stageClient copies to the client.
--   Rules.splitPath(path, root?) -> { string }?   the dotted path's segments; a leading `root` segment (the data model's
--                                  name) is dropped; nil for an empty path or an empty segment ("A..B", "A.")
--   Rules.resolve(root, segments, child) -> Resolved<T>   walks segments from root with child(node, name) -> node?:
--                                  { node } when every segment is found (the root itself for no segments), else
--                                  { missing = "<segments up to and including the first missing one, joined>" }
--   Rules.tableChild(t, key) -> any   a table's entry by key, else by its number (a list's "1"), for walking a Kit table
--   Rules.page(items, offset?, limit?) -> Page<T>  one page: { items, total, offset, limit, next? }; offset defaults
--                                  to 0, limit to PlayKitProbeNames.Default.PAGE_LIMIT, both whole and at least 0 and 1;
--                                  next is the offset of the following page when there is one
--   Rules.keysOf(t) -> { string }     a table's keys as strings, sorted
--   Rules.clickPoint(px, py, sx, sy, ix, iy) -> Point   the centre of a GUI object at absolute position (px, py) and size
--                                  (sx, sy), plus the gui inset (ix, iy), floored: the viewport point user_mouse_input
--                                  takes
--   Rules.inside(point, vw, vh) -> boolean   whether the point lies in a viewport of vw by vh
--   Rules.advancing(t1, t2, playing1, playing2) -> boolean   a sound played through two samples: playing at both and its
--                                  time position changed
--   Rules.carName(id, prefix) -> string   a lift car's name from an id: a whole number (or its digits) gets prefix
--                                  (Kit.Lifts.CarName), any other id is the name
-- Types: Resolved, Page, Point.
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_probe_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitProbeRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitProbeRules.luau.

local PlayKitProbeNames = require("./PlayKitProbeNames")

export type Resolved<T> = { node: T?, missing: string? }
export type Page<T> = { items: { T }, total: number, offset: number, limit: number, next: number? }
export type Point = { x: number, y: number }

local SEGMENT_JOIN = "."
local DIGITS = "^%d+$"

local PlayKitProbeRules = {}

function PlayKitProbeRules.splitPath(path: string, root: string?): { string }?
	if path == "" then
		return nil
	end
	local segments = string.split(path, SEGMENT_JOIN)
	for _, segment in segments do
		if segment == "" then
			return nil
		end
	end
	if root ~= nil and segments[1] == root then
		table.remove(segments, 1)
	end
	return segments
end

function PlayKitProbeRules.resolve<T>(root: T, segments: { string }, child: (T, string) -> T?): Resolved<T>
	local node: T = root
	for i, name in segments do
		local found = child(node, name)
		if found == nil then
			return { missing = table.concat(segments, SEGMENT_JOIN, 1, i) }
		end
		node = found
	end
	return { node = node }
end

function PlayKitProbeRules.tableChild(t: any, key: string): any
	if type(t) ~= "table" then
		return nil
	end
	local direct = t[key]
	if direct ~= nil then
		return direct
	end
	local n = tonumber(key)
	if n ~= nil then
		return t[n]
	end
	return nil
end

function PlayKitProbeRules.page<T>(items: { T }, offset: number?, limit: number?): Page<T>
	local from = math.max(0, math.floor(offset or 0))
	local count = math.max(1, math.floor(limit or PlayKitProbeNames.Default.PAGE_LIMIT))
	local total = #items
	local out: { T } = {}
	for i = from + 1, math.min(total, from + count) do
		table.insert(out, items[i])
	end
	local after = from + count
	return {
		items = out,
		total = total,
		offset = from,
		limit = count,
		next = if after < total then after else nil,
	}
end

function PlayKitProbeRules.keysOf(t: { [any]: any }): { string }
	local keys: { string } = {}
	for k in t do
		table.insert(keys, tostring(k))
	end
	table.sort(keys)
	return keys
end

function PlayKitProbeRules.clickPoint(px: number, py: number, sx: number, sy: number, ix: number, iy: number): Point
	return { x = math.floor(px + sx / 2 + ix), y = math.floor(py + sy / 2 + iy) }
end

function PlayKitProbeRules.inside(point: Point, vw: number, vh: number): boolean
	return point.x >= 0 and point.y >= 0 and point.x < vw and point.y < vh
end

function PlayKitProbeRules.advancing(t1: number, t2: number, playing1: boolean, playing2: boolean): boolean
	return playing1 and playing2 and t1 ~= t2
end

function PlayKitProbeRules.carName(id: string | number, prefix: string): string
	local text = tostring(id)
	if string.match(text, DIGITS) ~= nil then
		return prefix .. text
	end
	return text
end

return table.freeze(PlayKitProbeRules)
