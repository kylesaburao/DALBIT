--!strict
-- The MENU panel's building blocks (README section 15 "House UI kit"; ReplicatedStorage.DalbitFood.MenuPanel and its
-- parts): faceless frames, lists, labels and chips in the lift HUD's language. Every text is made through HudText
-- (ReplicatedStorage.DalbitPlayer.HudText, passed in: LabelFont, capitals, a role and size) and a chip's ring through
-- HudText.ring in the ring roles; colours come from Kit.Display (`look`) and sizes from Kit.Food.Menu (`V`).
--
--   MenuChrome.Ring, MenuChrome.Role, MenuChrome.Size   the ring roles, text roles and text sizes the panel uses
--                                    (Kit.Display's RingRoles, TextRoles and <size>TextSize names)
--   MenuChrome.new(deps) -> Chrome   deps: HudText, V (Kit.Food.Menu), look (a Kit.Display value by name), connections
--                                    (the list the panel owns: every signal a block connects goes in it)
--   chrome.corner(inst, radius), chrome.padding(inst, left, right, top, bottom), chrome.vertical(parent, gap)
--   chrome.frame(parent, size, name?) -> Frame          a frame with no face
--   chrome.scroller(parent, name, inset?) -> ScrollingFrame     no face, a vertical list RowGap apart, its scroll bar
--                                    drawn only while the content overflows it, in a RowGap margin at its right; with
--                                    `inset`, it reaches that far past its box each side, padded by as much, and its
--                                    list centred (a highlighted row's negative margins stay inside it)
--   chrome.label(parent, text, size, role, side?) -> TextLabel   a text across `parent`, cut at its end
--   chrome.note(parent, words)       one Secondary Label line across a list (a list with nothing in it)
--   chrome.clearList(s)              every row, line and note in a scrolling list (not its layout or padding)
--   chrome.chip(parent, text, size) -> Chip             a flush pill button with a thin ring, in a ring role: Rest
--                                    (Secondary text), Lit (Primary: the chosen option) or Disabled (nothing to do now)
--   chrome.round                     a full round (chips, tags)
-- ModuleScript at ReplicatedStorage.DalbitFood.MenuChrome. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuChrome.luau in the project folder.
local MenuChrome = {}

MenuChrome.Ring = table.freeze({ Rest = "Rest", Lit = "Lit", Disabled = "Disabled" })
MenuChrome.Role = table.freeze({ Primary = "Primary", Secondary = "Secondary", Disabled = "Disabled" })
MenuChrome.Size = table.freeze({ Chip = "Chip", Label = "Label" })

local LABEL, BUTTON = "TextLabel", "TextButton" -- HudText's classes

-- the HudText calls the panel makes (ReplicatedStorage.DalbitPlayer.HudText)
export type HudText = {
	new: (class: string, parent: Instance?, opts: { [string]: any }?) -> any,
	text: (inst: Instance, text: string) -> (),
	role: (inst: Instance, role: string, tween: TweenInfo?) -> (),
	ring: (parent: Instance, role: string) -> UIStroke,
	ringRole: (ring: UIStroke, role: string, tween: TweenInfo?) -> (),
	plate: (frame: Frame, role: string) -> UIStroke,
	width: (text: string, size: string, keep: string?) -> number,
}

export type Chip = { button: TextButton, ring: UIStroke, set: (state: string) -> () }

export type Deps = {
	HudText: HudText,
	V: any,
	look: (name: string) -> any,
	connections: { RBXScriptConnection },
}

export type Chrome = {
	round: UDim,
	corner: (inst: GuiObject, radius: UDim) -> (),
	padding: (inst: Instance, left: number, right: number, top: number, bottom: number) -> (),
	vertical: (parent: Instance, gap: number) -> UIListLayout,
	frame: (parent: Instance, size: UDim2, name: string?) -> Frame,
	scroller: (parent: Instance, name: string, inset: number?) -> ScrollingFrame,
	label: (parent: Instance, text: string, size: string, role: string, side: Enum.TextXAlignment?) -> TextLabel,
	note: (parent: Instance, words: string) -> (),
	clearList: (s: ScrollingFrame) -> (),
	chip: (parent: Instance, text: string, size: UDim2) -> Chip,
}

-- a chip's text role for its ring role
local function chipRole(state: string): string
	if state == MenuChrome.Ring.Lit then
		return MenuChrome.Role.Primary
	elseif state == MenuChrome.Ring.Disabled then
		return MenuChrome.Role.Disabled
	end
	return MenuChrome.Role.Secondary
end

function MenuChrome.new(deps: Deps): Chrome
	local HudText, V, look, connections = deps.HudText, deps.V, deps.look, deps.connections
	local ringWidth: number = look("RingWidth")
	local rowGap: number, labelH: number, chipPadX: number = V.RowGap, V.LabelHeight, V.ChipPaddingX
	local buttonColor: Color3, buttonAlpha: number = look("Button"), look("ButtonTransparency")
	local C = {} :: Chrome
	C.round = UDim.new(0.5, 0)

	function C.corner(inst: GuiObject, radius: UDim)
		local c = Instance.new("UICorner")
		c.CornerRadius = radius
		c.Parent = inst
	end
	function C.padding(inst: Instance, left: number, right: number, top: number, bottom: number)
		local p = Instance.new("UIPadding")
		p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom =
			UDim.new(0, left), UDim.new(0, right), UDim.new(0, top), UDim.new(0, bottom)
		p.Parent = inst
	end
	function C.vertical(parent: Instance, gap: number): UIListLayout
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Vertical
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Padding = UDim.new(0, gap)
		l.Parent = parent
		return l
	end
	function C.frame(parent: Instance, size: UDim2, name: string?): Frame
		local f = Instance.new("Frame")
		f.Name = if name ~= nil then name else f.ClassName
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Size = size
		f.Parent = parent
		return f
	end
	function C.scroller(parent: Instance, name: string, inset: number?): ScrollingFrame
		local s = Instance.new("ScrollingFrame")
		s.Name = name
		s.BackgroundTransparency = 1
		s.BorderSizePixel = 0
		s.CanvasSize = UDim2.new()
		s.AutomaticCanvasSize = Enum.AutomaticSize.Y
		s.ScrollingDirection = Enum.ScrollingDirection.Y
		s.ScrollBarThickness = 0
		s.ScrollBarImageColor3 = look("RingRest")
		s.ScrollBarImageTransparency = look("RingRestTransparency")
		s.Parent = parent
		local side = if inset ~= nil then inset else 0
		if side > 0 then
			s.Position = UDim2.fromOffset(-side, 0)
			s.Size = UDim2.new(1, 2 * side, 0, 0)
		end
		C.padding(s, side, side + rowGap, 0, 0) -- the scroll bar stands in the RowGap margin, never over a chip
		local l = C.vertical(s, rowGap)
		if side > 0 then
			l.HorizontalAlignment = Enum.HorizontalAlignment.Center
		end
		local function updateBar()
			s.ScrollBarThickness = if l.AbsoluteContentSize.Y > s.AbsoluteSize.Y then ringWidth else 0
		end
		connections[#connections + 1] = l:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateBar)
		connections[#connections + 1] = s:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateBar)
		return s
	end
	function C.label(parent: Instance, text: string, size: string, role: string, side: Enum.TextXAlignment?): TextLabel
		local t = HudText.new(LABEL, parent, { text = text, size = size, role = role })
		t.Size = UDim2.fromScale(1, 1)
		t.TextXAlignment = if side ~= nil then side else Enum.TextXAlignment.Left
		t.TextTruncate = Enum.TextTruncate.AtEnd
		return t
	end
	function C.note(parent: Instance, words: string)
		local t =
			HudText.new(LABEL, parent, { text = words, size = MenuChrome.Size.Label, role = MenuChrome.Role.Secondary })
		t.Size = UDim2.new(1, 0, 0, labelH)
		t.TextXAlignment = Enum.TextXAlignment.Left
	end
	function C.clearList(s: ScrollingFrame)
		for _, child in s:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end
	function C.chip(parent: Instance, text: string, size: UDim2): Chip
		local button = HudText.new(BUTTON, nil, { text = text }) :: TextButton
		button.Size = size
		button.BackgroundColor3 = buttonColor
		button.BackgroundTransparency = buttonAlpha
		button.BorderSizePixel = 0
		C.corner(button, C.round)
		C.padding(button, chipPadX, chipPadX, 0, 0)
		local ring = HudText.ring(button, MenuChrome.Ring.Rest)
		button.Parent = parent
		local function set(state: string)
			HudText.ringRole(ring, state)
			HudText.role(button, chipRole(state))
		end
		set(MenuChrome.Ring.Rest)
		return { button = button, ring = ring, set = set }
	end
	return C
end

return table.freeze(MenuChrome)
