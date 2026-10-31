-- datamodel Edit. Gives every client script the arrival-lag stand-ins (task, Instance, RunService) and records its
-- original checksum. Idempotent: a script already marked is skipped. Undone exactly by E9_restore.luau.
-- Parameters:
local SKIP = {} -- script names to leave alone, e.g. { PhotoCamera = true }
-- Each patched script gets, at its very top, the block below (the markers delimit it), the text
-- game:GetService("RunService") replaced by __ALRS, and at its very end the call __AL.loaded(script).
local BEGIN, FINISH = "-- ARRIVALLAG BEGIN (temporary)\n", "-- ARRIVALLAG END\n"
local PROLOGUE = BEGIN
	.. 'local __AL = (function() local ok, m = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("__ArrivalLag", 10)) end) return ok and type(m) == "table" and m or nil end)()\n'
	.. 'local task, Instance, __ALRS = task, Instance, game:GetService("RunService")\n'
	.. "if __AL then task, Instance, __ALRS = __AL.env(script) end\n"
	.. FINISH
local EPILOGUE = "\n-- ARRIVALLAG TAIL\nif __AL then __AL.loaded(script) end\n"
local ORIGINAL_RS = 'game:GetService("RunService")'
local SUBSTITUTE = "__ALRS"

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
local sums = {}
local ok0, prev = pcall(function()
	return HttpService:JSONDecode(RS:GetAttribute("__ArrivalLagSums") or "{}")
end)
if ok0 and type(prev) == "table" then
	sums = prev
end
local patched, skipped, subs = {}, {}, 0
local roots = { workspace, RS, game.StarterPlayer, game.StarterGui, game.SoundService }
local list = {}
for _, root in roots do
	for _, d in root:GetDescendants() do
		if (d:IsA("LocalScript") or (d:IsA("Script") and d.RunContext == Enum.RunContext.Client))
			and not string.find(d.Name, "^__ArrivalLag") then
			table.insert(list, d)
		end
	end
end
for i, d in list do
	local src = d.Source
	if SKIP[d.Name] or string.find(src, "ARRIVALLAG BEGIN", 1, true) then
		table.insert(skipped, d:GetFullName())
	else
		sums[d:GetFullName()] = sum(src)
		local body, count = string.gsub(src, esc(ORIGINAL_RS), SUBSTITUTE)
		d.Source = PROLOGUE .. body .. EPILOGUE
		subs += count
		table.insert(patched, d:GetFullName())
	end
	if i % 10 == 0 then
		task.wait()
	end
end
RS:SetAttribute("__ArrivalLagSums", HttpService:JSONEncode(sums))
return ("patched %d scripts (%d RunService substitutions), skipped %d\n%s"):format(#patched, subs, #skipped, table.concat(patched, "\n"))
