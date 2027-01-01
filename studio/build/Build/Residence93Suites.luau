--!strict
-- Fit the five suites in construction space. The architectural package
-- owns room shells, privacy returns, the stair, landings and door pockets.
local N = require("./ResidenceNative")
local West = require("./Residence93SuitesWest")
local Primary = require("./Residence93SuitesPrimary")
local function build(parent: Instance)
	local m = N.model(parent, "Suites")
	West.build(m)
	Primary.build(m)
end
return table.freeze({ build = build })
