--!strict
-- The switch card on this client's screen (brief 22 items 29 and 38; brief 36 panel 12): a glass panel at the bottom
-- centre (Kit.Food.Place.CardBottom up), its question (MessageTextSize) over two equal choices (PlaceWords.cardSize):
-- the yes lit as primary (SWITCH or JOIN, answer 9), the keep in the grey cancel fill. PlaceClient decides when it
-- shows and what a choice does; this module draws it. It scales with the HUD (SettingsRules.scale of the viewport).
-- The drawing seam: the two choices come from the dependency `choice` (the shared chips, ReplicatedStorage.DalbitPlayer.
-- HudChips, once they are wired in; PlaceCard.standIn draws today's flush chips with their rings until then).
--
--   PlaceCard.new(playerGui, kit, deps) -> Card   deps: HudText, SettingsRules, choice (a Choice), onYes, onKeep
--   card.show(words)                  the card for PlaceWords.Card `words`, sized and shown
--   card.hide()                       hides it
--   card.destroy()                    removes it and its connections
--   PlaceCard.standIn(HudText, D) -> Choice   today's chips: the yes a flush chip with its lit ring and lit word, the
--                                     keep the cancel fill (Kit.Display.CancelFillTransparency over Led) once Kit has it,
--                                     else the button face with its resting ring
-- A Choice is (parent, kind, onActivated) -> Handle: kind one of PlaceCard.KIND (Yes, Keep); a Handle is { root, text }.
-- Values: Kit.Food.Place (CardBottom, DisplayOrder, AskHeight), Kit.Display (PanelPadding, SectionGap, RowGap,
-- ChipHeight, CornerRadius, ReferenceHeight, Button, ButtonTransparency, Led, CancelFillTransparency).
-- ModuleScript at ReplicatedStorage.DalbitFood.PlaceCard. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PlaceCard.luau in the project folder.
local PlaceWords = require("./PlaceWords")
local Scope = require("./Scope")

local PlaceCard = {}

export type Kind = "Yes" | "Keep"
export type Handle = { root: GuiButton, text: (string) -> () }
export type Choice = (parent: Instance, kind: Kind, onActivated: () -> ()) -> Handle
export type Deps = {
	HudText: any,
	SettingsRules: any,
	choice: Choice,
	onYes: () -> (),
	onKeep: () -> (),
}
export type Card = { show: (PlaceWords.Card) -> (), hide: () -> (), destroy: () -> () }

PlaceCard.KIND = table.freeze({ Yes = "Yes" :: Kind, Keep = "Keep" :: Kind })
local KIND = PlaceCard.KIND

local GUI_NAME, CARD_NAME, ROW_NAME = "DalbitPlaceCard", "Card", "Buttons"
local CENTRE = 0.5
local ROUND = UDim.new(CENTRE, 0)

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

function PlaceCard.standIn(HudText: any, D: any): Choice
	return function(parent: Instance, kind: Kind, onActivated: () -> ()): Handle
		local lit = kind == KIND.Yes
		local button = HudText.new(
			"TextButton",
			parent,
			{ text = "", role = if lit then HudText.Role.Primary else HudText.Role.Secondary }
		) :: TextButton
		local cancel = not lit and type(D.CancelFillTransparency) == "number"
		button.BackgroundColor3 = if cancel then D.Led else D.Button
		button.BackgroundTransparency = if cancel then D.CancelFillTransparency else D.ButtonTransparency
		button.BorderSizePixel = 0
		button.AutoButtonColor = false
		corner(button, ROUND)
		HudText.ring(button, if lit then HudText.RingRole.Lit else HudText.RingRole.Rest)
		-- the button's own signal: it goes with the button
		button.Activated:Connect(onActivated)
		return {
			root = button,
			text = function(text: string)
				HudText.text(button, text)
			end,
		}
	end
end

function PlaceCard.new(playerGui: Instance, kit: any, deps: Deps): Card
	local P, D, HudText = kit.Food.Place, kit.Display, deps.HudText
	local scope = Scope.new()
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = P.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	scope:add(gui)
	local card = Instance.new("Frame")
	card.Name = CARD_NAME
	card.AnchorPoint = Vector2.new(CENTRE, 1)
	card.Visible = false
	HudText.plate(card, HudText.PlateRole.Panel)
	corner(card, UDim.new(0, D.CornerRadius))
	card.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local ask = HudText.new("TextLabel", card, { text = "", size = HudText.Size.Message, role = HudText.Role.Primary })
	ask.TextXAlignment = Enum.TextXAlignment.Left
	ask.Position = UDim2.fromOffset(D.PanelPadding, D.PanelPadding)
	local row = Instance.new("Frame")
	row.Name = ROW_NAME
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Parent = card
	local yes = deps.choice(row, KIND.Yes, deps.onYes)
	local keep = deps.choice(row, KIND.Keep, deps.onKeep)
	gui.Parent = playerGui

	local function place()
		local camera = workspace.CurrentCamera
		local s = deps.SettingsRules.scale(if camera ~= nil then camera.ViewportSize.Y else D.ReferenceHeight, D)
		scale.Scale = s
		card.Position = UDim2.new(CENTRE, 0, 1, -P.CardBottom * s)
	end
	scope:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))

	local function measure(text: string, which: PlaceWords.Text): number
		return HudText.width(text, if which == PlaceWords.TEXT.Ask then HudText.Size.Message else HudText.Size.Chip)
	end

	local handle = {} :: Card
	function handle.show(words: PlaceWords.Card)
		local z = PlaceWords.cardSize(words, measure, P, D)
		HudText.text(ask, words.ask)
		yes.text(words.yes)
		keep.text(words.keep)
		ask.Size = UDim2.fromOffset(z.inner, z.askH)
		row.Position = UDim2.fromOffset(D.PanelPadding, D.PanelPadding + z.askH + D.SectionGap)
		row.Size = UDim2.fromOffset(z.inner, D.ChipHeight)
		yes.root.Size = UDim2.fromOffset(z.buttonW, D.ChipHeight)
		keep.root.Size = UDim2.fromOffset(z.buttonW, D.ChipHeight)
		keep.root.Position = UDim2.fromOffset(z.buttonW + D.RowGap, 0)
		card.Size = UDim2.fromOffset(z.w, z.h)
		place()
		card.Visible = true
	end
	function handle.hide()
		card.Visible = false
	end
	function handle.destroy()
		scope:clean()
	end
	place()
	return handle
end

return PlaceCard
