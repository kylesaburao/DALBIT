--!strict
-- Existing gallery prints are remounted on the new room faces. The same
-- marked paper and palette feed each relief. Library bays share shelf pitch
-- with the ordinary oak shelving, down to the plinth and head boards.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Gallery = require("./ResidenceGalleryPlan")
local GalleryBuilder = require("./ResidenceGallery")
local A = require("./Residence93EastDetails")
local R = require("./Residence93")
local P = N.P
local B, D = A.board, A.trim
local Collection = {}

function Collection.hang(parent: Instance, room: string, name: string, u: number, v: number, yaw: number, z: number)
	local chosen: Gallery.Bay? = nil
	for _, bay in Gallery.bays do
		if bay.name == name then
			chosen = table.clone(bay)
		end
	end
	local bay = assert(chosen, "East collection: unknown edition " .. name)
	bay.u, bay.v, bay.yaw, bay.centre = u, v, yaw + 180, z
	bay.span = bay.width + 2 * B
	local printModel = GalleryBuilder.single(parent, bay)
	if bay.medium == "moon" then
		require("./Residence93Relief").remount(printModel)
	end
	for _, light in printModel:GetDescendants() do
		if light:IsA("Light") then
			R.light(light, room)
			local lens = light.Parent
			if lens and lens:IsA("BasePart") then
				R.glow(lens, room)
			end
		end
	end
end
local SPINES = table.freeze({ P.Oak, P.Lacquer, P.Walnut, P.TealVelvet, P.OatmealLinen, P.CognacLeather, P.Ceramic })
function Collection.books(parent: Instance, u: number, v: number, yaw: number, w: number, d: number, h: number)
	local m = F.shelf(parent, u, v, yaw, w, d, h, P.Walnut)
	local t = A.at(m, u, v, yaw)
	local bays, rows, bay, rise = F.shelfLayout(w, h)
	local books = math.max(1, math.round((bay - B) / 0.118))
	local step = (bay - B) / books
	for i = 1, bays do
		local x = (i - (bays + 1) / 2) * bay
		for j = 1, rows do
			local z = (j - 1) * rise + B
			for k = 1, books do
				local dx = x + (k - (books + 1) / 2) * step
				local top = z + (rise - B) * (0.69 + ((k * k + j * 3 + i) % 5) * 0.065)
				local shade = SPINES[1 + (i + j * 3 + k + math.floor(k / 3)) % #SPINES]
				local depth = math.min(d - B, 0.27 + k % 3 * 0.025)
				t.panel("Volume", dx, (d - depth) / 2, step - 0.006, depth, z, top, shade, D)
				if k % 3 == 1 then
					t.panel("TitleBand", dx, (d + 0.008) / 2, step - 0.008, 0.008, top - 0.072, top - 0.049, P.Brass, D)
				end
			end
		end
	end
end

function Collection.jar(parent: Instance, u: number, v: number, z: number, r: number, finish: N.Finish)
	local m = N.model(parent, "MoonJar")
	local profile = { 0.58, 0.72, 0.86, 0.94, 0.98, 1, 1, 0.975, 0.91, 0.82, 0.69, 0.5, 0.37, 0.39 }
	local step = r * 2 / #profile
	for i, radius in profile do
		N.cylinder(m, "Porcelain", u, v, z + step * (i - 1), z + step * i, r * radius, finish, D)
	end
	N.cylinder(m, "Mouth", u, v, z + r * 2, z + r * 2 + 0.008, r * 0.3, P.Charcoal, D)
end
return table.freeze(Collection)
