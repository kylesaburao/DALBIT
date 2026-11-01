--!strict
-- The ORDER bar's and YOUR ORDERS' drawing seam (brief 36 panel 10; ReplicatedStorage.DalbitFood.OrderBar and
-- MenuOrders draw through it): the one place these parts reach for a drawn component (ReplicatedStorage.DalbitPlayer's
-- HudChips and HudLines, b3's shared components).
--   bar.footer(parent, text) -> Footer   a footer button across its row (HudChips.chip's Footer kind): footer.button,
--                                    footer.set(ring role) in MenuChrome's ring roles (Rest, Lit, Disabled: the chip's
--                                    Rest, Lit, Unavailable) and footer.text(words)
--   bar.rail(parent) -> Rail         a counter's progress rail across `parent`, OrderRailHeight tall: a track in
--                                    Kit.Display's RailFillTransparency over Led with a Hairline border in
--                                    RailBorderTransparency, and a lit Led fill (TextPrimaryTransparency) from its
--                                    left (rail.set(fraction))
--   rows.row(parent, height) -> Row  an open order's line, `height` tall across `parent`: HudLines.highlight's row (its
--                                    padding and side margin built in, so its text keeps the panel's text edge), clear
--                                    until row.lit(true) gives it the 8% fill (HudLines.lit)
--   OrderBarDraw.bar(deps) -> Bar    deps: chrome (MenuChrome), V (Kit.Food.Menu), look (a Kit.Display value by name)
--   OrderBarDraw.rows(chrome) -> Rows
-- ModuleScript at ReplicatedStorage.DalbitFood.OrderBarDraw. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderBarDraw.luau in the project folder.
local HudChips = require("../DalbitPlayer/HudChips")
local HudLines = require("../DalbitPlayer/HudLines")
local HudNames = require("../DalbitPlayer/HudNames")
local MenuChrome = require("./MenuChrome")

local OrderBarDraw = {}

-- the Kit.Display values a rail reads
local LOOK = table.freeze({
	Led = "Led",
	Lit = "TextPrimaryTransparency",
	Fill = "RailFillTransparency",
	Border = "RailBorderTransparency",
	Hairline = "Hairline",
})
local NAMES = table.freeze({ Rail = "Rail", Fill = "Fill" })
-- a chip state for each MenuChrome ring role the panel sets
local STATE_OF: { [string]: HudNames.State } = table.freeze({
	[MenuChrome.Ring.Rest] = HudNames.State.Rest,
	[MenuChrome.Ring.Lit] = HudNames.State.Lit,
	[MenuChrome.Ring.Disabled] = HudNames.State.Unavailable,
})

export type Rail = { root: Frame, set: (fraction: number) -> () }
export type Row = { root: Frame, lit: (on: boolean) -> () }
export type Footer = {
	button: TextButton,
	set: (role: string) -> (),
	text: (words: string) -> (),
}
export type Bar = {
	footer: (parent: Instance, text: string) -> Footer,
	rail: (parent: Instance) -> Rail,
}
export type Rows = { row: (parent: Instance, height: number) -> Row }
export type BarDeps = { chrome: MenuChrome.Chrome, V: any, look: (name: string) -> any }

function OrderBarDraw.bar(deps: BarDeps): Bar
	local chrome, V, look = deps.chrome, deps.V, deps.look
	local led: Color3?, litAlpha: number?, fillAlpha: number?, borderAlpha: number?, hairline: number? =
		look(LOOK.Led), look(LOOK.Lit), look(LOOK.Fill), look(LOOK.Border), look(LOOK.Hairline)
	if led == nil or litAlpha == nil or fillAlpha == nil or borderAlpha == nil or hairline == nil then
		warn(
			"OrderBarDraw: Kit.Display has no rail look yet (Led, RailFillTransparency, RailBorderTransparency, "
				.. "Hairline); the counters' rails stay hidden"
		)
	end

	local function footer(parent: Instance, text: string): Footer
		local chip = HudChips.chip(parent, { text = text, kind = HudNames.ChipKind.Footer })
		return {
			button = chip.root,
			set = function(role: string)
				local state = STATE_OF[role]
				if state ~= nil then
					HudChips.state(chip, state :: HudNames.State)
				else
					warn("OrderBarDraw: " .. tostring(role) .. " is not a ring role; the footer keeps its state")
				end
			end,
			text = function(words: string)
				HudChips.text(chip, words)
			end,
		}
	end

	local function rail(parent: Instance): Rail
		local track = chrome.frame(parent, UDim2.new(1, 0, 0, V.OrderRailHeight), NAMES.Rail)
		local fill = chrome.frame(track, UDim2.fromScale(0, 1), NAMES.Fill)
		chrome.corner(track, chrome.round)
		chrome.corner(fill, chrome.round)
		if led ~= nil and litAlpha ~= nil and fillAlpha ~= nil and borderAlpha ~= nil and hairline ~= nil then
			track.BackgroundColor3, track.BackgroundTransparency = led, fillAlpha
			fill.BackgroundColor3, fill.BackgroundTransparency = led, litAlpha
			local border = Instance.new("UIStroke")
			border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			border.Color, border.Transparency, border.Thickness = led, borderAlpha, hairline
			border.Parent = track
		else
			track.Visible = false
		end
		local function set(fraction: number)
			fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		end
		return { root = track, set = set }
	end

	return { footer = footer, rail = rail }
end

function OrderBarDraw.rows(_chrome: MenuChrome.Chrome): Rows
	local function row(parent: Instance, height: number): Row
		local frame = HudLines.highlight(parent)
		frame.AutomaticSize = Enum.AutomaticSize.None
		frame.Size = UDim2.new(frame.Size.X, UDim.new(0, height))
		HudLines.lit(frame, false)
		local function lit(on: boolean)
			HudLines.lit(frame, on)
		end
		return { root = frame, lit = lit }
	end
	return { row = row }
end

return table.freeze(OrderBarDraw)
