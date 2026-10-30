-- Main-floor architecture detail (phase 5c3): wall panelling (I2), skirting and crowns (I3), door
-- hardware (I4), column cladding (I5), ceiling services (I6), thresholds (I9) and mullion detail (I10).
-- Every size comes from Kit.Detail, every finish from Kit.Finish, positions from Plan.
-- Mirror of studio/build/Build/Architecture.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Architecture = {}

-- The main floor's architecture detail into f.
function Architecture.main(f) end

return Architecture
