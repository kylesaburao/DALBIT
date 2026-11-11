--!strict
-- WorkPropsParts: one shared work prop built from its WorkPropsRules.Prop (brief 61 item 88, mech-design.md sections 2
-- and 3), Roblox glue. Each prop is a Model named by its key; every part is anchored with CanCollide, CanTouch and
-- CanQuery off, except its pick box (the contract's: Transparency 1, CanQuery on, each side at least
-- WorkGearConfig.Aim.PickBox, attributes WorkGearNames.Attr.TargetKind and TargetId). ModuleScript at
-- ServerScriptService.DalbitWork.WorkPropsParts.
--
--   WorkPropsParts.new(ctx) -> Parts   ctx: { Kit, cues (WorkPropsCues), food(dish) -> Model? (the dish's MENU model at
--                                      the origin, MenuCardFood's), cut(dish) -> string (its Kit.Food.Models.Cuts key),
--                                      say }
--   parts.build(prop, now) -> Model    the prop's model, unparented:
--       Slip, PassTicket  a paper slip facing prop.facing with its rows (the dish, the table) in the label type
--       Clip              a clipboard over the station: the dish, then each step with its tool, the current one lit in the
--                         work tone (Kit.Food.Hand.GlowColor), the done ones struck through, the rest dim
--       Dish              by prop.stage: Slab and Raw a raw slab of the dish's cut, Griddle that slab browning (its sizzle
--                         looping), Vessel an empty vessel, Hold the dish under a lid with THE LINE's cues, Dish the MENU
--                         model; a dish with no MENU model stands as the empty vessel (warned once per dish)
--       Plate             the dish's MENU model on the pass
--       Bell              a brass counter bell
--       Tray              the walnut tray (FoodModels.tray), lit from over it while called (Kit.Light.HeatLamp, brighter)
--       Rack, Table       the pick box, with the tray on a rack that holds one
--   parts.tick(model, prop, now)       FLIP's piece browned and its sizzle sharpened (a Griddle dish); nothing for the rest
-- Types: Ctx, Parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local FoodModels = require(ReplicatedStorage.DalbitFood.FoodModels)
local WorkGearConfig = require(ReplicatedStorage.DalbitWork.WorkGearConfig)
local WorkGearNames = require(ReplicatedStorage.DalbitWork.WorkGearNames)
local WorkPropsConfig = require(ReplicatedStorage.DalbitWork.WorkPropsConfig)
local WorkPropsRules = require(ReplicatedStorage.DalbitWork.WorkPropsRules)
local WorkPropsCues = require("./WorkPropsCues")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type Prop = WorkPropsRules.Prop
type FinishEntry = { Enum.Material | Color3 }
type Row = { text: string, color: Color3?, dim: boolean?, rich: boolean? }

export type Ctx = {
	Kit: KitT,
	cues: WorkPropsCues.Cues,
	food: (dish: string?) -> Model?,
	cut: (dish: string?) -> string,
	say: (reason: string, message: string) -> (),
}
export type Parts = {
	build: (prop: Prop, now: number) -> Model,
	tick: (model: Model, prop: Prop, now: number) -> (),
}

local C, N, Kind, Stage = WorkPropsConfig, WorkPropsConfig.Names, WorkPropsConfig.Kind, WorkPropsConfig.Stage
local HALF = 0.5
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis (its X) turned up
local STRIKE = "<s>%s</s>" -- RichText's strike-through

local WorkPropsParts = {}

local function vec(v: { number }): Vector3
	return Vector3.new(v[1], v[2], v[3])
end

