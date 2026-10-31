-- Offline check that the E3 transformation and E9 inverse are exact on the repo's client scripts. tests/run_patch.sh
-- prepends FILES and ARGS (the scripts' sources) and runs this under luau.
local BEGIN, FINISH = "-- ARRIVALLAG BEGIN (temporary)\n", "-- ARRIVALLAG END\n"
local PROLOGUE = BEGIN .. "local p = 1\n" .. FINISH
local EPILOGUE = "\n-- ARRIVALLAG TAIL\nif __AL then __AL.loaded(script) end\n"
local function esc(s)
	return (string.gsub(s, "%p", "%%%0"))
end
local ORIGINAL_RS, SUBSTITUTE = 'game:GetService("RunService")', "__ALRS"
local function patch(src)
	local body, count = string.gsub(src, esc(ORIGINAL_RS), SUBSTITUTE)
	return PROLOGUE .. body .. EPILOGUE, count
end
local function restore(src)
	local a, b = string.find(src, esc(BEGIN) .. ".-" .. esc(FINISH))
	local tail = string.find(src, EPILOGUE, 1, true)
	assert(a == 1 and tail, "markers")
	local body = string.sub(src, b + 1, tail - 1)
	return (string.gsub(body, "__ALRS", 'game:GetService("RunService")'))
end
local ok, bad = 0, 0
for _, i in ARGS do
	local src = FILES[i]
	local p = patch(src)
	if restore(p) == src then
		ok += 1
	else
		bad += 1
		print("MISMATCH", i)
	end
end
print("roundtrip ok", ok, "bad", bad)
