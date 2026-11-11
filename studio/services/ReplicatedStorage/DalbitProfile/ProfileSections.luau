--!strict
-- ProfileSections: the profile's `sections`, saved sub-tables another system keeps in the profile (ProfileApi.section and
-- setSection): { [section name]: JSON-safe table }. Pure Luau with no Roblox API.
-- A JSON-safe value is a string, a boolean, a finite number, or a table whose keys are all strings or are exactly 1..n,
-- holding JSON-safe values, nested at most MAX_DEPTH deep (a section is a small table; the cap also stops a cycle).
--
--   ProfileSections.safe(value) -> boolean              whether value is JSON-safe
--   ProfileSections.copy(value) -> any                  a deep copy
--   ProfileSections.equal(a, b) -> boolean              whether two JSON-safe values hold the same things
--   ProfileSections.decode(raw) -> { [string]: any }    the sections in a stored value: each a JSON-safe table under a
--                                                       string name; anything else is dropped
-- Owner: ProfileRules (ProfileStoreFields reads and merges the field). Offline test: tests/profile_sections.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileSections. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau.
local ProfileSections = {}

local MAX_DEPTH = 8

local function isArray(t: { [any]: any }): boolean
	local n = 0
	for k in t do
		if type(k) ~= "number" or k ~= math.floor(k) or k < 1 then
			return false
		end
		n += 1
	end
	return n == #t
end

local function isMap(t: { [any]: any }): boolean
	for k in t do
		if type(k) ~= "string" then
			return false
		end
	end
	return true
end

local function safeAt(value: any, depth: number): boolean
	local kind = type(value)
	if kind == "string" or kind == "boolean" then
		return true
	elseif kind == "number" then
		return value == value and value ~= math.huge and value ~= -math.huge
	elseif kind ~= "table" or depth > MAX_DEPTH then
		return false
	end
	if not (isMap(value) or isArray(value)) then
		return false
	end
	for _, x in value do
		if not safeAt(x, depth + 1) then
			return false
		end
	end
	return true
end

function ProfileSections.safe(value: any): boolean
	return safeAt(value, 1)
end

function ProfileSections.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, x in value do
		out[k] = ProfileSections.copy(x)
	end
	return out
end

function ProfileSections.equal(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, x in a do
		if not ProfileSections.equal(x, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function ProfileSections.decode(raw: any): { [string]: any }
	local out: { [string]: any } = {}
	if type(raw) == "table" then
		for name, data in raw do
			if type(name) == "string" and type(data) == "table" and ProfileSections.safe(data) then
				out[name] = ProfileSections.copy(data)
			end
		end
	end
	return out
end

return table.freeze(ProfileSections)
