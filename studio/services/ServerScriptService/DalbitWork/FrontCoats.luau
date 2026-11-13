--!strict
-- FrontCoats: the coat check's rail made at run time from the vestibule counter's rect (Plan.COAT_CHECK, like the time clocks;
-- no Build change): a brass bar along the counter's back edge and, for each coat on the rail (FrontRules.Rail), a dark coat
-- hung from its hook with a ticket tag of its number in the house's label type. The rail fills and empties visibly. Two server
-- ProximityPrompts on the bar, GIVE COAT and RETURN COAT, are for players who arrive; they are open while a player works
-- the chip (setOpen) and nothing here blocks, moves or touches anyone. Every piece is anchored and takes no collision.
-- The rail (a Model under Workspace.<Rail.Folder>) and each coat (a Model in it) are built in construction space
-- (Kit.world's) and set on the building frame (BuildingFrame.setModel in Kit.Building); counter and stand are the
-- frame's world points.
-- ModuleScript at ServerScriptService.DalbitWork.FrontCoats.
--
--   FrontCoats.new(ctx) -> Coats   ctx: { W, Kit, Plan, scope, onGive(player), onReturn(player) }
--   coats.show(coat)       the coat hangs, ticket and all
--   coats.hide(ticket)     the coat of that ticket comes down
--   coats.setOpen(open)    the two prompts shown or not
--   coats.counter() -> Vector3   the counter's centre on the floor (where a guest's stand and the attendant's prompts read)
--   coats.stand() -> Vector3     where a guest waits in front of the counter
-- Types: Coats, Ctx.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame) -- Kit's sibling (ctx.Kit is DalbitBuild's)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local FrontRules = require(ReplicatedStorage.DalbitWork.FrontRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type PlanT = typeof(require(ServerStorage.DalbitBuild.Plan))
type FinishEntry = { Enum.Material | Color3 }

export type Ctx = {
	W: WorkConfig.Config,
	Kit: KitT,
	Plan: PlanT,
	scope: Scope.Scope,
	say: (reason: string, message: string) -> (),
	onGive: (player: Player) -> (),
	onReturn: (player: Player) -> (),
}
export type Coats = {
	show: (coat: FrontRules.Coat) -> (),
	hide: (ticket: number) -> (),
	setOpen: (open: boolean) -> (),
	counter: () -> Vector3,
	stand: () -> Vector3,
}

local FrontCoats = {}

local TWO = 2
local SLOT_CENTRE = 0.5 -- a hook's middle, as a share of a slot
local TICKET_DEPTH = 0.05 -- the tag's thickness
local TICKET_GAP = 0.03 -- the tag's distance off the coat's face

local function block(parent: Instance, name: string, size: Vector3, at: Vector3, finish: FinishEntry): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = at
	p.Material = finish[1] :: Enum.Material
	p.Color = finish[2] :: Color3
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function ticketLabel(ctx: Ctx, tag: Part, number: number)
	local D, front = ctx.Kit.Display, ctx.W
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- the guests stand on the plate's south side, the rail's +Z
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(D.Unit * TWO, D.Unit * TWO)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
	local weight = Enum.FontWeight:FromName(D.LabelFontWeight)
	if weight == nil then
		ctx.say(
			"weight",
			"DalbitWork.FrontCoats: Kit.Display.LabelFontWeight is no Enum.FontWeight, so tickets use Regular"
		)
		weight = Enum.FontWeight.Regular
	end
	label.FontFace = Font.new(D.LabelFont, weight)
	label.TextColor3 = D.Led
	label.Text = string.format(front.Front.Rail.TicketFormat, number)
	local pad = Instance.new("UIPadding")
	local m = UDim.new(front.Front.Rail.TicketMargin, 0)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = m, m, m, m
	pad.Parent = label
	label.Parent = gui
	gui.Parent = tag
end

local function prompt(ctx: Ctx, bar: Part, along: number, name: string, word: string, press: (Player) -> ())
	local R = ctx.W.Front.Rail
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = word
	p.ObjectText = R.Words.Object
	p.MaxActivationDistance = R.Reach
	p.RequiresLineOfSight = false
	p.Enabled = false
	ctx.scope:add(p.Triggered:Connect(press))
	-- on an attachment along the bar, so the two prompts stand apart and each shows by its own end
	local at = Instance.new("Attachment")
	at.Name = name
	at.Position = Vector3.new(along * bar.Size.X, 0, 0)
	at.Parent = bar
	p.Parent = at
	return p
end

function FrontCoats.new(ctx: Ctx): Coats
	local F, Kit = ctx.W.Front, ctx.Kit
	local R = F.Rail
	local rect = FrontRules.rectOf((ctx.Plan :: unknown) :: { [string]: unknown }, F.Places.Coat)
	if rect == nil then
		ctx.say("coatrect", "DalbitWork.FrontCoats: the Plan has no " .. F.Places.Coat .. ", so there is no coat rail")
		return {
			show = function() end,
			hide = function() end,
			setOpen = function() end,
			counter = function(): Vector3
				return Vector3.zero
			end,
			stand = function(): Vector3
				return Vector3.zero
			end,
		}
	end
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	local floor = ctx.Plan.Z_LOWER
	local slotWidth = (x1 - x0 - R.Inset * TWO) / R.Slots
	local barAt = Kit.world((x0 + x1) / TWO, y1 - R.Inset, floor + R.Height)

	local folder = Instance.new("Model") -- a Model, so the built rail is set on the frame as one
	folder.Name = R.Folder
	ctx.scope:add(folder)
	local bar = block(
		folder,
		R.Names.Rail,
		Vector3.new(x1 - x0 - R.Inset * TWO, R.Bar, R.Bar),
		barAt,
		R.RailFinish :: FinishEntry
	)
	BuildingFrame.setModel(Kit.Building, Kit.Y0, folder)
	local give = prompt(ctx, bar, -R.PromptAlong, R.Names.Give, R.Words.Give, ctx.onGive)
	local back = prompt(ctx, bar, R.PromptAlong, R.Names.Return, R.Words.Return, ctx.onReturn)
	local shown: { [number]: Model } = {}

	local function show(coat: FrontRules.Coat)
		local x = x0 + R.Inset + (coat.slot - SLOT_CENTRE) * slotWidth
		local hangAt = Kit.world(x, y1 - R.Inset, floor + R.Height - R.CoatLength / TWO)
		local model = Instance.new("Model")
		model.Name = string.format(R.Names.Coat, coat.ticket)
		block(
			model,
			R.Names.Body,
			Vector3.new(slotWidth * R.CoatWidth, R.CoatLength, R.CoatThick),
			hangAt,
			R.CoatFinish :: FinishEntry
		)
		local tagAt = hangAt + Vector3.new(0, 0, (R.CoatThick + TICKET_DEPTH) / TWO + TICKET_GAP)
		local tag = block(
			model,
			string.format(R.Names.Ticket, coat.ticket),
			Vector3.new(R.Ticket, R.Ticket, TICKET_DEPTH),
			tagAt,
			Kit.Palette.Water :: FinishEntry
		)
		ticketLabel(ctx, tag, coat.ticket)
		BuildingFrame.setModel(Kit.Building, Kit.Y0, model)
		local old: Model? = shown[coat.ticket]
		if old ~= nil then
			old:Destroy()
		end
		shown[coat.ticket] = model
		model.Parent = folder
	end

	local function hide(ticket: number)
		local model: Model? = shown[ticket]
		shown[ticket] = nil
		if model ~= nil then
			model:Destroy()
		end
	end

	local function setOpen(open: boolean)
		give.Enabled, back.Enabled = open, open
	end

	folder.Parent = workspace
	return {
		show = show,
		hide = hide,
		setOpen = setOpen,
		counter = function(): Vector3
			return BuildingFrame.toWorld(Kit.Building, (x0 + x1) / TWO, (y0 + y1) / TWO, floor)
		end,
		stand = function(): Vector3
			return BuildingFrame.toWorld(Kit.Building, (x0 + x1) / TWO, y0 - F.StandOff, floor)
		end,
	}
end

return FrontCoats
