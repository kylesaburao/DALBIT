--!strict
-- HandOutline: the glows and the ghost on this client (phase 6b3-A, sub-task A2). Thin Roblox glue over HandGlow's
-- levels: a thin outline in Kit.Food.Hand.GlowColor (the house brass) with no fill. The pick target, your head and a
-- second work target take a Highlight each (three in all, well under a client's Highlight
-- limit); a spot, which has no geometry of its own (a Configuration), takes a SelectionBox round a local proxy Part laid
-- at its Pivot and Size, made when the spot first glows and kept until the hand goes. The ghost is a see-through copy of
-- the held model at the landing. All of it is local to this client, under one folder.
--
--   HandOutline.new(t) -> Outline
--   outline:pick(target: Instance?, level)        the pick target's outline at a level (0: none)
--   outline:mouth(head: Instance?, level)
--   outline:top(part: Instance?, level)           the work client's second target
--   outline:spot(id, config, level)               a spot's outline (its proxy made on first use)
--   outline:ring(point)                         a steady brass ring at the tabletop hit (nil hides)
--   outline:ghost(held: Model?, at: CFrame?) -> boolean   whether the ghost is showing at a landing
--   outline:destroy()
-- t is Kit.Food.Hand (GlowColor, GlowLine, GlowProxy, GhostTransparency, LocalFolder). ModuleScript at
-- ReplicatedStorage.DalbitFood.HandOutline. Mirror of studio/services/ReplicatedStorage/DalbitFood/HandOutline.luau.

local Spots = require("./Spots")
local HandGlow = require("./HandGlow")

local HandOutline = {}
HandOutline.__index = HandOutline

export type Tuning = {
	GlowColor: Color3,
	GlowLine: number,
	GlowDim: number,
	GlowProxy: number,
	GhostTransparency: number,
	LocalFolder: string,
}

type Proxy = { part: Part, box: SelectionBox }

type Fields = {
	t: Tuning,
	folder: Folder,
	pickLight: Highlight,
	mouthLight: Highlight,
	topLight: Highlight,
	aimRing: CylinderHandleAdornment?,
	proxies: { [string]: Proxy },
	ghostOf: Model?,
	ghostModel: Model?,
}
export type Outline = typeof(setmetatable({} :: Fields, HandOutline))

local BASE_PART, JOINT, WELD, SCRIPT = "BasePart", "JointInstance", "WeldConstraint", "LuaSourceContainer"

local function highlight(t: Tuning, parent: Instance): Highlight
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineColor = t.GlowColor
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Enabled = false
	h.Parent = parent
	return h
end

function HandOutline.new(t: Tuning): Outline
	local folder = Instance.new("Folder")
	folder.Name = t.LocalFolder
	folder.Parent = workspace
	local self: Fields = {
		t = t,
		folder = folder,
		pickLight = highlight(t, folder),
		mouthLight = highlight(t, folder),
		topLight = highlight(t, folder),
		proxies = {},
		ghostOf = nil,
		ghostModel = nil,
	}
	return setmetatable(self, HandOutline)
end

local function show(h: Highlight, target: Instance?, level: number)
	if target == nil or level <= 0 then
		h.Enabled = false
		return
	end
	if h.Adornee ~= target then
		h.Adornee = target
	end
	h.OutlineTransparency = HandGlow.transparency(level)
	h.Enabled = true
end

function HandOutline.pick(self: Outline, target: Instance?, level: number)
	show(self.pickLight, target, level)
end

function HandOutline.mouth(self: Outline, head: Instance?, level: number)
	show(self.mouthLight, head, level)
end

local AIM_RADIUS = 0.2 -- studs, small enough to leave the target visible
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- the cylinder's Z axis normal to the tabletop

local function newRing(self: Outline): CylinderHandleAdornment
	local t = self.t
	local ring = Instance.new("CylinderHandleAdornment")
	ring.Adornee = workspace.Terrain
	ring.Radius = AIM_RADIUS
	ring.InnerRadius = AIM_RADIUS - t.GlowLine
	ring.Height = t.GlowLine / 2
	ring.Color3 = t.GlowColor
	ring.Transparency = HandGlow.transparency(t.GlowDim)
	ring.Visible = false
	ring.Parent = self.folder
	return ring
end

function HandOutline.ring(self: Outline, point: Vector3?)
	local ring = self.aimRing
	if point == nil then
		if ring ~= nil then
			ring.Visible = false
		end
		return
	end
	local visible = ring or newRing(self)
	self.aimRing = visible
	visible.CFrame = CFrame.new(point + Vector3.yAxis * self.t.GlowLine) * FLAT
	visible.Visible = true
end

function HandOutline.top(self: Outline, part: Instance?, level: number)
	show(self.topLight, part, level)
end

local function proxyFor(self: Outline, id: string, config: Instance): Proxy?
	local p = self.proxies[id]
	if p ~= nil then
		return p
	end
	local pivot, size = config:GetAttribute(Spots.ATTR.Pivot), config:GetAttribute(Spots.ATTR.Size)
	if typeof(pivot) ~= "CFrame" then
		return nil
	end
	local s = if typeof(size) == "Vector3" then size else Vector3.zero
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(math.max(s.X, self.t.GlowProxy), self.t.GlowProxy, math.max(s.Z, self.t.GlowProxy))
	part.CFrame = pivot
	local box = Instance.new("SelectionBox")
	box.Adornee = part
	box.Color3 = self.t.GlowColor
	box.LineThickness = self.t.GlowLine
	box.SurfaceTransparency = 1
	box.Transparency = 1
	box.Parent = part
	part.Parent = self.folder
	p = { part = part, box = box }
	self.proxies[id] = p
	return p
end

function HandOutline.spot(self: Outline, id: string, config: Instance?, level: number)
	local p: Proxy? = self.proxies[id]
	if p == nil and level > 0 and config ~= nil then
		p = proxyFor(self, id, config)
	end
	if p == nil then
		return
	end
	p.box.Transparency = HandGlow.transparency(level)
	p.box.Visible = level > 0
end

local function ghostCopy(self: Outline, held: Model): Model
	local copy = held:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA(JOINT) or d:IsA(WELD) or d:IsA(SCRIPT) then
			d:Destroy()
		elseif d:IsA(BASE_PART) then
			local part = d :: BasePart
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
			part.Transparency = math.max(part.Transparency, self.t.GhostTransparency)
		end
	end
	copy.Parent = self.folder
	return copy
end

function HandOutline.ghost(self: Outline, held: Model?, at: CFrame?): boolean
	if held ~= self.ghostOf then
		local old = self.ghostModel
		if old ~= nil then
			old:Destroy()
		end
		self.ghostOf = held
		self.ghostModel = if held ~= nil then ghostCopy(self, held) else nil
	end
	local g = self.ghostModel
	if g == nil then
		return false
	end
	if at == nil then
		g.Parent = nil
		return false
	end
	g:PivotTo(at)
	if g.Parent ~= self.folder then
		g.Parent = self.folder
	end
	return true
end

function HandOutline.destroy(self: Outline)
	self.folder:Destroy()
	table.clear(self.proxies)
	self.ghostModel, self.ghostOf = nil, nil
end

return HandOutline
