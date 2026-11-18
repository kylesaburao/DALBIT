--!strict
-- A wrap card's picture (brief 74 items 6 and 8), a Fusion component: the folded lettuce wrap (FoodModels.lettuceLeaf with
-- opts.wrap, the model the table lays for a wrap) in a ViewportFrame at the menu cards' still three-quarter view
-- (Kit.Food.Menu.Card: Yaw, Pitch, FieldOfView, Fill; MenuCardLayout.distance and offset). A found classic shows the
-- wrap as built; a locked one the same model as a black silhouette (every part black and plain, its textures gone).
-- The model is built unparented, off the Building, and lives in the viewport only, cleaned with the scope.
--
--   WrapPicture.Picture(scope, props) -> ViewportFrame   cleaned with scope; the card (HudCard) places it
--       props.seed    the model's seed (FoodModels' opts.seed: the card's number, so no two wraps fold alike)
--       props.found   whether the classic is found (false: the silhouette)
--       props.aspect  the picture's width over its height, for the camera's distance
-- Values: Kit.Food.Menu.Card (Yaw, Pitch, FieldOfView, Fill).
-- ModuleScript at ReplicatedStorage.DalbitFood.WrapPicture. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/WrapPicture.luau.
local Fusion = require("../Packages/Fusion")
local FoodModels = require("./FoodModels")
local HudProps = require("../DalbitPlayer/HudProps")
local Kit = require("../DalbitShared/Kit")
local MenuCardLayout = require("./MenuCardLayout")

type Scope = HudProps.Scope

export type Props = { seed: number, found: boolean, aspect: number }

local Children = Fusion.Children
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Picture = "Picture", Camera = "Camera", Holder = "Holder" })
local BLACK = Color3.new(0, 0, 0)
-- the plan point the wrap is built at: the origin (nothing else is built there; the model is moved into the viewport)
local ORIGIN = 0

-- every part black and plain, its surface looks gone
local function silhouette(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = BLACK
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0
			if part:IsA("MeshPart") then
				part.TextureID = ""
			end
		elseif part:IsA("SurfaceAppearance") or part:IsA("Decal") or part:IsA("Texture") then
			part:Destroy()
		end
	end
end

local function Picture(scope: Scope, props: Props): ViewportFrame
	local C = Kit.Food.Menu.Card
	local holder = Instance.new("Folder")
	holder.Name = NAME.Holder
	local model = FoodModels.lettuceLeaf(holder, ORIGIN, ORIGIN, ORIGIN, 0, { seed = props.seed, wrap = true }).model
	if not props.found then
		silhouette(model)
	end
	local box, size = model:GetBoundingBox()
	local distance = MenuCardLayout.distance(size.X, size.Y, size.Z, props.aspect, C)
	local x, y, z = MenuCardLayout.offset(distance, C.Yaw, C)
	local centre = CFrame.new(box.Position) * model:GetPivot().Rotation
	local camera = scope:New("Camera")({
		Name = NAME.Camera,
		FieldOfView = C.FieldOfView,
		CFrame = CFrame.lookAt(centre * Vector3.new(x, y, z), centre.Position),
	}) :: Camera
	model.Parent = nil
	table.insert(scope, holder)
	return scope:New("ViewportFrame")({
		Name = NAME.Picture,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CurrentCamera = camera,
		[Children] = { camera, model },
	}) :: ViewportFrame
end

return table.freeze({ Picture = Picture })
