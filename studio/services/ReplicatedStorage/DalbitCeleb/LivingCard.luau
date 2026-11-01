--!strict
-- The living photocard (docs/DIRECTOR-HANDOFF.md "Next session's scope", the user's answers 1-15): a star's card whose
-- front is a glass screen showing the star's 3D look, head and shoulders, moving gently in its pose, with a shimmer as
-- the card tilts. One module for both places a card shows: the held card (HeldCards, on the card's Front SurfaceGui,
-- whose design the server painted) and the MOON album (b2's MoonAlbumTab, which mounts it on its card button).
--
--   LivingCard.new(deps) -> Living   deps: Kit (ReplicatedStorage.DalbitShared.Kit), player (the local player, whose
--       reduce motion attribute Kit.Motion.ReduceMotion every card follows live)
--   living.mount(parent, starId, opts) -> Handle   the card in parent (a GuiObject, or a SurfaceGui). opts: side
--       (CelebNames.Face's Front or Back), hover? (an album card: the view swings up to Kit.Celeb.Living.tilt each way
--       with the cursor across parent, and the person moves while the cursor is over it), still? (the card never
--       moves: the pose's first frame only). Where parent already holds a painted front (a child named
--       CelebNames.Node.Screen: the server's card) the portrait goes into that screen; otherwise the card's side is
--       painted into a frame filling parent at the card's shape (CelebCardFaces, CelebCardPaint). A star whose
--       template has not arrived shows the drawn silhouette until it does. A painted side follows parent's width
--       (CelebNames.Prop.AbsoluteSize): it paints on parent's first real width (none while parent is 0 wide, before
--       its layout) and its rings rescale when the width changes (LivingFrame.resized)
--   living.destroy()   every handle's and the templates' watchers ended
--   Handle:
--     handle.setSide(side)     the painted side shown (a card mounted on a painted parent keeps the front, warned)
--     handle.setTilt(angle)    degrees, held within Kit.Celeb.Living.tilt each way (LivingFrame's sign: positive with
--                              the camera round to the person's +X); the view swings and the shimmer follows. Ignored
--                              with reduce motion on (the still view, no shimmer)
--     handle.setLive(live)     the person moves (the pose looped, the blink) while live or hovered, unless still or
--                              reduce motion; otherwise the pose holds its first frame
--     handle.destroy()         its paint, view and connections gone (also when parent is destroyed)
--   A hovered album card whose parent leaves its place (AncestryChanged, never a MouseLeave) stops: no hover, tilt 0.
-- Values: Kit.Celeb.Living, Kit.Celeb.Card, Kit.Celeb.CardStyles. Templates: ReplicatedStorage.<Kit.Celeb.State.folder>.
-- <CelebNames.Inst.Portraits>.<star id> (CelebPortraits on the server).
-- ModuleScript at ReplicatedStorage.DalbitCeleb.LivingCard. Mirror of
-- studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CelebCardFaces = require("./CelebCardFaces")
local CelebCardPaint = require("./CelebCardPaint")
local CelebNames = require("./CelebNames")
local LivingFrame = require("./LivingFrame")
local LivingView = require("./LivingView")
local Scope = require("../DalbitShared/Scope")

local LivingCard = {}

export type Side = CelebNames.Side
export type Opts = { side: Side, hover: boolean?, still: boolean? }
export type Handle = {
	setSide: (side: Side) -> (),
	setTilt: (angle: number) -> (),
	setLive: (live: boolean) -> (),
	destroy: () -> (),
}
export type Deps = { Kit: any, player: Player }
export type Living = {
	mount: (parent: GuiBase2d, starId: string, opts: Opts) -> Handle,
	destroy: () -> (),
}

local FACE, N, CLASS = CelebNames.Face, CelebNames.Inst, CelebNames.Class
local CENTRE = Vector2.new(0.5, 0.5)

-- a card's mount: what it shows and why
type Card = {
	parent: GuiBase2d,
	starId: string,
	opts: Opts,
	side: Side,
	tilt: number,
	live: boolean,
	hovered: boolean,
	reduce: boolean,
	view: LivingView.View?,
	scope: Scope.Scope, -- the handle's life: its connections
	face: Scope.Scope, -- the side shown: its paint, view and template watch
	frame: Frame?, -- the side's own paint, nil before parent has a width or on a painted parent
	width: number, -- the px width the own paint is laid out at (0: not painted)
}

-- fn(child) once parent has a Model or Folder named name: now, or when it is added (the watch kept in scope)
local function onChild(parent: Instance, name: string, scope: Scope.Scope, fn: (Instance) -> ())
	local found = parent:FindFirstChild(name)
	if found ~= nil then
		fn(found)
		return
	end
	local c: RBXScriptConnection
	c = scope:add(parent.ChildAdded:Connect(function(child: Instance)
		if child.Name == name then
			c:Disconnect()
			fn(child)
		end
	end))
end

function LivingCard.new(deps: Deps): Living
	local Kit, player = deps.Kit, deps.player
	local C = Kit.Celeb
	local L = C.Living
	local reduceName: string = Kit.Motion.ReduceMotion
	local handles: { [Card]: () -> () } = {} -- every mounted card's destroy, ended by living.destroy
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if not warned[key] then
			warned[key] = true
			warn("LivingCard: " .. message)
		end
	end

	-- fn(the star's template) when it is there: now or once it arrives (the watch in the side's scope)
	local function template(starId: string, face: Scope.Scope, fn: (Model) -> ())
		onChild(ReplicatedStorage, C.State.folder, face, function(root: Instance)
			onChild(root, N.Portraits, face, function(folder: Instance)
				onChild(folder, starId, face, function(model: Instance)
					if model:IsA("Model") then
						fn(model)
					else
						warnOnce(starId, starId .. "'s template is not a Model; its card shows a silhouette")
					end
				end)
			end)
		end)
	end

	-- the screen's width over its height, in studs
	local function aspectOf(starId: string): number
		local b = CelebCardFaces.screen(starId, C)
		return b.w * C.Card.size[1] / (b.h * C.Card.size[2])
	end

	-- the card's side painted into a frame filling parent at the card's shape, `width` px wide; its screen, nil on the
	-- back
	local function paintSide(card: Card, width: number): GuiObject?
		local frame = Instance.new("Frame")
		frame.Name = N.Face
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.AnchorPoint = CENTRE
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale(1, 1)
		local shape = Instance.new("UIAspectRatioConstraint")
		shape.AspectRatio = C.Card.size[1] / C.Card.size[2]
		shape.Parent = frame
		card.face:add(frame)
		card.face:add(function()
			card.frame = nil
			card.width = 0
		end)
		local faces = CelebCardFaces.faces(card.starId, C)
		local nodes = if card.side == FACE.Front then faces.front else faces.back
		local made = CelebCardPaint.paint(frame, nodes, width)
		frame.Parent = card.parent
		card.frame = frame
		card.width = width
		return made[CelebNames.Node.Screen]
	end

	-- the drawn head and shoulders in the screen (`width` px wide) while the star's template is missing: its shapes
	local function silhouette(card: Card, screen: GuiObject, width: number): { GuiObject }
		local style = C.CardStyles[C.Stars[card.starId].card]
		local box = { x = 0, y = 0, w = 1, h = 1 }
		local nodes = CelebCardFaces.silhouette(box, style.ink, aspectOf(card.starId), L.silhouette)
		local shapes = {}
		for _, g in CelebCardPaint.paint(screen, nodes, width, screen.ZIndex) do
			card.face:add(g)
			table.insert(shapes, g)
		end
		return shapes
	end

	-- the star's template now, nil while it hasn't arrived
	local function present(starId: string): boolean
		local root = ReplicatedStorage:FindFirstChild(C.State.folder)
		local folder = if root ~= nil then root:FindFirstChild(N.Portraits) else nil
		return folder ~= nil and folder:FindFirstChild(starId) ~= nil
	end

	local function apply(card: Card)
		local view = card.view
		if view ~= nil then
			local moving = card.opts.still ~= true and not card.reduce and (card.live or card.hovered)
			view.motion(moving)
			view.tilt(card.tilt, card.reduce)
		end
	end

	-- the portrait in the screen (`width` px wide): the view once the template is there, the silhouette until then
	local function fill(card: Card, screen: GuiObject, width: number)
		local shown: { GuiObject } = {}
		if not present(card.starId) then
			warnOnce(card.starId, card.starId .. "'s portrait template isn't here yet; its card shows a silhouette")
			shown = silhouette(card, screen, width)
		end
		template(card.starId, card.face, function(model: Model)
			for _, g in shown do
				g:Destroy()
			end
			local view = LivingView.new(screen, model, card.starId, aspectOf(card.starId), L)
			if not view.hasPose then
				local pose = L.Portraits[card.starId]
				warnOnce(
					tostring(pose),
					card.starId .. "'s pose " .. tostring(pose) .. " has no id yet; it stands at rest"
				)
			end
			card.view = view
			card.face:add(view.destroy)
			card.face:add(function()
				card.view = nil
			end)
			apply(card)
		end)
	end

	-- the side shown, made again: the server's painted screen where parent holds one, else its own paint at parent's
	-- width (none while parent is 0 wide: its first real width paints it, in follow)
	local function show(card: Card)
		card.face:clean()
		local painted = card.parent:FindFirstChild(CelebNames.Node.Screen)
		if painted ~= nil and painted:IsA("GuiObject") then
			fill(card, painted, painted.AbsoluteSize.X)
			return
		end
		local width = card.parent.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local screen = paintSide(card, width)
		if screen ~= nil then
			fill(card, screen, width * CelebCardFaces.screen(card.starId, C).w)
		end
	end

	-- the own paint kept to parent's width: painted on the first real width, its rings (the only px sizes in it)
	-- rescaled on a later change; a width of 0 (parent out of its layout) keeps the paint as it is
	local function follow(card: Card)
		local width = card.parent.AbsoluteSize.X
		if not LivingFrame.resized(card.width, width) then
			return
		end
		local frame = card.frame
		if frame == nil then
			show(card)
			return
		end
		local scale = width / card.width
		for _, d in frame:GetDescendants() do
			if d:IsA(CLASS.UIStroke) then
				local stroke = d :: UIStroke
				stroke.Thickness *= scale
			end
		end
		card.width = width
	end

	-- the cursor across an album card: the tilt follows it, and the person moves while it is over the card
	local function hover(card: Card, target: GuiObject)
		local function at(x: number)
			local w = target.AbsoluteSize.X
			card.tilt = if w > 0 then LivingFrame.pointerTilt((x - target.AbsolutePosition.X) / w, L) else 0
		end
		card.scope:add(target.MouseEnter:Connect(function(x: number)
			card.hovered = true
			at(x)
			apply(card)
		end))
		card.scope:add(target.MouseMoved:Connect(function(x: number)
			at(x)
			apply(card)
		end))
		local function leave()
			card.hovered = false
			card.tilt = 0
			apply(card)
		end
		card.scope:add(target.MouseLeave:Connect(leave))
		-- taken out of its place (the album re-rendering) under the cursor: no MouseLeave comes
		card.scope:add(target.AncestryChanged:Connect(function()
			if card.hovered then
				leave()
			end
		end))
	end

	local function mount(parent: GuiBase2d, starId: string, opts: Opts): Handle
		assert(C.Stars[starId] ~= nil, "LivingCard.mount: no star " .. tostring(starId))
		local card: Card = {
			parent = parent,
			starId = starId,
			opts = opts,
			side = opts.side,
			tilt = 0,
			live = false,
			hovered = false,
			reduce = player:GetAttribute(reduceName) == true,
			view = nil,
			scope = Scope.new(),
			face = Scope.new(),
			frame = nil,
			width = 0,
		}
		local prePainted = parent:FindFirstChild(CelebNames.Node.Screen) ~= nil
		local handle: Handle
		local function destroy()
			handles[card] = nil
			card.face:clean()
			card.scope:clean()
		end
		card.scope:add(player:GetAttributeChangedSignal(reduceName):Connect(function()
			card.reduce = player:GetAttribute(reduceName) == true
			apply(card)
		end))
		card.scope:add(parent.Destroying:Connect(destroy))
		if opts.hover == true then
			if parent:IsA("GuiObject") then
				hover(card, parent)
			else
				warn(
					"LivingCard: hover needs a GuiObject parent; " .. parent:GetFullName() .. " turns with setTilt only"
				)
			end
		end
		if not prePainted then
			card.scope:add(parent:GetPropertyChangedSignal(CelebNames.Prop.AbsoluteSize):Connect(function()
				follow(card)
			end))
		end
		handles[card] = destroy
		show(card)
		handle = {
			setSide = function(side: Side)
				if prePainted then
					warnOnce(parent:GetFullName(), "a card on a painted face keeps its front: " .. parent:GetFullName())
				elseif side ~= card.side then
					card.side = side
					show(card)
				end
			end,
			setTilt = function(angle: number)
				card.tilt = angle
				local view = card.view
				if view ~= nil then
					view.tilt(angle, card.reduce)
				end
			end,
			setLive = function(live: boolean)
				if live ~= card.live then
					card.live = live
					apply(card)
				end
			end,
			destroy = destroy,
		}
		return handle
	end

	return {
		mount = mount,
		destroy = function()
			for _, destroy in table.clone(handles) do
				destroy()
			end
		end,
	}
end

return table.freeze(LivingCard)
