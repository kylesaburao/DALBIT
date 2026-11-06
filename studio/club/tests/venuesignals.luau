--!strict
-- Offline tests of VenueSignals.level's grace (studio/club/VenueSignals.luau): the real module and ClubWarn behind a fake
-- ReplicatedStorage and a pumped task.delay. A level published within the grace warns nothing, a level never published warns
-- once, and a publish after the warning is still read. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/venuesignals.luau studio/club/VenueSignals.luau
-- It also covers the event folder and its signal (stateFolder, bindable): made once when missing, found when there.
-- The Luau command line can't give a required module globals (studio/npc/tests/kit.luau), so VenueSignals comes in as text
-- and loads here behind a fake environment.
local signalsSrc = ...
local ClubLifeNames = require("../ClubLifeNames")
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
		require = function(): any
			return ClubLifeNames
		end,
		Instance = {
			new = function(class: string): any
				local made = newInstance(class)
				local parent: any = nil
				function made.IsA(_: any, name: string): boolean
					return name == class
				end
				return setmetatable(made, {
					__newindex = function(t: any, k: string, v: any)
						if k == "Parent" then
							parent = v
							v.add(t)
						else
							rawset(t, k, v)
						end
					end,
					__index = function(_: any, k: string): any
						return if k == "Parent" then parent else nil
					end,
				})
			end,
		},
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

local EVENT = { folder = "Show", event = "Event", count = "Count" }

-- a mirror onto a target, before the sky has published
local function mirrored(): (any, any)
	local h = harness()
	h.delays = {}
	local target = newInstance("Target")
	h.signals.mirror({
		id = ID,
		folder = FOLDER,
		name = NAME,
		attribute = ATTRIBUTE,
		target = target,
		targetAttribute = EVENT.event,
		warn = ClubWarn.new("Test", function(message: string)
			table.insert(h.warnings, message)
		end),
		connections = {},
	})
	return h, target
end

test("mirror follows the attribute once the Configuration appears, and on each change", function()
	local h, target = mirrored()
	eq(target:GetAttribute(EVENT.event), nil, "nothing written before the publish")
	local folder = newInstance(FOLDER)
	local config = newInstance(NAME)
	config:SetAttribute(ATTRIBUTE, true)
	folder.add(config)
	h.rs.add(folder)
	eq(target:GetAttribute(EVENT.event), true, "on as it appears")
	config:SetAttribute(ATTRIBUTE, false)
	eq(target:GetAttribute(EVENT.event), false, "off")
	config:SetAttribute(ATTRIBUTE, true)
	eq(target:GetAttribute(EVENT.event), true, "on")
	h.delays[1].fn()
	eq(#h.warnings, 0, "no warning once published")
end)

test("mirror says a Configuration still absent after the grace once", function()
	local h = mirrored()
	eq(h.delays[1].seconds, h.signals.PUBLISH_GRACE, "it waits the grace")
	h.delays[1].fn()
	eq(#h.warnings, 1, "one warning")
end)

test("stateFolder makes the folder once, its attributes set when unset; bindable makes its signal once", function()
	local h = harness()
	local folder = h.signals.stateFolder(h.rs, EVENT)
	eq(folder.Name, EVENT.folder, "its name")
	eq(h.rs.children[EVENT.folder], folder, "under the storage")
	eq(folder:GetAttribute(EVENT.event), false, "the event off")
	eq(folder:GetAttribute(EVENT.count), 0, "the count")
	folder:SetAttribute(EVENT.event, true)
	eq(h.signals.stateFolder(h.rs, EVENT), folder, "found again")
	eq(folder:GetAttribute(EVENT.event), true, "its value kept")
	local signal = h.signals.bindable(folder, "Drop")
	eq(signal.Name, "Drop", "the signal's name")
	eq(folder.children.Drop, signal, "in the folder")
	eq(h.signals.bindable(folder, "Drop"), signal, "found again")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
