--!strict
-- Edit only. Dress the residence edges under the existing GUST glass
-- in construction space. The caller supplies the empty Facade folder.
local N = require("./ResidenceNative")
local Shell = require("./ResidenceShell")
local Plan = require("./ResidenceFacadePlan")
local Kit, SCALE = N.Kit, N.MetresPerStud
local TOWER = Kit.SeoulTowers.Finish
local FINISH = table.freeze({
	[Plan.name.hood] = N.P.Hood,
	[Plan.name.band] = TOWER.TowerSteel,
	[Plan.name.fin] = TOWER.TowerSteel,
	[Plan.name.lip] = TOWER.TowerAccentMetalGust,
})

local function build(parent: Instance)
	local model, flush = Kit.chunk("CurtainWall")
	local depth = Kit.Detail.BRASS_LINE_D * SCALE
	for _, course in Plan.make(Shell.views(), Kit.Residence, Shell.jamb, depth) do
		local path = {}
		for _, p in course.path do
			local x, y = N.xyz(p[1], p[2], 0)
			table.insert(path, { x, y })
		end
		local _, _, bottom = N.xyz(0, 0, course.bottom)
		local _, _, top = N.xyz(0, 0, course.top)
		local section = { across = course.depth / SCALE, z0 = bottom, z1 = top }
		Kit.run(model, course.name, path, section, FINISH[course.name], { closed = course.closed, decor = true })
	end
	Kit.structural(flush(parent))
end

return table.freeze({ build = build })
