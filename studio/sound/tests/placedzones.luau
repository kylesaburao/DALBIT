-- Offline tests for the placed zones' start (the pure module studio/sound/PlacedZones.luau): a mock of the playlists
-- with house zones and a placed zone, the house zones all starting when the placed player never appears, the placed
-- zone starting when its tagged player appears later (and only then), the watch ignoring other zones' and non-player
-- instances, disconnecting once found and warning once when none has appeared. Run from the repo root:
--     luau studio/sound/tests/placedzones.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The zones, keys and
-- wait are the tests' own (Kit's shape, not its tracks); Kit's own placed zone is checked in
-- studio/sound/tests/placedkit.luau.
local PlacedZones = require("../PlacedZones")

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function eq(a, b, what: string)
	if a ~= b then
		error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end

local WAIT = 5
local HOUSE = { "Lobby", "Club" }
local PLACED = "Arena"
local PLAYLISTS = { Lobby = { "a1" }, Club = { "c1", "c2" }, [PLACED] = { "s1", "c1" } }
local PLACED_KIT = { [PLACED] = { sounds = { "s1" }, players = 1 } }

-- a mock instance: whether it is a player and its zone attribute
type Mock = { player: boolean, zone: string? }

-- a mock of the placed tag: the instances tagged now, the callbacks connected, the delays pending and the warnings
local function world()
	local w = { tagged = {} :: { Mock }, callbacks = {} :: { (Mock) -> () }, delays = {}, warnings = {} :: { string } }
	function w.source(): PlacedZones.Source<Mock>
		return {
			tagged = function()
				return table.clone(w.tagged)
			end,
			added = function(callback)
				table.insert(w.callbacks, callback)
				return function()
					local i = table.find(w.callbacks, callback)
					if i ~= nil then
						table.remove(w.callbacks, i)
					end
				end
			end,
			zoneOf = function(m)
				return m.zone
			end,
			isPlayer = function(m)
				return m.player
			end,
			delay = function(seconds, callback)
				table.insert(w.delays, { seconds = seconds, callback = callback })
			end,
			warn = function(message)
				table.insert(w.warnings, message)
			end,
			wait = WAIT,
		}
	end
	-- tag `m` now: every connected callback sees it
	function w.tag(m: Mock)
		table.insert(w.tagged, m)
		for _, callback in table.clone(w.callbacks) do
			callback(m)
		end
	end
	-- the pending delays run, as the time passes
	function w.elapse()
		local due = w.delays
		w.delays = {}
		for _, d in due do
			d.callback()
		end
	end
	return w
end

-- PlacedZones.start over the mock, recording each zone's start in order
local function start(w)
	local started, players = {}, {}
	local watches = PlacedZones.start(PLAYLISTS, PLACED_KIT, {
		source = function()
			return w.source()
		end,
		placed = function(zone, player)
			table.insert(started, zone)
			players[zone] = player
		end,
		house = function(zone)
			table.insert(started, zone)
		end,
		warn = function(message)
			table.insert(w.warnings, message)
		end,
	})
	return started, players, watches
end

test("the house zones are the playlists less the placed ones", function()
	local house = PlacedZones.house(PLAYLISTS, PLACED_KIT)
	eq(#house, #HOUSE, "house zone count")
	for _, zone in HOUSE do
		truthy(table.find(house, zone), zone .. ": not a house zone")
	end
	truthy(table.find(house, PLACED) == nil, "the placed zone is a house zone")
end)

test("a placed player that never appears holds up no house zone", function()
	local w = world()
	local started, _, watches = start(w)
	eq(#started, #HOUSE, "zones started")
	for _, zone in HOUSE do
		truthy(table.find(started, zone), zone .. ": not started")
	end
	truthy(table.find(started, PLACED) == nil, "the placed zone started with no player")
	eq(watches[PLACED].found(), false, "found")
	eq(#w.callbacks, 1, "still listening")
end)

test("the placed zone starts when its tagged player appears later, once", function()
	local w = world()
	local started, players, watches = start(w)
	local player: Mock = { player = true, zone = PLACED }
	w.tag(player)
	eq(started[#started], PLACED, "the placed zone's start")
	eq(players[PLACED], player, "its player")
	truthy(watches[PLACED].found(), "found")
	eq(#w.callbacks, 0, "the tag's connection is disconnected once found")
	w.tag({ player = true, zone = PLACED })
	eq(#started, #HOUSE + 1, "a second player starts nothing")
end)

test("a placed player already tagged starts at once, before the house zones", function()
	local w = world()
	local player: Mock = { player = true, zone = PLACED }
	w.tagged = { player }
	local started = start(w)
	eq(started[1], PLACED, "the placed zone first")
	eq(#started, #HOUSE + 1, "every zone")
	eq(#w.callbacks, 0, "no connection left")
end)

test("the watch passes over other zones' players and other instances", function()
	local w = world()
	local found = {}
	local watch = PlacedZones.watch(PLACED, w.source(), function(p)
		table.insert(found, p)
	end)
	w.tag({ player = true, zone = "Lobby" })
	w.tag({ player = false, zone = PLACED })
	w.tag({ player = true, zone = nil })
	eq(#found, 0, "found")
	eq(watch.found(), false, "found()")
	local player: Mock = { player = true, zone = PLACED }
	w.tag(player)
	eq(found[1], player, "its own player")
end)

test("it warns once when no player has appeared after the wait, and keeps looking", function()
	local w = world()
	start(w)
	eq(#w.delays, 1, "one warning pending")
	eq(w.delays[1].seconds, WAIT, "after the source's wait")
	w.elapse()
	eq(#w.warnings, 1, "warnings")
	truthy(string.find(w.warnings[1], PLACED, 1, true), "the warning names the zone")
	w.elapse()
	eq(#w.warnings, 1, "warned once")
	w.tag({ player = true, zone = PLACED })
	truthy(true, "found after the warning")
end)

test("no warning once the player has appeared, or after stop()", function()
	local w = world()
	start(w)
	w.tag({ player = true, zone = PLACED })
	w.elapse()
	eq(#w.warnings, 0, "warnings once found")
	local w2 = world()
	local found = false
	local watch = PlacedZones.watch(PLACED, w2.source(), function()
		found = true
	end)
	watch.stop()
	eq(#w2.callbacks, 0, "disconnected")
	w2.elapse()
	w2.tag({ player = true, zone = PLACED })
	eq(#w2.warnings, 0, "warnings after stop")
	eq(found, false, "found after stop")
end)

test("a placed zone with no playlist warns and isn't watched", function()
	local w = world()
	local watches = PlacedZones.start({ Lobby = { "a1" } }, PLACED_KIT, {
		source = function()
			return w.source()
		end,
		placed = function() end,
		house = function() end,
		warn = function(message)
			table.insert(w.warnings, message)
		end,
	})
	eq(watches[PLACED], nil, "a watch")
	eq(#w.warnings, 1, "warnings")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("placedzones: " .. #failed .. " failed")
end
