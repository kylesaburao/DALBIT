--!strict
-- One hotbar slot (brief 37 answers 34 to 39, 44): a rounded square of the house glass (HudText's Panel plate, V.Slot
-- square, V.Corner corners) holding the item's picture (HotbarModel's viewport, or a HudIcons glyph when the Tool has
-- nothing to draw), its ring of bite segments (HotbarRing's, laid out by HotbarRingPath as thin turned Frames V.RingWidth
-- thick, inside the slot), its key number at the top edge (keyboard only) and EMPTY under an empty glass or cup's model.
-- The ring is the slot's edge, so the plate's own glass edge line is off. Every text is a HudText text; every size is
-- Kit's, px at Kit.Display.ReferenceHeight under the HUD's UIScale. The slot itself is a clear ImageButton: the caller
-- wires its presses, drags and hovers.
--
--   HotbarSlot.new(parent, deps) -> Slot
--       deps.V          Kit.Food.Tools.Hotbar
--       deps.inset      px between the slot's edge and its words and picture (Kit.Display.Unit)
--       deps.led        the plain ring's colour (Kit.Display.Led); V.DanceRing is the DANCE tone's
--       deps.work       the WORK tone's colour (Kit.Food.Hand.GlowColor, the work tools' brass)
--       deps.HudText, deps.HudIcons, deps.HudLook   ReplicatedStorage.DalbitPlayer's
--   slot.root           the slot's ImageButton (the caller sets its Position)
--   slot.picture        the Frame the model's viewport fills
--   slot.ring(ring)     draws HotbarRing.Ring `ring`: segments, tone, the EMPTY word; frames are made again only when the
--                       segment count or the tone changes, otherwise only their strengths change
--   slot.key(label)     the key number (nil: none shown)
--   slot.glyph(name)    the fallback glyph (Kit.Display.IconLarge) in the picture (nil: none, the model shows)
--   slot.destroy()
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarSlot. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarSlot.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HotbarRing = require("./HotbarRing")
local HotbarRingPath = require("./HotbarRingPath")

-- the player system's modules' types, from their fixed locations (types only, never run)
type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type HudIconsT = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
type HudLookT = typeof(require(ReplicatedStorage.DalbitPlayer.HudLook))

local HotbarSlot = {}

-- the instances a slot is made of
local NAMES = table.freeze({
	Slot = "Slot",
	Plate = "Plate",
	Picture = "Picture",
	Ring = "Ring",
	Piece = "Piece",
	Key = "Key",
	Empty = "Empty",
	Glyph = "Glyph",
})
local LABEL = "TextLabel" -- HudText's class
local CENTRE, TOP, BOTTOM = 0.5, 0, 1 -- anchor shares
local CLEAR = 1 -- a transparency: nothing drawn
-- the layers, back to front: the plate, the picture, the ring, the words
local Z = table.freeze({ Plate = 1, Picture = 2, Ring = 3, Words = 4 })

export type Config = {
	Slot: number,
	Corner: number,
	RingWidth: number,
	DanceRing: Color3,
	KeyTextSize: number,
}

export type Deps = {
	V: Config,
	inset: number,
	led: Color3,
	work: Color3,
	HudText: HudTextT,
	HudIcons: HudIconsT,
	HudLook: HudLookT,
}

export type Slot = {
	root: ImageButton,
	picture: Frame,
	ring: (ring: HotbarRing.Ring) -> (),
	key: (label: string?) -> (),
	glyph: (name: string?) -> (),
	destroy: () -> (),
}

