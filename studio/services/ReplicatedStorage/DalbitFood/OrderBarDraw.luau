--!strict
-- The ORDER bar's and YOUR ORDERS' drawing seam (brief 36 panel 10; ReplicatedStorage.DalbitFood.OrderBar and
-- MenuOrders draw through it): the one place these parts reach for a drawn component, so the shared HUD components
-- (ReplicatedStorage.DalbitPlayer's HudChips and HudLines, b3's) replace the stand-ins here alone.
--   bar.footer(parent, text) -> MenuChrome.Chip   a footer button across its row: a MenuChrome chip (HudChips.chip's
--                                    Footer kind replaces it)
--   bar.rail(parent) -> Rail         a counter's progress rail across `parent`, OrderRailHeight tall: a track in
--                                    Kit.Display's RailFillTransparency over Led with a Hairline border in
--                                    RailBorderTransparency, and a lit Led fill (TextPrimaryTransparency) from its
--                                    left (rail.set(fraction))
--   rows.row(parent, height) -> Row  an open order's line, `height` tall across `parent`: a plain frame, row.lit(on) a
--                                    no-op (HudLines.highlight's row and HudLines.lit replace them: its 8% fill)
--   OrderBarDraw.bar(deps) -> Bar    deps: chrome (MenuChrome), V (Kit.Food.Menu), look (a Kit.Display value by name)
--   OrderBarDraw.rows(chrome) -> Rows
-- ModuleScript at ReplicatedStorage.DalbitFood.OrderBarDraw. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/OrderBarDraw.luau in the project folder.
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

export type Rail = { root: Frame, set: (fraction: number) -> () }
export type Row = { root: Frame, lit: (on: boolean) -> () }
export type Bar = {
	footer: (parent: Instance, text: string) -> MenuChrome.Chip,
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

	local function footer(parent: Instance, text: string): MenuChrome.Chip
		return chrome.chip(parent, text, UDim2.new(1, 0, 0, V.ChipHeight))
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

function OrderBarDraw.rows(chrome: MenuChrome.Chrome): Rows
	local function row(parent: Instance, height: number): Row
		local frame = chrome.frame(parent, UDim2.new(1, 0, 0, height))
		local function lit(_on: boolean) end
		return { root = frame, lit = lit }
	end
	return { row = row }
end

return table.freeze(OrderBarDraw)