local function decor(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	finish: FinishEntry,
	round: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = if round == true then Enum.PartType.Cylinder else Enum.PartType.Block
	p.Size = size
	p.CFrame = cf
	p.Material = finish[1] :: Enum.Material
	p.Color = finish[2] :: Color3
	decor(p)
	p.Parent = parent
	return p
end

-- the prop's pick box: centred at cf, each side at least the aim's smallest
local function pickBox(model: Model, prop: Prop, size: Vector3, cf: CFrame): Part
	local least = WorkGearConfig.Aim.PickBox
	local p = Instance.new("Part")
	p.Name = N.PickBox
	p.Size = Vector3.new(math.max(size.X, least), math.max(size.Y, least), math.max(size.Z, least))
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.CastShadow = false
	p:SetAttribute(WorkGearNames.Attr.TargetKind, prop.target)
	if prop.targetId ~= nil then
		p:SetAttribute(WorkGearNames.Attr.TargetId, prop.targetId)
	end
	p.Parent = model
	return p
end

-- a model built at the origin, stood with its foot at cf
local function stand(model: Model, cf: CFrame)
	local box, size = model:GetBoundingBox()
	local relative = box:ToObjectSpace(model:GetPivot())
	model:PivotTo(cf * CFrame.new(0, size.Y * HALF, 0) * relative)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			decor(d)
		end
	end
end

-- a prop's frame on the floor of its place: along its row, else facing its viewer, else upright
local function frameOf(prop: Prop): CFrame
	local at = vec(prop.at)
	if prop.along ~= nil then
		return CFrame.fromMatrix(at, vec(prop.along), Vector3.yAxis)
	elseif prop.facing ~= nil then
		return CFrame.lookAt(at, at + vec(prop.facing))
	end
	return CFrame.new(at)
end

function WorkPropsParts.new(ctx: Ctx): Parts
	local Kit, say = ctx.Kit, ctx.say
	local D, P = Kit.Display, Kit.Palette
	local weight = Enum.FontWeight:FromName(D.LabelFontWeight)
	if weight == nil then
		say(
			"weight",
			"DalbitWork.WorkPropsParts: Kit.Display.LabelFontWeight is no Enum.FontWeight, so slips use Regular"
		)
		weight = Enum.FontWeight.Regular
	end
	local font = Font.new(D.LabelFont, weight)

	-- rows of words on a part's front, in the label type, Kit.Display's spacing inside
	local function words(part: BasePart, rows: { Row })
		local gui = Instance.new("SurfaceGui")
		gui.Name = N.Gui
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = C.Gui.PixelsPerStud
		local pad = Instance.new("UIPadding")
		local m = UDim.new(0, D.Unit)
		pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = m, m, m, m
		pad.Parent = gui
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, D.Hairline)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = gui
		local share = 1 / math.max(#rows, 1)
		for i, row in rows do
			local label = Instance.new("TextLabel")
			label.LayoutOrder = i
			label.BackgroundTransparency = 1
			label.Size = UDim2.new(1, 0, share, -D.Hairline)
			label.TextScaled = true
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.FontFace = font
			label.RichText = row.rich == true
			label.TextColor3 = row.color or D.InvertInk
			label.TextTransparency = if row.dim == true then D.LedDim else 0
			label.Text = row.text
			label.Parent = gui
		end
		gui.Parent = part
	end

	local function slip(model: Model, prop: Prop)
		local S = C.Slip
		local cf = frameOf(prop)
		local paper = block(model, N.Paper, Vector3.new(S.Width, S.Height, S.Thick), cf, P.Ceramic :: FinishEntry)
		local rows: { Row } = {}
		local list = prop.words
		if list ~= nil then
			for _, w in list do
				table.insert(rows, { text = w })
			end
		end
		words(paper, rows)
		if prop.target ~= nil then
			pickBox(model, prop, paper.Size, cf)
		end
	end

	local function clip(model: Model, prop: Prop)
		local K = C.Clip
		local title = if prop.words ~= nil then prop.words[1] else nil
		local rows: { Row } = { { text = if title ~= nil then title else "" } }
		local lines: { WorkPropsRules.ClipLine } = if prop.lines ~= nil then prop.lines else {}
		for _, l in lines do
			local done, lit = l.state == C.Line.Done, l.state == C.Line.Lit
			table.insert(rows, {
				text = if done then string.format(STRIKE, l.word) else l.word,
				rich = done,
				color = if lit then Kit.Food.Hand.GlowColor else nil,
				dim = not lit and not done,
			})
		end
		local cf = frameOf(prop)
		local size = Vector3.new(K.Width, K.RowHeight * #rows, C.Slip.Thick)
		block(
			model,
			N.Board,
			size + Vector3.new(K.Board, K.Board, 0),
			cf * CFrame.new(0, 0, K.Board),
			P.Hood :: FinishEntry
		)
		words(block(model, N.Paper, size, cf, P.Ceramic :: FinishEntry), rows)
	end

	local function vessel(model: Model, cf: CFrame): Part
		local v = C.Dish.Vessel
		return block(
			model,
			N.Vessel,
			Vector3.new(v[2], v[1], v[3]),
			cf * CFrame.new(0, v[2] * HALF, 0) * UPRIGHT,
			P.Ceramic :: FinishEntry,
			true
		)
	end

	-- the dish's MENU model stood at cf, else the empty vessel (warned once per dish)
	local function menuModel(model: Model, prop: Prop, cf: CFrame): BasePart?
		local built = ctx.food(prop.dish)
		if built == nil then
			say(
				"food:" .. tostring(prop.dish),
				"DalbitWork.WorkPropsParts: no MENU model for "
					.. tostring(prop.dish)
					.. ", so it stands as an empty vessel"
			)
			return vessel(model, cf)
		end
		stand(built, cf)
		built.Parent = model
		return built.PrimaryPart or built:FindFirstChildWhichIsA("BasePart", true)
	end

	local function dish(model: Model, prop: Prop, now: number)
		local cf = frameOf(prop)
		local stage = prop.stage
		if stage == Stage.Slab or stage == Stage.Raw or stage == Stage.Griddle then
			local cut = ctx.cut(prop.dish)
			local piece = FoodModels.slab(model, N.Piece, cut, nil, cf)
			piece.CFrame = cf * CFrame.new(0, piece.Size.Y * HALF, 0)
			decor(piece)
			if stage == Stage.Griddle then
				ctx.cues.flip(piece, ctx.cues.griddle(piece), prop, now, cut)
			end
		elseif stage == Stage.Vessel then
			vessel(model, cf)
		else
			local top = menuModel(model, prop, cf)
			if stage == Stage.Hold and top ~= nil then
				local box, size = model:GetBoundingBox()
				local l = C.Dish.Lid
				local lid = block(
					model,
					N.Lid,
					Vector3.new(l[1], l[2], l[3]),
					box * CFrame.new(0, size.Y * HALF, 0),
					P.Hood :: FinishEntry
				)
				ctx.cues.hold(top, lid, prop, now)
			end
		end
		local b = C.Dish.Box
		pickBox(model, prop, Vector3.new(b, b, b), cf * CFrame.new(0, b * HALF, 0))
	end

	local function plate(model: Model, prop: Prop)
		local cf = frameOf(prop)
		menuModel(model, prop, cf)
		if prop.target ~= nil then
			local b = C.Plate.Box
			pickBox(model, prop, Vector3.new(b, b, b), cf * CFrame.new(0, b * HALF, 0))
		end
	end

	local function bell(model: Model, prop: Prop)
		local B = C.Bell
		local cf = frameOf(prop)
		block(
			model,
			prop.kind,
			Vector3.new(B.Height, B.Radius * 2, B.Radius * 2),
			cf * CFrame.new(0, B.Height * HALF, 0) * UPRIGHT,
			P.Brass :: FinishEntry,
			true
		)
		pickBox(model, prop, Vector3.new(B.Box, B.Box, B.Box), cf * CFrame.new(0, B.Box * HALF, 0))
	end

	local function tray(model: Model, cf: CFrame)
		local built = FoodModels.tray(model, 0, 0, 0, 0)
		stand(built.model, cf)
	end

	local function trayProp(model: Model, prop: Prop, box: number)
		local cf = frameOf(prop)
		if prop.kind == Kind.Tray or prop.tray == true then
			tray(model, cf)
		end
		local pick = pickBox(model, prop, Vector3.new(box, box, box), cf * CFrame.new(0, box * HALF, 0))
		if prop.called == true and prop.kind == Kind.Tray then
			local spec = Kit.Light.HeatLamp
			local glow = Instance.new("PointLight")
			glow.Name = N.Glow
			glow.Color = Kit.LightColor
			glow.Brightness = spec.Brightness * C.Tray.Glow
			glow.Range = spec.Range
			glow.Shadows = false
			glow.Parent = pick
		end
	end

	local function build(prop: Prop, now: number): Model
		local model = Instance.new("Model")
		model.Name = prop.key
		local kind = prop.kind
		if kind == Kind.Slip or kind == Kind.PassTicket then
			slip(model, prop)
		elseif kind == Kind.Clip then
			clip(model, prop)
		elseif kind == Kind.Dish then
			dish(model, prop, now)
		elseif kind == Kind.Plate then
			plate(model, prop)
		elseif kind == Kind.Bell then
			bell(model, prop)
		elseif kind == Kind.Tray then
			trayProp(model, prop, C.Tray.Box)
		elseif kind == Kind.Rack then
			trayProp(model, prop, C.Rack.Box)
		elseif kind == Kind.Table then
			trayProp(model, prop, C.Table.Box)
		else
			say(
				"kind:" .. kind,
				"DalbitWork.WorkPropsParts: no builder for the prop kind " .. kind .. ", so it is not shown"
			)
		end
		return model
	end

	local function tick(model: Model, prop: Prop, now: number)
		if prop.kind ~= Kind.Dish or prop.stage ~= Stage.Griddle then
			return
		end
		local piece = model:FindFirstChild(N.Piece)
		if piece ~= nil and piece:IsA("BasePart") then
			local sizzle = piece:FindFirstChildWhichIsA("Sound")
			ctx.cues.flip(piece, sizzle, prop, now, ctx.cut(prop.dish))
		end
	end

	return { build = build, tick = tick }
end

return table.freeze(WorkPropsParts)
