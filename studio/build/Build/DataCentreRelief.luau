--!strict
-- Edit-only, in the housing's local GUST frame. The deck top at z supports
-- the relief. Union each finish per window before the furniture moves.
local N = require("./DataCentreNative")
local K = require("./DataCentreKitRelief")
local Union = require("./DataCentreUnion")
local P = N.P
local Relief = { View = K.View }

function Relief.build(parent: Model, view: string, width: number, depth: number, z: number, u: number, v: number)
	local folder = Instance.new("Folder")
	local function batch(name: string, blocks: { K.Block }, finish: N.Finish, color: Color3?)
		local parts: { BasePart } = {}
		local options = { decor = true, CastShadow = false, color = color }
		for _, b in blocks do
			local part = N.boxAt(folder, name, b.x, b.y, z + b.z, b.w, b.d, b.h, b.yaw, finish, options)
			part.CanQuery = false
			table.insert(parts, part)
		end
		Union.join(parts).Parent = parent
	end
	for _, panel in K.panels(view, width, depth, u, v, N.Kit.DataCentre.LocalApron) do
		batch("RackRows", panel.rows, P.Stainless)
		batch("Landmarks", panel.landmarks, P.Brass)
		batch("Trace", panel.traces, P.Glow, N.Kit.Display.Led)
		batch("Keyline", panel.border, P.Fin)
		if panel.pin ~= nil then
			batch("Position", { panel.pin }, P.Glow, P.Brass[2])
		end
	end
	folder:Destroy()
end

return table.freeze(Relief)
