--!strict
-- The PlayKit recorder's pure rules (brief 70 item 2, tool 7): the names and limits, the spec's check, one sample's
-- shape, when the sampler stops and which samples a page holds. No Roblox API (a reader is passed in); PlayKitRec (the
-- glue) calls it and tests/playkit_rec_rules.luau drives it.
--   PlayKitRecRules.NAMES.<n>        DefaultId (the recorder id when none is given), FolderPrefix (a recorder's Folder is
--                                    this and its id), CountAttr and StatusAttr (on that Folder: the samples taken, and
--                                    Running or Full), Status.Running / Status.Full, PathSeparator
--   PlayKitRecRules.INTERVAL         seconds between samples; MAX_SAMPLES the most one recorder takes (it then stops
--                                    sampling and reads Full); MAX_TARGETS the most spec entries; PAGE_LIMIT the samples a
--                                    read returns by default and PAGE_LIMIT_MAX the most; SAMPLE_MAX_CHARS the length limit
--                                    of one stored sample's JSON
--   PlayKitRecRules.validateSpec(spec) -> (boolean, string?)   a spec is a list of 1 to MAX_TARGETS entries { path: string,
--                                    attrs: { string }?, props: { string }? }, each naming at least one attribute or
--                                    property; the string says why not
--   PlayKitRecRules.splitPath(path) -> { string }   a dotted path from the DataModel ("Workspace.Model.Part") in parts
--   PlayKitRecRules.keyOf(path, kind, name) -> string   a sample value's key: path, then "@" and the attribute's name or
--                                    "." and the property's name
--   PlayKitRecRules.values(spec, read) -> { [string]: any }   one sample's values: read(path, kind, name) is called for
--                                    each wanted attribute (kind "attr") and property (kind "prop"); a nil reading (the
--                                    instance or member is absent) leaves the key out
--   PlayKitRecRules.shape(elapsed, values) -> { t, v }   one sample: seconds since the start, and its values
--   PlayKitRecRules.tick(count, alive) -> "sample" | "full" | "gone"   the sampler's next step: gone when its Folder has
--                                    left the tree, full once MAX_SAMPLES are taken, else sample
--   PlayKitRecRules.page(total, offset, limit) -> (number, number)   the first and last sample index (1-based, last < first
--                                    for none) of a page of `total`, offset samples in, at most limit (PAGE_LIMIT by
--                                    default, PAGE_LIMIT_MAX at most)
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_rec_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecRules. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitRecRules.luau.

export type Target = { path: string, attrs: { string }?, props: { string }? }
export type Tick = "sample" | "full" | "gone"

local NAMES = table.freeze({
	DefaultId = "default",
	FolderPrefix = "Rec_",
	CountAttr = "Count",
	StatusAttr = "Status",
	Status = table.freeze({ Running = "Running", Full = "Full" }),
	PathSeparator = ".",
	AttrMark = "@",
	PropMark = ".",
	Kind = table.freeze({ Attr = "attr", Prop = "prop" }),
	Tick = table.freeze({ Sample = "sample" :: Tick, Full = "full" :: Tick, Gone = "gone" :: Tick }),
})

local PlayKitRecRules = {
	NAMES = NAMES,
	INTERVAL = 0.25,
	MAX_SAMPLES = 240,
	MAX_TARGETS = 16,
	PAGE_LIMIT = 40,
	PAGE_LIMIT_MAX = 200,
	SAMPLE_MAX_CHARS = 2000,
}

local function nameList(list: any): (boolean, number)
	if list == nil then
		return true, 0
	end
	if type(list) ~= "table" then
		return false, 0
	end
	local count = 0
	for _, name in list do
		if type(name) ~= "string" or name == "" then
			return false, 0
		end
		count += 1
	end
	return true, count
end

function PlayKitRecRules.validateSpec(spec: any): (boolean, string?)
	if type(spec) ~= "table" or #spec == 0 then
		return false, "the spec is a non-empty list of { path, attrs?, props? }"
	end
	if #spec > PlayKitRecRules.MAX_TARGETS then
		return false, "the spec has more than " .. PlayKitRecRules.MAX_TARGETS .. " entries"
	end
	for index, entry in spec do
		if type(entry) ~= "table" or type(entry.path) ~= "string" or entry.path == "" then
			return false, "entry " .. index .. " has no path"
		end
		local attrsOk, attrCount = nameList(entry.attrs)
		local propsOk, propCount = nameList(entry.props)
		if not attrsOk or not propsOk then
			return false, "entry " .. index .. ": attrs and props are lists of names"
		end
		if attrCount + propCount == 0 then
			return false, "entry " .. index .. " names no attribute or property"
		end
	end
	return true, nil
end

function PlayKitRecRules.splitPath(path: string): { string }
	local parts = {}
	for part in string.gmatch(path, "[^" .. NAMES.PathSeparator .. "]+") do
		table.insert(parts, part)
	end
	return parts
end

function PlayKitRecRules.keyOf(path: string, kind: string, name: string): string
	return path .. (if kind == NAMES.Kind.Attr then NAMES.AttrMark else NAMES.PropMark) .. name
end

local function listOf(names: { string }?): { string }
	return if names ~= nil then names else {}
end

function PlayKitRecRules.values(spec: { Target }, read: (string, string, string) -> any): { [string]: any }
	local out: { [string]: any } = {}
	for _, entry in spec do
		for _, name in listOf(entry.attrs) do
			local value = read(entry.path, NAMES.Kind.Attr, name)
			if value ~= nil then
				out[PlayKitRecRules.keyOf(entry.path, NAMES.Kind.Attr, name)] = value
			end
		end
		for _, name in listOf(entry.props) do
			local value = read(entry.path, NAMES.Kind.Prop, name)
			if value ~= nil then
				out[PlayKitRecRules.keyOf(entry.path, NAMES.Kind.Prop, name)] = value
			end
		end
	end
	return out
end

function PlayKitRecRules.shape(elapsed: number, values: { [string]: any }): { t: number, v: { [string]: any } }
	return { t = elapsed, v = values }
end

function PlayKitRecRules.tick(count: number, alive: boolean): Tick
	if not alive then
		return NAMES.Tick.Gone
	end
	if count >= PlayKitRecRules.MAX_SAMPLES then
		return NAMES.Tick.Full
	end
	return NAMES.Tick.Sample
end

function PlayKitRecRules.page(total: number, offset: number?, limit: number?): (number, number)
	local skip = math.max(0, math.floor(offset or 0))
	local size = math.clamp(math.floor(limit or PlayKitRecRules.PAGE_LIMIT), 0, PlayKitRecRules.PAGE_LIMIT_MAX)
	local first = skip + 1
	return first, math.min(total, skip + size)
end

return table.freeze(PlayKitRecRules)
