--!strict
-- Closed-panel WorkView pushes with real chip and profile rules, fake services and a deterministic encoder.
-- python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitWork/tests/workview.luau studio/build/Plan.luau kit studio/services/ServerScriptService/DalbitWork/WorkView.luau
local WorkKit = require("../../../ReplicatedStorage/DalbitWork/tests/WorkKit")
local WorkConfig = require("../../../ReplicatedStorage/DalbitWork/WorkConfig")
local WorkRules = require("../../../ReplicatedStorage/DalbitWork/WorkRules")
local WorkNames = require("../../../ReplicatedStorage/DalbitWork/WorkNames")
local WorkViewRules = require("../../../ReplicatedStorage/DalbitWork/WorkViewRules")
local WorkAccess = require("../WorkAccess")
local ProfileApi = require("../../DalbitProfile/ProfileApi")
local Runtime = require("../../DalbitProfile/ProfileApiRuntime")
local Roles = require("../../DalbitProfile/ProfileRoles")
local ProfileState = require("../../DalbitProfile/ProfileState")
local Rules = require("../../../ReplicatedStorage/DalbitProfile/ProfileRules")
local ProfileLocks = require("../../../ReplicatedStorage/DalbitProfile/ProfileLocks")
local Catalogue = require("../../../../build/Catalogue")
local planSrc, kitSrc, viewSrc = ...
local Kit, Plan = WorkKit.load(planSrc, kitSrc)
local W = WorkConfig.build(Kit, Plan)
local chips = WorkRules.chips(W, Kit.Npc.Staff)
local K = Kit.Profile
local R = Rules.new(K, Catalogue, {}, Kit.Store.VipPass, Kit.Store)
local roles = Roles.new({
	K = K,
	Rules = Rules,
	R = R,
	sessionOnly = false,
	roster = Runtime.rolesOf(Kit.Npc.Staff),
	now = os.clock,
	say = function(_: string, message: string)
		error(message)
	end,
	isStaff = function(player: any)
		return player.staff == true
	end,
})

local function encode(value: any): string
	if type(value) ~= "table" then
		return string.format("%q", tostring(value))
	end
	local entries = {}
	for k, v in value do
		table.insert(entries, encode(k) .. "=" .. encode(v))
	end
	table.sort(entries)
	return "{" .. table.concat(entries, ",") .. "}"
end

local players: { any } = {}
local seats: { [any]: any } = {}
local profiles: { [any]: ProfileState.State } = {}
local full, narrow, merges, visits, encodes, sends, warnings = 0, 0, 0, 0, 0, 0, 0
local encoded: { [string]: WorkViewRules.StateView } = {}
local services: any = {
	Players = {
		GetPlayers = function()
			return players
		end,
	},
	HttpService = {
		JSONEncode = function(_: any, view: any)
			encodes += 1
			local json = encode(view)
			encoded[json] = view
			return json
		end,
	},
	ReplicatedStorage = {
		DalbitShared = { SayOnce = {} },
		DalbitWork = {
			WorkRules = WorkRules,
			WorkViewRules = WorkViewRules,
		},
	},
}
local modules: { [string]: any } = {
	["./WorkAccess"] = WorkAccess,
	["./WorkState"] = {
		seatOf = function(_: any, p: any)
			return seats[p]
		end,
	},
	["./WorkHost"] = {},
	["./Jobs"] = {},
}
local chunk = assert(loadstring(viewSrc))
setfenv(chunk, {
	os = os,
	pcall = pcall,
	tostring = tostring,
	game = {
		GetService = function(_: any, name: string)
			return assert(services[name], name)
		end,
	},
	require = function(key: any)
		return if type(key) == "string" then assert(modules[key], key) else key
	end,
})
local WorkView = chunk()
local function unexpected(): never
	error("unexpected profile operation")
end
Runtime.new({
	api = ProfileApi,
	Rules = Rules,
	R = R,
	Catalogue = Catalogue,
	canGiftMoon = false,
	now = os.clock,
	usable = roles.usable,
	ranksOf = roles.ranksOf,
	grant = unexpected,
	changed = unexpected,
	say = unexpected,
	stateOf = function(p)
		return profiles[p]
	end,
	isStaff = function(p: any)
		return p.staff == true
	end,
	viewOf = function(_, s)
		merges += 1
		return (Rules.view(s.session, R))
	end,
})
local roleReads = 0
local access = WorkAccess.new({
	api = {
		read = function(p)
			full += 1
			return ProfileApi.read(p)
		end,
		workRead = function(p)
			roleReads += 1
			return ProfileApi.workRead(p)
		end,
	},
	kit = Kit,
	say = unexpected,
})
local count = 40
local active = 10
local listeners = 20
local dj = WorkNames.Role.Dj
local passKey = assert(ProfileLocks.new(K.RoleLocks).keyOf(dj))