local function clearFrame(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	return f
end

-- the clear button and its glass plate
local function shell(parent: Instance, deps: Deps): ImageButton
	local V = deps.V
	local root = Instance.new("ImageButton")
	root.Name = NAMES.Slot
	root.BackgroundTransparency = CLEAR
	root.ImageTransparency = CLEAR
	root.BorderSizePixel = 0
	root.AutoButtonColor = false
	root.Size = UDim2.fromOffset(V.Slot, V.Slot)
	local plate = clearFrame(root, NAMES.Plate, Z.Plate)
	deps.HudText.plate(plate, deps.HudText.PlateRole.Panel).Enabled = false -- the ring is the slot's edge
	deps.HudLook.corner(plate, V.Corner)
	root.Parent = parent
	return root
end

-- one text in the slot's words layer, its own row `KeyTextSize` tall at the top or the bottom
local function word(root: Instance, deps: Deps, name: string, atTop: boolean): TextLabel
	local HudText, V = deps.HudText, deps.V
	local t: TextLabel = HudText.new(LABEL, nil, { size = HudText.Size.Label, role = HudText.Role.Secondary })
	t.Name = name
	t.AnchorPoint = Vector2.new(CENTRE, if atTop then TOP else BOTTOM)
	t.Position = UDim2.new(CENTRE, 0, if atTop then TOP else BOTTOM, if atTop then deps.inset else -deps.inset)
	t.Size = UDim2.new(1, -2 * deps.inset, 0, V.KeyTextSize)
	t.ZIndex = Z.Words
	t.Visible = false
	t.Parent = root
	return t
end

function HotbarSlot.new(parent: Instance, deps: Deps): Slot
	local V, HudText, HudIcons = deps.V, deps.HudText, deps.HudIcons
	local root = shell(parent, deps)
	local picture = clearFrame(root, NAMES.Picture, Z.Picture)
	picture.AnchorPoint = Vector2.new(CENTRE, CENTRE)
	picture.Position = UDim2.fromScale(CENTRE, CENTRE)
	picture.Size = UDim2.new(1, -2 * deps.inset, 1, -2 * deps.inset)
	local ringFrame = clearFrame(root, NAMES.Ring, Z.Ring)
	local keyText = word(root, deps, NAMES.Key, true)
	local emptyText = word(root, deps, NAMES.Empty, false)

	local drawn: { { Frame } } = {} -- each segment's pieces
	local drawnTone: string? = nil
	local glyph: Frame? = nil
	local glyphName: string? = nil

	local function redraw(ring: HotbarRing.Ring)
		ringFrame:ClearAllChildren()
		table.clear(drawn)
		local colour = if ring.tone == HotbarRing.TONE.Dance
			then V.DanceRing
			elseif ring.tone == HotbarRing.TONE.Work then deps.work
			else deps.led
		for i, seg in ring.segments do
			local frames: { Frame } = {}
			for _, p in HotbarRingPath.pieces(V.Slot, V.Corner, V.RingWidth, seg.start, seg.length) do
				local f = Instance.new("Frame")
				f.Name = NAMES.Piece
				f.AnchorPoint = Vector2.new(CENTRE, CENTRE)
				f.Position = UDim2.fromOffset(p.x, p.y)
				f.Size = UDim2.fromOffset(p.length, V.RingWidth)
				f.Rotation = p.rotation
				f.BorderSizePixel = 0
				f.BackgroundColor3 = colour
				f.BackgroundTransparency = seg.transparency
				f.ZIndex = Z.Ring
				f.Parent = ringFrame
				table.insert(frames, f)
			end
			drawn[i] = frames
		end
		drawnTone = ring.tone
	end

	local slot = {} :: Slot
	slot.root, slot.picture = root, picture

	function slot.ring(ring: HotbarRing.Ring)
		if #ring.segments ~= #drawn or ring.tone ~= drawnTone then
			redraw(ring)
		else
			for i, seg in ring.segments do
				for _, f in drawn[i] do
					f.BackgroundTransparency = seg.transparency
				end
			end
		end
		local empty = ring.emptyText
		emptyText.Visible = empty ~= nil
		if empty ~= nil then
			HudText.text(emptyText, empty)
		end
	end

	function slot.key(label: string?)
		keyText.Visible = label ~= nil
		if label ~= nil then
			HudText.text(keyText, label)
		end
	end

	function slot.glyph(name: string?)
		if name == glyphName then
			return
		end
		glyphName = name
		if glyph ~= nil then
			glyph:Destroy()
			glyph = nil
		end
		if name ~= nil then
			local HudLook = deps.HudLook
			local g = HudIcons.new(picture, name, { size = HudLook.number(HudLook.Name.IconLarge) })
			g.Name = NAMES.Glyph
			g.AnchorPoint = Vector2.new(CENTRE, CENTRE)
			g.Position = UDim2.fromScale(CENTRE, CENTRE)
			glyph = g
		end
	end

	function slot.destroy()
		root:Destroy()
	end

	return slot
end

return table.freeze(HotbarSlot)
