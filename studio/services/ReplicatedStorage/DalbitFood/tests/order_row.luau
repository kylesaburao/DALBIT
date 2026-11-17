-- Offline test of the order row's published shape (studio/services/ReplicatedStorage/DalbitFood/OrderRowRules.luau):
-- encode then decode returns the same entries, a bad entry is dropped with a reason, and a broken string is refused;
-- row merges by item and caps, fraction, alpha and gone follow the injected clock, fillHalves fills clockwise. The
-- look's numbers are Kit.Food.OrderRow's, with Plan.luau and Kit.luau passed in as source text and loaded in a shim
-- environment (as menucard.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/order_row.luau studio/build/Plan.luau kit
-- It prints one line per test and the totals; it exits with an error when a test fails.
local Rules = require("../OrderRowRules")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
-- the standard globals Kit.luau reads
local LIBS = {
	math = math,
	string = string,
	table = table,
	type = type,
	typeof = typeof,
	pairs = pairs,
	ipairs = ipairs,
	next = next,
	pcall = pcall,
	error = error,
	assert = assert,
	tostring = tostring,
	tonumber = tonumber,
	select = select,
	setmetatable = setmetatable,
	getmetatable = getmetatable,
	rawget = rawget,
	rawset = rawset,
	unpack = table.unpack,
	print = print,
	warn = warn,
	os = os,
	utf8 = utf8,
	bit32 = bit32,
	buffer = buffer,
}
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function colour(r, g, b)
	return {
		R = r,
		G = g,
		B = b,
		Lerp = function(self)
			return self
		end,
	}
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return colour(r / 255, g / 255, b / 255)
			end,
			new = colour,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = LIBS })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function same(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local P, F = Rules.PHASE, Rules.FIELD
local entries: { Rules.Entry } = {
	{ id = "12:Soju", item = "Soju", count = 2, phase = P.Cooking, start = 1234.567, length = 41.25, done = false },
	{ id = '13:Odd"\\Item', item = 'Odd"\\Item', count = 1, phase = P.Landed, start = 0.1, length = 0, done = true },
	{ id = "14:PorkSet", item = "PorkSet", count = 3, phase = P.Waiting, start = -1, length = 1e-3, done = false },
}

test("encode then decode round-trips every field", function()
	local back, why = Rules.decode(Rules.encode(entries))
	assert(back ~= nil, tostring(why))
	same(#back, #entries, "count")
	for i, e in entries do
		for _, field in F do
			same((back[i] :: any)[field], (e :: any)[field], "entry " .. i .. " " .. field)
		end
	end
end)

test("an empty row round-trips", function()
	local back = Rules.decode(Rules.encode({}))
	assert(back ~= nil, "decode failed")
	same(#back, 0, "count")
end)

test("a bad entry is dropped and the reason says so", function()
	local raw = Rules.encode(entries):gsub('"Cooking"', '"Boiling"')
	local back, why = Rules.decode(raw)
	assert(back ~= nil, "decode failed")
	same(#back, #entries - 1, "count")
	assert(why ~= nil, "no reason")
end)

test("a broken string is refused", function()
	local back = Rules.decode("{nope")
	same(back, nil, "result")
	same((Rules.decode("[{" :: string)), nil, "truncated")
end)

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local OR = Kit.Food.OrderRow
local cfg: Rules.Config =
	{ Hold = OR.Hold, LandedFlash = OR.LandedFlash, FadeSeconds = OR.FadeSeconds, MaxIcons = OR.MaxIcons }
local T0, LEN = 1000, 40 -- the injected clock's start, and a phase's estimate

local function entry(
	id: string,
	item: string,
	phase: Rules.Phase,
	count: number?,
	start: number?,
	done: boolean?
): Rules.Entry
	return {
		id = id,
		item = item,
		count = count or 1,
		phase = phase,
		start = start or T0,
		length = LEN,
		done = done or false,
	}
end
local function icon(phase: Rules.Phase, start: number?, done: boolean?): Rules.Icon
	return { item = "Soju", count = 1, phase = phase, start = start or T0, length = LEN, done = done or false }
end

test("row keeps oldest first and merges an item across tickets into one icon with the total count", function()
	local r = Rules.row(
		{ entry("1:A", "A", P.Cooking, 2), entry("1:B", "B", P.Cooking), entry("2:A", "A", P.Waiting, 3) },
		cfg.MaxIcons
	)
	same(#r.shown, 2, "icons")
	same(r.shown[1].item, "A", "first")
	same(r.shown[1].count, 5, "total")
	same(r.shown[2].item, "B", "second")
	same(r.more, 0, "more")
end)

test("a merged icon's ring is the oldest open ticket's, not a later one's", function()
	local r = Rules.row({ entry("1:A", "A", P.Carrying, 1, 500), entry("2:A", "A", P.Cooking, 1, 900) }, cfg.MaxIcons)
	same(r.shown[1].phase, P.Carrying, "phase")
	same(r.shown[1].start, 500, "start")
end)

test("when the oldest ticket lands the icon flashes and the ring moves to the next", function()
	local r = Rules.row({ entry("1:A", "A", P.Landed, 1, 700), entry("2:A", "A", P.Cooking, 2, 900) }, cfg.MaxIcons)
	local ic = r.shown[1]
	same(ic.phase, P.Cooking, "phase")
	same(ic.start, 900, "start")
	same(ic.count, 2, "only open tickets count")
	same(ic.flash, 700, "flash")
end)

test("an icon whose tickets are all landed shows the last to land and their total, with no flash", function()
	local r = Rules.row({ entry("1:A", "A", P.Landed, 1, 700), entry("2:A", "A", P.Landed, 2, 800) }, cfg.MaxIcons)
	same(r.shown[1].phase, P.Landed, "phase")
	same(r.shown[1].start, 800, "start")
	same(r.shown[1].count, 3, "count")
	same(r.shown[1].flash, nil, "flash")
end)

test("an open icon with no landed ticket has no flash", function()
	same(Rules.row({ entry("1:A", "A", P.Cooking) }, cfg.MaxIcons).shown[1].flash, nil, "flash")
end)

test("row caps at the limit and +N counts the folded icons, not their quantity", function()
	local list = {}
	for i = 1, cfg.MaxIcons + 2 do
		table.insert(list, entry(i .. ":I" .. i, "I" .. i, P.Cooking, 5))
	end
	local r = Rules.row(list, cfg.MaxIcons)
	same(#r.shown, cfg.MaxIcons, "shown")
	same(r.more, 2, "more")
	same(r.shown[1].item, "I1", "oldest first")
	same(Rules.row(list, 0).more, #list, "cap 0 folds all")
	same(#Rules.row({}, cfg.MaxIcons).shown, 0, "empty")
end)

test("a merged item folded past the cap counts once in +N", function()
	local list = {}
	for i = 1, cfg.MaxIcons do
		table.insert(list, entry(i .. ":I" .. i, "I" .. i, P.Cooking))
	end
	table.insert(list, entry("x:Z", "Z", P.Cooking))
	table.insert(list, entry("y:Z", "Z", P.Waiting))
	same(Rules.row(list, cfg.MaxIcons).more, 1, "more")
end)

test("fraction: Waiting is empty however long it has waited", function()
	near(Rules.fraction(icon(P.Waiting), T0 + LEN * 3, cfg), 0, "fraction")
end)

test("fraction: Cooking and Carrying rise linearly with the injected clock", function()
	for _, phase in { P.Cooking, P.Carrying } do
		near(Rules.fraction(icon(phase), T0, cfg), 0, phase .. " start")
		near(Rules.fraction(icon(phase), T0 + LEN * cfg.Hold / 2, cfg), cfg.Hold / 2, phase .. " middle")
	end
end)

test("fraction: an overrun holds at Hold, never full, until the real event", function()
	near(Rules.fraction(icon(P.Carrying), T0 + LEN * 10, cfg), cfg.Hold, "carrying")
	near(Rules.fraction(icon(P.Cooking), T0 + LEN * 10, cfg), cfg.Hold, "cooking")
	assert(cfg.Hold < 1, "Hold must be short of full")
end)

test("fraction: no length holds at Hold, and a clock behind the start reads as the start", function()
	local noLen = icon(P.Cooking)
	noLen.length = 0
	near(Rules.fraction(noLen, T0, cfg), cfg.Hold, "no length")
	near(Rules.fraction(icon(P.Carrying), T0 - 5, cfg), 0, "skew")
end)

test("fraction: a plated Cooking icon and a Landed one are full", function()
	near(Rules.fraction(icon(P.Cooking, T0, true), T0, cfg), 1, "done")
	near(Rules.fraction(icon(P.Landed), T0, cfg), 1, "landed")
end)

test("alpha: opaque for every phase but a landed icon past its flash", function()
	for _, phase in { P.Waiting, P.Cooking, P.Carrying } do
		near(Rules.alpha(icon(phase), T0 + 1e6, cfg), 1, phase)
	end
	near(Rules.alpha(icon(P.Landed), T0, cfg), 1, "landed start")
	near(Rules.alpha(icon(P.Landed), T0 + cfg.LandedFlash, cfg), 1, "flash end")
end)

test("alpha: a landed icon fades linearly to 0 over FadeSeconds after the flash", function()
	near(Rules.alpha(icon(P.Landed), T0 + cfg.LandedFlash + cfg.FadeSeconds / 2, cfg), 0.5, "half")
	near(Rules.alpha(icon(P.Landed), T0 + cfg.LandedFlash + cfg.FadeSeconds, cfg), 0, "end")
	near(Rules.alpha(icon(P.Landed), T0 + 1e6, cfg), 0, "long after")
end)

test("gone: only a landed icon past flash and fade", function()
	same(Rules.gone(icon(P.Landed), T0 + cfg.LandedFlash + cfg.FadeSeconds - 0.01, cfg), false, "fading")
	same(Rules.gone(icon(P.Landed), T0 + cfg.LandedFlash + cfg.FadeSeconds, cfg), true, "faded")
	same(Rules.gone(icon(P.Carrying), T0 + 1e6, cfg), false, "carrying never")
end)

test("fillHalves: empty, a quarter, half, three quarters and full, clockwise from twelve", function()
	local cases = { { 0, 180, 0 }, { 0.25, 270, 0 }, { 0.5, 360, 0 }, { 0.75, 360, 90 }, { 1, 360, 180 } }
	for _, c in cases do
		local h = Rules.fillHalves(c[1])
		near(h.right, c[2], "right at " .. c[1])
		near(h.left, c[3], "left at " .. c[1])
	end
end)

test("fillHalves clamps a fraction outside 0 to 1", function()
	near(Rules.fillHalves(-1).right, 180, "below")
	near(Rules.fillHalves(2).left, 180, "above")
end)

test("viewYaw holds the rest yaw while reduce motion is on and turns otherwise", function()
	near(Rules.viewYaw(true, 35, 200), 35, "held")
	near(Rules.viewYaw(false, 35, 200), 200, "turning")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
