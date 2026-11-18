--!strict
-- Offline test that Eat.luau's foodWiring `loaded` table wires every module in EatFood.SHARED. The failure it catches:
-- EatFood.deps loads a SHARED module (Grill) that Eat does not put in `loaded`, which the stubbed loader of the other
-- tests never shows and a Play run does. Eat's source comes in as text. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/eat_wiring.luau \
--       studio/services/ServerScriptService/DalbitFood/Eat.luau
-- It prints one line per check; it exits with an error when a check fails.
local eatSrc = ...
assert(eatSrc ~= nil, "pass Eat.luau's source (see the header)")
local EatFood = require("../EatFood")

local missing = {} :: { string }
local count = 0
for key in EatFood.SHARED :: { [string]: string } do
	count += 1
	if not string.find(eatSrc, "[EatFood.SHARED." .. key .. "]", 1, true) then
		table.insert(missing, key)
	end
end
assert(count > 0, "EatFood.SHARED is empty")
assert(#missing == 0, "Eat's loaded table lacks EatFood.SHARED: " .. table.concat(missing, ", "))
print(("PASS eat_wiring: %d SHARED modules wired"):format(count))
