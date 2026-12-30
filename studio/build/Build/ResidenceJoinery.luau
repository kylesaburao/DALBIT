--!strict
-- Additional furnishings in construction space. Each setting belongs to
-- one area under the empty Joinery folder so it can be installed separately.
local Kit = require("../Kit")
local Promenade = require("./ResidencePromenade")
local Perimeter = require("./ResidencePerimeter")
local Suites = require("./ResidenceSuites")
local Entertaining = require("./ResidenceEntertaining")
local Amenities = require("./ResidenceAmenities")

local function build(parent: Instance)
	Promenade.build(Kit.folder(parent, "Promenade"))
	Perimeter.build(Kit.folder(parent, "Perimeter"))
	Suites.build(Kit.folder(parent, "Suites"))
	Entertaining.build(Kit.folder(parent, "Entertaining"))
	Amenities.build(Kit.folder(parent, "Amenities"))
end

return table.freeze({ build = build })
