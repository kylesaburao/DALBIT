-- datamodel Edit, Play stopped. Removes the arrival-lag block, tail and substitution from every patched script, compares
-- each with its recorded checksum, and removes the library, the probe scripts, the server log and the checksum record.
local BEGIN, FINISH = "-- ARRIVALLAG BEGIN (temporary)\n", "-- ARRIVALLAG END\n"
local EPILOGUE = "\n-- ARRIVALLAG TAIL\nif __AL then __AL.loaded(script) end\n"
local function esc(s)
	return (string.gsub(s, "%p", "%%%0"))
end
local function sum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 1000000007
	end
	return #s .. ":" .. h
end
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local sums = HttpService:JSONDecode(RS:GetAttribute("__ArrivalLagSums") or "{}")
local roots = { workspace, RS, game.StarterPlayer, game.StarterGui, game.SoundService }
local restored, bad = 0, {}
local n = 0
for _, root in roots do
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") and string.find(d.Source, "ARRIVALLAG BEGIN", 1, true) then
			local src = d.Source
			local a, b = string.find(src, esc(BEGIN) .. ".-" .. esc(FINISH))
			local tail = string.find(src, EPILOGUE, 1, true)
			if a == 1 and tail then
				local body = string.sub(src, b + 1, tail - 1)
				body = string.gsub(body, "__ALRS", 'game:GetService("RunService")')
				d.Source = body
				restored += 1
				local want = sums[d:GetFullName()]
				if want ~= sum(d.Source) then
					table.insert(bad, ("%s: checksum %s, wanted %s"):format(d:GetFullName(), sum(d.Source), tostring(want)))
				end
			else
				table.insert(bad, d:GetFullName() .. ": markers not found as installed")
			end
			n += 1
			if n % 10 == 0 then
				task.wait()
			end
		end
	end
end
local function clear(parent, name)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
clear(RS, "__ArrivalLag")
clear(RS, "__ArrivalLagClient")
clear(RS, "__ArrivalLagCtl")
clear(game.ServerScriptService, "__ArrivalLagServer")
clear(game.ServerStorage, "__ArrivalLagServer")
RS:SetAttribute("__ArrivalLagSums", nil)
return ("restored %d scripts; %s"):format(restored, if #bad == 0 then "every checksum matches" else "PROBLEMS:\n" .. table.concat(bad, "\n"))
