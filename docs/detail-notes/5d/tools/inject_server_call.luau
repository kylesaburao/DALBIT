-- inject_server_call.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Server (Play). execute_luau's require gets its own copy of a module, so a call made from it never
-- reaches the copy the game's scripts use (Playlists.skip from execute_luau skips nothing). This makes a Script
-- ServerScriptService.__b3Call_<TAG> whose source requires MODULE and calls FUNCTION(ARGS...) (or runs BODY), in
-- the game's own VM, and writes the outcome on itself as attributes: Ok (bool), Error (string), N (the number of
-- results) and R1..Rn (each result as an attribute value, or its tostring), then Done = true.
-- MODE "call": makes the Script and waits up to WAIT s; if it is done, reads it, destroys it and returns the
--   outcome; else returns "pending" (read it with MODE "read" and the same TAG).
-- MODE "read": waits up to WAIT s for Done on __b3Call_<TAG>, returns the outcome and destroys the Script.
-- Examples: MODULE "ServerScriptService.DalbitSound.Playlists", FUNCTION "skip", ARGS { "Eclipse" } (then
--   "current" with { "Eclipse" } returns the playing key); BODY for anything else, e.g.
--   BODY = 'game.ReplicatedStorage.SkySync:SetAttribute("Cue", "Night") return game.ReplicatedStorage.SkySync:GetAttribute("HoldAt")'
-- Parameters (edit here):
local MODE = "call" -- "call" | "read"
local TAG = "1" -- names the Script, so two calls can be in flight
local MODULE = "ServerScriptService.DalbitSound.Playlists" -- a dotted path from a service
local FUNCTION = "current"
local ARGS = { "Eclipse" } -- strings, numbers, booleans
local BODY = nil -- a string of Luau: if set, it runs instead of MODULE/FUNCTION; its return values are the results
local WAIT = 3 -- seconds to wait for Done
-- --------------------------------------------------------------------------------------------------------------

local ServerScriptService = game:GetService("ServerScriptService")
local NAME = "__b3Call_" .. TAG

local function literal(v)
	local t = type(v)
	if t == "string" then
		return ("%q"):format(v)
	elseif t == "number" then
		return ("%.17g"):format(v)
	elseif t == "boolean" or t == "nil" then
		return tostring(v)
	end
	error("ARGS: only strings, numbers and booleans, not " .. t)
end

local function source()
	local body = BODY
	if not body then
		local parts = string.split(MODULE, ".")
		local path = ("game:GetService(%q)"):format(parts[1])
		for i = 2, #parts do
			path ..= (":WaitForChild(%q, 10)"):format(parts[i])
		end
		local args = {}
		for i = 1, #ARGS do
			table.insert(args, literal(ARGS[i]))
		end
		body = ("local m = require(%s); return m[%q](%s)"):format(path, FUNCTION, table.concat(args, ", "))
	end
	return ([[
local me = script
local function settable(v)
	local t = typeof(v)
	return t == "string" or t == "number" or t == "boolean" or t == "Vector3" or t == "Color3" or t == "CFrame"
		or t == "UDim2" or t == "Vector2" or t == "NumberRange" or t == "BrickColor"
end
local function show(v, depth)
	if type(v) == "table" and depth < 3 then
		local bits, n = {}, 0
		for k, x in v do
			n += 1
			if n > 40 then table.insert(bits, "..."); break end
			table.insert(bits, tostring(k) .. "=" .. show(x, depth + 1))
		end
		return "{" .. table.concat(bits, ",") .. "}"
	end
	return tostring(v)
end
local res = table.pack(pcall(function()
%s
end))
me:SetAttribute("Ok", res[1])
if not res[1] then
	me:SetAttribute("Error", tostring(res[2]))
	me:SetAttribute("N", 0)
else
	me:SetAttribute("N", res.n - 1)
	for i = 2, res.n do
		local v = res[i]
		me:SetAttribute("R" .. (i - 1), if settable(v) then v else show(v, 0))
	end
end
me:SetAttribute("Done", true)
]]):format(body)
end

local function waitDone(s)
	local t0 = os.clock()
	while not s:GetAttribute("Done") and os.clock() - t0 < WAIT do
		task.wait(0.1)
	end
	return s:GetAttribute("Done") == true
end

local function outcome(s)
	local bits = { NAME, "Ok=" .. tostring(s:GetAttribute("Ok")) }
	if s:GetAttribute("Error") then
		table.insert(bits, "Error=" .. tostring(s:GetAttribute("Error")))
	end
	for i = 1, s:GetAttribute("N") or 0 do
		table.insert(bits, ("R%d=%s"):format(i, tostring(s:GetAttribute("R" .. i))))
	end
	s:Destroy()
	return table.concat(bits, " ")
end

if MODE == "read" then
	local s = ServerScriptService:FindFirstChild(NAME)
	if not s then
		return "no " .. NAME
	end
	if not waitDone(s) then
		return NAME .. " still pending after " .. WAIT .. " s"
	end
	return outcome(s)
end

local old = ServerScriptService:FindFirstChild(NAME)
if old then
	old:Destroy()
end
local s = Instance.new("Script")
s.Name = NAME
-- Source is a PluginSecurity property: at execute_luau's capability the write may be refused (see README)
local wrote, why = pcall(function()
	s.Source = source()
end)
if not wrote then
	s:Destroy()
	return "Source not writable at this capability (" .. tostring(why) .. "): use the fallback caller in README"
end
s.Parent = ServerScriptService
if waitDone(s) then
	return outcome(s)
end
return NAME .. " pending after " .. WAIT .. " s: run again with MODE \"read\", TAG " .. ("%q"):format(TAG)