local function checkListeners(history: number, pending: number)
	local expected: { boolean } = {}
	for i = 1, listeners do
		local read = assert(ProfileApi.read(players[i]))
		expected[i] = table.find(read.roles, dj) ~= nil
	end
	full, roleReads, merges = 0, 0, 0
	for i = 1, listeners do
		assert(access.mayRole(players[i], dj) == expected[i], "DJ eligibility differs from full read")
	end
	print("DJ history", history, "pending", pending, "full", full, "work", roleReads, "merges", merges)
	assert(full == 0 and roleReads == listeners and merges == pending, "DJ listener reads")
end
local nonLine = 0
for _, chip in chips do
	if chip.line ~= true then
		nonLine += 1
	end
end
for _, history in { 1, K.GrantMemory } do
	local book = WorkRules.new()
	for i = 1, count do
		local p: any = {
			Name = tostring(i),
			Parent = services.Players,
			GetAttribute = function(self: any, key: string)
				assert(key == Kit.Atmosphere.Staff.attribute, "expected staff attribute")
				return self.staff
			end,
		}
		players[i] = p
		seats[p] = { open = false, lineAt = 0 }
		local stored = Rules.fresh()
		for j = 1, history do
			stored.grants[j] = tostring(j)
		end
		local state = ProfileState.new(Rules.session(p.Name, stored, true))
		state.ready = true
		profiles[p] = state
	end
	local n = 0
	for _, chip in chips do
		if n == active then
			break
		end
		if chip.line ~= true then
			n += 1
			assert(WorkRules.clockIn(book, players[n], chip, chip.names[1], 0, { 0, 0, 0 }))
		end
	end
	assert(n == active, "enough roster chips")
	local shifts = book.shifts
	setmetatable(shifts, {
		__iter = function()
			return function(_: any, key: any)
				local k, v = next(shifts, key)
				if k ~= nil then
					visits += 1
				end
				return k, v
			end,
				nil,
				nil
		end,
	})
	local mutate = false
	local views = WorkView.new({
		state = { alive = true, W = W, book = book, chips = chips },
		access = access,
		workRead = function(p: any)
			narrow += 1
			if p.fail then
				error("failed build")
			end
			return ProfileApi.workRead(p)
		end,
		host = {
			view = function(p: any)
				if mutate and p == players[1] then
					shifts[players[2]] = nil
				end
			end,
		},
		jobs = {
			view = function()
				return nil
			end,
		},
		event = {
			FireClient = function(_: any, p: any, json: string)
				assert(seats[p].sent == json, "seat remembers sent payload")
				sends += 1
			end,
		},
		say = function(_: string, message: string)
			assert(string.find(message, "failed build", 1, true))
			warnings += 1
		end,
	})
	for pass, pending in { 0, 0, active } do
		for i = 1, pending do
			assert(Rules.record(profiles[players[i]].session, ProfileApi.Kind.Job, {}))
		end
		checkListeners(history, pending)
		local expected = if pass == 1 then count else 0
		full, narrow, merges, visits, encodes, sends = 0, 0, 0, 0, 0, 0
		views.pushAll()
		print(
			"history",
			history,
			"chips",
			#chips,
			"non-line",
			nonLine,
			"full",
			full,
			"work",
			narrow,
			"merges",
			merges,
			"visits",
			visits,
			"encodes",
			encodes,
			"sends",
			sends
		)
		assert(merges == pending and encodes == count and sends == expected, "build and send counts")
		assert(full == 0 and narrow == count and visits == count * active, "narrow reads and shift visits")
	end
	local first, second = players[1], players[2]
	local passes = assert(profiles[first].session.stored).passes
	passes[passKey] = true
	checkListeners(history, active)
	assert(access.mayRole(first, dj), "live DJ pass")
	passes[passKey] = nil
	assert(not access.mayRole(first, dj), "revoked DJ pass")
	seats[first].sent = nil
	views.push(first)
	assert(sends == 1, "Ready resend")
	first.staff = true
	full = 0
	local reads = roleReads
	assert(access.mayRole(first, dj) and roleReads == reads and full == 0, "live STAFF bypass")
	views.push(first)
	assert(sends == 2, "role change")
	seats[second].sent = nil
	first.fail = true
	warnings = 0
	views.pushAll()
	assert(warnings == 1 and sends == 3, "one failure does not skip the next player")
	first.fail = false
	mutate = true
	local before = seats[second].sent
	local taken = shifts[second].chip
	local function status(json: string): string
		for _, chip in encoded[json].chips do
			if chip.id == taken then
				return chip.state
			end
		end
		error("missing chip")
	end
	assert(status(before) == WorkNames.State.Full, "second player fills a single-name chip")
	views.pushAll()
	assert(
		status(seats[second].sent) == WorkNames.State.Open and encoded[seats[second].sent].shift == nil,
		"fresh book after host callback"
	)
end
print("PASS WorkView")
