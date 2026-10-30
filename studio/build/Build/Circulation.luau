-- Restrooms, lift lobbies and the stair (phase 5c3): the restroom pair on each floor, the lobby pieces
-- (J2) and the stair's detail (J3).
-- Every size comes from Kit.Detail, every finish from Kit.Finish, positions from Plan.
-- Mirror of studio/build/Build/Circulation.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, P, D, F = Kit.Plan, Kit.Palette, Kit.Detail, Kit.Finish

local Circulation = {}

-- The restroom pair on `level` ("main" or "lower") into f.
function Circulation.restrooms(f, level) end

-- The lift lobby's pieces on `level` into f.
function Circulation.lobby(f, level) end

-- The stair's detail (J3) into f.
function Circulation.stair(f) end

return Circulation
