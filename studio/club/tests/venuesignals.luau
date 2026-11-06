--!strict
-- Offline tests of VenueSignals.level's grace (studio/club/VenueSignals.luau): the real module and ClubWarn behind a fake
-- ReplicatedStorage and a pumped task.delay. A level published within the grace warns nothing, a level never published warns
-- once, and a publish after the warning is still read. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuesignals.luau studio/club/VenueSignals.luau
-- The Luau command line can't give a required module globals (studio/npc/tests/kit.luau), so VenueSignals comes in as text
-- and loads here behind a fake environment.
local signalsSrc = ...
local ClubWarn = require("../client/ClubWarn")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local FOLDER, NAME, ATTRIBUTE, ID, LEVEL = "Folder", "Config", "Level_x", "x", "Night"

-- a signal whose Connect keeps the listener and whose fire calls every one
local function newSignal(): any
	local listeners = {}
	return {
		Connect = function(_: any, fn: any): any
			table.insert(listeners, fn)
			return {
				Disconnect = function() end,
			}
		end,
		fire = function(child: any)
			for _, fn in listeners do
				fn(child)
			end
		end,
	}
end

local function newInstance(name: string): any
	local attrs = {}
	local changed = newSignal()
	local inst: any = { Name = name, children = {}, ChildAdded = newSignal() }
	function inst.GetAttribute(_: any, key: string): any
		return attrs[key]
	end
	function inst.SetAttribute(_: any, key: string, value: any)
		attrs[key] = value
		changed.fire()
	end
	function inst.GetAttributeChangedSignal(_: any, _key: string): any
		return changed
	end
	function inst.FindFirstChild(_: any, child: string): any
		return inst.children[child]
	end
	function inst.add(child: any)
		inst.children[child.Name] = child
		inst.ChildAdded.fire(child)
	end
	return inst
end

local function harness(): any
	local h: any = { warnings = {}, delays = {}, rs = newInstance("ReplicatedStorage") }
	local env: any = {
		type = type,
		table = table,
		game = {
			GetService = function(): any
				return h.rs
			end,
		},
		task = {
			delay = function(seconds: number, fn: () -> ())
				table.insert(h.delays, { seconds = seconds, fn = fn })
			end,
		},
	}
	local chunk, err = loadstring(signalsSrc, "VenueSignals")
	assert(chunk ~= nil, tostring(err))
	setfenv(chunk, env)
	h.signals = chunk()
	h.level = h.signals.level({
		id = ID,
		folder = FOLDER,
		name = NAME,
		attribute = ATTRIBUTE,
		warn = ClubWarn.new("Test", function(message: string)
			table.insert(h.warnings, message)
		end),
		connections = {},
	})
	-- the sky's publish: the attribute set before the Configuration is parented, as SkyVenueCrowd does
	function h.publish()
		local folder = newInstance(FOLDER)
		local config = newInstance(NAME)
		config:SetAttribute(ATTRIBUTE, LEVEL)
		folder.add(config)
		h.rs.add(folder)
	end
	-- the grace passes
	function h.graceEnds()
		local d = table.remove(h.delays, 1)
		eq(d.seconds, h.signals.PUBLISH_GRACE, "the reader waits the grace")
		d.fn()
	end
	return h
end

test("a level published within the grace is read, with no warning, and tells its listeners", function()
	local h = harness()
	local heard = 0
	h.level.changed(function()
		heard += 1
	end)
	eq(h.level.read(), nil, "unset before the publish")
	eq(#h.warnings, 0, "no warning during the grace")
	h.publish()
	eq(heard, 1, "the listener hears it")
	eq(h.level.read(), LEVEL, "the level read")
	h.graceEnds()
	eq(h.level.read(), LEVEL, "the level still read")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("a level never published warns once when the grace ends, however often it is read", function()
	local h = harness()
	h.level.read()
	eq(#h.warnings, 0, "no warning during the grace")
	h.graceEnds()
	eq(#h.warnings, 1, "one warning as the grace ends, with no reader asking")
	h.level.read()
	h.level.read()
	eq(#h.warnings, 1, "still one: " .. table.concat(h.warnings, "; "))
end)

test("a level published after the warning is still read", function()
	local h = harness()
	h.graceEnds()
	h.publish()
	eq(h.level.read(), LEVEL, "the level read")
	eq(#h.warnings, 1, "the one warning")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
