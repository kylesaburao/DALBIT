--!strict
-- Edit-only finishes and court settings. Build into the empty Detail folder
-- in construction space. For direct additions call Build.onFrame on that
-- folder alone. A full Residence build places it with the rest of the root.
local Kit = require("../Kit")
local Floors = require("./ResidenceFloors")
local Walls = require("./ResidenceWalls")
local Ceilings = require("./ResidenceCeilings")
local Gallery = require("./ResidenceGallery")
local Courts = require("./ResidenceCourts")
local Utility = require("./ResidenceUtility")
local Lights = require("./ResidenceLights")

local function build(parent: Instance)
	Floors.build(Kit.folder(parent, "Floors"))
	Walls.build(Kit.folder(parent, "Walls"))
	Ceilings.build(Kit.folder(parent, "Ceilings"))
	Gallery.build(Kit.folder(parent, "Gallery"))
	Courts.build(Kit.folder(parent, "Courts"))
	Utility.build(Kit.folder(parent, "Services"))
	Lights.build(Kit.folder(parent, "Lighting"))
end

return table.freeze({ build = build })
