--!strict
-- Generator-specific payload diagnostic, run at studio/club/tests/PreparedInspect.luau in luau_bundle's mirror.
-- Reports actual cold source load/freeze, immutable graph contents and exact Hammer hold redundancy; no planning.
local started = os.clock()
local Index = require("../client/PreparedData/Index")
local indexTime = os.clock() - started
local data = Index.get("hanmadang", "StadiumBigRoomHouseD")
assert(data ~= nil, "inspect_first: missing first payload")
print(
	string.format(
		"LOAD index=%.6f payload_and_freeze=%.6f total=%.6f",
		indexTime,
		os.clock() - started - indexTime,
		os.clock() - started
	)
)

local FIELDS = table.freeze({ "pan", "tilt", "reason", "fromPan", "fromTilt", "moveStart", "moveDuration" })
local seen: { [unknown]: boolean } = {}
local plans: { [unknown]: boolean } = {}
local counts: { [string]: number } = {
	tables = 0,
	numbers = 0,
	numberTextBytes = 0,
	stringKeys = 0,
	keyTextBytes = 0,
	strings = 0,
	stringValueBytes = 0,
	booleans = 0,
	holds = 0,
	plans = 0,
}
local palettes: { [string]: { [string]: boolean } } = {}
local occurrences: { [string]: number } = {}
local rows: { [string]: boolean } = {}
for _, field in FIELDS do
	palettes[field] = {}
	occurrences[field] = 0
end

local function scalar(value: unknown): string
	if type(value) == "number" then
		return string.format("%.17g", value)
	end
	return type(value) .. ":" .. tostring(value)
end

local function planStats(value: { [string | number]: unknown })
	for _, family in { "holdFan", "mechanicalMarch" } do
		local plan = value[family]
		if type(plan) ~= "table" or plans[plan] ~= nil then
			continue
		end
		local record = plan :: { [string]: unknown }
		if type(record.fixtures) ~= "table" then
			continue
		end
		plans[plan] = true
		counts.plans += 1
		local raw = plan :: { fixtures: { { { [string]: unknown } } } }
		for _, fixture in raw.fixtures do
			local encoded: { string } = {}
			for _, hold in fixture do
				counts.holds += 1
				for _, field in FIELDS do
					local valueOf = hold[field]
					local key = scalar(valueOf)
					palettes[field][key] = true
					if valueOf ~= nil then
						occurrences[field] += 1
					end
					table.insert(encoded, key)
				end
			end
			rows[table.concat(encoded, ";")] = true
		end
	end
end

local function scan(value: unknown)
	if type(value) == "number" then
		counts.numbers += 1
		counts.numberTextBytes += #string.format("%.17g", value)
	elseif type(value) == "boolean" then
		counts.booleans += 1
	elseif type(value) == "string" then
		counts.strings += 1
		counts.stringValueBytes += #value
	elseif type(value) == "table" then
		if seen[value] ~= nil then
			return
		end
		seen[value] = true
		local record = value :: { [string | number]: unknown }
		assert(table.isfrozen(record), "inspect_first: mutable saved table")
		counts.tables += 1
		planStats(record)
		for key, child in record do
			if type(key) == "string" then
				counts.stringKeys += 1
				counts.keyTextBytes += #key
			end
			scan(child)
		end
	else
		error("inspect_first: non-data " .. type(value))
	end
end

scan(data)
local function size(values: { [string]: boolean }): number
	local n = 0
	for _ in values do
		n += 1
	end
	return n
end
for key, value in counts do
	print("COUNT " .. key .. " " .. value)
end
print("HAMMER unique_fixture_rows " .. size(rows))
for _, field in FIELDS do
	print(
		"HAMMER "
			.. field
			.. " occurrences="
			.. occurrences[field]
			.. " unique_values_including_nil="
			.. size(palettes[field])
	)
end

seen, plans = {}, {}
for key in counts do
	counts[key] = 0
end
rows = {}
for _, field in FIELDS do
	palettes[field], occurrences[field] = {}, 0
end
local largest = require("../client/PreparedData/SharedFamilyCue0daeda873810f962")
scan(largest)
for key, value in counts do
	print("TOP_COUNT " .. key .. " " .. value)
end
print("TOP_HAMMER unique_fixture_rows " .. size(rows))
for _, field in FIELDS do
	print(
		"TOP_HAMMER "
			.. field
			.. " occurrences="
			.. occurrences[field]
			.. " unique_values_including_nil="
			.. size(palettes[field])
	)
end
