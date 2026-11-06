--!strict
-- Offline tests of ClubLifeDeps.sourceFor's cue reads (studio/club/ClubLifeDeps.luau): the real module behind fake services,
-- its ClubBeat a fake that hands back the cue reader. A venue with no config reads no cues and warns nothing; a named
-- Configuration absent warns; a published map is parsed. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/clublifedeps.luau studio/club/ClubLifeDeps.luau
-- The Luau command line can't give a required module globals (studio/npc/tests/kit.luau), so ClubLifeDeps comes in as text
-- and loads here behind a fake environment.
local depsSrc = ...
local ClubLifeNames = require("../ClubLifeNames")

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

local CONFIG, PREFIX, TRACK, MAP = "Config", "Map_", "track", "a map"
local PARSED = table.freeze({})

local function harness(): any
	local h: any = { warnings = {}, parsed = {}, looked = 0, children = {} }
	local function instance(name: string): any
		return {
			name = name,
			WaitForChild = function(_: any, child: string): any
				return instance(child)
			end,
		}
	end
	local rs = instance("ReplicatedStorage")
	function rs.FindFirstChild(_: any, child: string): any
		h.looked += 1
		return h.children[child]
	end
	local clubBeat = {
		parseCues = function(map: string?): (any, { string })
			table.insert(h.parsed, map)
			return PARSED, { "bad" }
		end,
		new = function(o: any): any
			return { cuesOf = o.cuesOf }
		end,
	}
	local env: any = {
		type = type,
		table = table,
		tostring = tostring,
		game = {
			GetService = function(_: any, service: string): any
				return if service == "ReplicatedStorage" then rs else instance(service)
			end,
		},
		warn = function(message: string)
			table.insert(h.warnings, message)
		end,
		require = function(m: any): any
			if m == "./ClubLifeNames" then
				return ClubLifeNames
			end
			if type(m) == "table" and m.name == ClubLifeNames.Module.ClubBeat then
				return clubBeat
			end
			return {}
		end,
	}
	local chunk, err = loadstring(depsSrc, "ClubLifeDeps")
	assert(chunk ~= nil, tostring(err))
	setfenv(chunk, env)
	local deps = chunk()
	function h.cuesOf(config: string?, warner: any): (key: string) -> any
		return deps.sourceFor({
			name = "venue",
			tracks = {},
			tempo = {},
			beatsPerBar = 4,
			energyStep = 1,
			maxLate = 1,
			config = config,
			cueMapAttribute = PREFIX,
			warn = warner,
		}).cuesOf
	end
	return h
end

test("a venue with no config reads no cues and warns nothing", function()
	local h = harness()
	eq(h.cuesOf(nil)(TRACK), nil, "no cues")
	eq(h.looked, 0, "no Configuration looked for")
	eq(#h.warnings, 0, "no warning: " .. table.concat(h.warnings, "; "))
end)

test("a venue whose named Configuration is absent warns, naming the venue and the track", function()
	local h = harness()
	eq(h.cuesOf(CONFIG)(TRACK), nil, "no cues")
	eq(#h.warnings, 1, "one warning")
	eq(
		string.find(h.warnings[1], "ClubLifeDeps: venue", 1, true) ~= nil,
		true,
		"the module and venue: " .. h.warnings[1]
	)
	eq(string.find(h.warnings[1], TRACK, 1, true) ~= nil, true, "the track: " .. h.warnings[1])
end)

test("a venue with its own warner says the absent Configuration through it, for every track", function()
	local h = harness()
	local said: { any } = {}
	local cuesOf = h.cuesOf(CONFIG, function(reason: string, detail: string?)
		table.insert(said, { reason = reason, detail = detail })
	end)
	eq(cuesOf(TRACK), nil, "no cues")
	eq(cuesOf(TRACK .. "2"), nil, "no cues for the next track")
	eq(#h.warnings, 0, "no warning of its own")
	eq(#said, 2, "through the warner, which says one reason and detail once")
	eq(said[1].reason, said[2].reason, "one reason")
	eq(said[1].detail, CONFIG, "its detail the Configuration")
	eq(said[2].detail, CONFIG, "whichever the track")
end)

test("a venue's published map is parsed, and its unreadable entries warned", function()
	local h = harness()
	h.children[CONFIG] = {
		GetAttribute = function(_: any, key: string): any
			return if key == PREFIX .. TRACK then MAP else nil
		end,
	}
	eq(h.cuesOf(CONFIG)(TRACK), PARSED, "the parsed cues")
	eq(h.parsed[1], MAP, "its map")
	eq(#h.warnings, 1, "the bad entry warned")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
