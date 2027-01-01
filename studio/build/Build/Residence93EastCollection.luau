--!strict
-- Existing gallery prints are remounted on the new room faces. The same
-- marked paper and palette feed each relief. Library bays share shelf pitch
-- with the ordinary oak shelving, down to the plinth and head boards.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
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
				A.edge(t, "Volume", 0.029, dx, (d - depth) / 2, step - 0.006, depth, z, top, shade, D)
				if k % 3 == 1 then
					A.face(
						t,
						"TitleBand",
						0.0115,
						dx,
						(d + 0.008) / 2,
						step - 0.008,
						0.008,
						top - 0.072,
						top - 0.049,
						P.Brass,
						D
					)
				end
			end
		end
	end
end

function Collection.jar(parent: Instance, u: number, v: number, z: number, r: number, finish: N.Finish)
	local m = N.model(parent, "MoonJar")
	-- Turn a single round body, neck and foot. Bore the mouth through
	-- the shoulder into the inner sphere before adding the rolled lip.
	local mould = Instance.new("Model")
	local scale = N.MetresPerStud
	local function spindle(y: number, width: number, h: number)
		return Form.place(mould, "Clay", CFrame.new(0, y / scale, 0), width, width, h, width / 2, finish, D)
	end
	local function orb(radius: number)
		local ball = spindle(0.93, 2 * radius, 2 * radius)
		assert(ball:IsA("Part"))
		ball.Shape = Enum.PartType.Ball
		ball.CFrame = CFrame.new(0, 0.93 / scale, 0)
		return ball
	end
	local jar = Form.combine(
		m,
		"Porcelain",
		{ orb(0.93), spindle(1.866, 0.752, 0.212), spindle(0.088, 1.028, 0.176) },
		{ orb(0.833), spindle(1.79, 0.612, 0.6) },
		finish,
		D
	)
	jar.Size = jar.Size * r
	jar.CFrame = N.cf(u, v, z, 0) * CFrame.new(0, 0.986 * r / scale, 0)
	Form.rim(m, "Mouth", u, v, 0.798 * r, 0.798 * r, z + 1.972 * r, z + 2 * r, 0, 0.399 * r, 0.093 * r, finish)
	mould:Destroy()
end
return table.freeze(Collection)
