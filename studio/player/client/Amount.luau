--!strict
-- A MOON amount on screen (brief 61 item 171; README section 30): words holding AmountRules' marked amounts drawn
-- as one run, each amount the coin (Kit.Display.MoonCoinImage, an ImageLabel named AmountName, its accessible name) at the
-- capital height on the baseline, in the words' own colour, then its figure; until MoonCoinImage holds an id, the words
-- with MOON written out. The run's screen space is AmountRules.layout's: every piece stands at its x, the run as
-- wide as the layout claims (each piece measured by HudText.width, which yields, so a run is laid out at once on the
-- HUD face's measured advances, HudFontMetrics, the model every column of amounts is sized from, and again once
-- measured, whether or not the run is parented by then).
--   Amount.new(parent?, words, look) -> Amount   a run at look.size (a HudText.Size name) in look.role (a
--       HudText.Role name), scaled by look.scale (HudText.scale's; default 1); its root a clear Frame the run's width
--       and one line tall (you set Position, AnchorPoint and LayoutOrder; the root's Size is the run's)
--   amount.set(words)             new words, laid out anew
--   amount.role(role, tween?)     its pieces' role (the coin takes the role's colour and transparency), faded over a
--                                 TweenInfo when given
--   amount.show(shown, tween?)    its pieces at their role's transparency or fully clear, faded over a TweenInfo
--   amount.destroy()              the run gone, its connections ended
--   Amount.iconShown() -> boolean   whether the coin shows (Kit.Display.MoonCoinImage holds an id)
--   Amount.Child.<c>              the names of a run (Run) and its words (Word)
--   Amount.into(host, words, look)   a text's words (a TextLabel or TextButton HudText made, at look.size and
--       look.role, a TextLook; at the host's own TextSize as HudText.scale left it): words with no amount, or any
--       words while there is no id, through HudText.text as their word form; otherwise the host's own text empty and
--       a run (named Child.Run) inside it where its words would stand (its TextXAlignment, or its left when it sizes
--       its width; centred down it, or at its top when it sizes its height; again as either changes). The coin
--       follows the host's colour and transparency as they change (HudText.role and HudText.show on the host, faded
--       or not), its words the host's role as HudText.role sets it.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.Amount. Mirror of studio/player/client/Amount.luau in the
-- project folder.
local TweenService = game:GetService("TweenService")

local HudFontMetrics = require("./HudFontMetrics")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local AmountRules = require("./AmountRules")

local Amount = {}

Amount.Child = table.freeze({ Run = "Amount", Word = "Word" })
local CHILD = Amount.Child

-- the Kit.Display values a run reads (ReplicatedStorage.DalbitDisplay's attributes)
local KIT = table.freeze({
	Icon = "MoonCoinImage",
	Name = "AmountName",
	CapHeight = "HudFontCapHeight",
	Descent = "HudFontDescent",
	Space = "HudFontSpace",
	TightGap = "TightGap",
	CoinMin = "CoinMin",
	SizeSuffix = "TextSize", -- a HudText size's px: Kit.Display's <Size>TextSize
})
-- HudText's own attributes on a text it made (its role as HudText.role last set it)
local HUDTEXT = table.freeze({ Role = "HudTextRole" })

-- a text's look: its HudText size and role (MoonType.Look's shape)
export type TextLook = { size: HudNames.TextSizeName, role: HudNames.TextRole }
-- a run's look: a text look at a scale
export type Look = { size: HudNames.TextSizeName, role: HudNames.TextRole, scale: number? }
export type Amount = {
	root: Frame,
	set: (words: string) -> (),
	role: (role: HudNames.TextRole, tween: TweenInfo?) -> (),
	show: (shown: boolean, tween: TweenInfo?) -> (),
	destroy: () -> (),
}

local KIND = AmountRules.Kind
local LEFT, CENTRE, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local ANCHOR_X: { [Enum.TextXAlignment]: number } = { [LEFT] = 0, [CENTRE] = 0.5, [RIGHT] = 1 }

local function display(): AmountRules.Display
	return {
		HudFontCapHeight = HudLook.number(KIT.CapHeight),
		HudFontDescent = HudLook.number(KIT.Descent),
		HudFontSpace = HudLook.number(KIT.Space),
		TightGap = HudLook.number(KIT.TightGap),
		CoinMin = HudLook.number(KIT.CoinMin),
	}
end

-- whether the coin shows: its id is set
function Amount.iconShown(): boolean
	return HudLook.text(KIT.Icon) ~= ""
end

local function tweenOr(inst: Instance, props: { [string]: any }, tween: TweenInfo?, apply: () -> ())
	if tween ~= nil then
		TweenService:Create(inst, tween, props):Play()
	else
		apply()
	end
end

function Amount.new(parent: Instance?, words: string, look: Look): Amount
	local scale = if look.scale ~= nil then look.scale else 1
	local px = HudLook.number(look.size .. KIT.SizeSuffix) * scale
	local m = AmountRules.metrics(px, display())
	local root = Instance.new("Frame")
	root.Name = CHILD.Run
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(0, px)
	local role: HudNames.TextRole = look.role
	local texts: { TextLabel } = {}
	local icons: { ImageLabel } = {}
	local drawn = 0 -- the words' draw count: a measure that ends after a newer draw is dropped

	local function iconLook(i: ImageLabel)
		local colour, alpha = HudLook.textLook(role)
		i.ImageColor3 = colour
		i.ImageTransparency = alpha
	end
	local function place(layout: AmountRules.Layout)
		local t, c = 0, 0
		for _, item in layout.items do
			if item.kind == KIND.Word then
				t += 1
				texts[t].Position = UDim2.fromOffset(item.x, 0)
				texts[t].Size = UDim2.fromOffset(math.ceil(item.w), px)
			elseif item.kind == KIND.Icon then
				c += 1
				icons[c].Position = UDim2.fromOffset(item.x, m.top)
			end
		end
		root.Size = UDim2.fromOffset(layout.width, layout.height)
	end
	local function clear()
		for _, t in texts do
			t:Destroy()
		end
		for _, i in icons do
			i:Destroy()
		end
		table.clear(texts)
		table.clear(icons)
	end
	local amount = {} :: Amount
	amount.root = root
	function amount.set(newWords: string)
		drawn += 1
		local mine = drawn
		clear()
		local shown = Amount.iconShown()
		local estimate = function(s: string): number
			return HudFontMetrics.width(HudText.upper(s), px)
		end
		local layout = AmountRules.layout(newWords, shown, estimate, m)
		for _, item in layout.items do
			if item.kind == KIND.Word then
				local made: HudText.Options = { text = item.text, size = look.size, role = role }
				local t: TextLabel = HudText.new("TextLabel", nil, made)
				t.Name = CHILD.Word
				if scale ~= 1 then
					HudText.scale(t, scale)
				end
				t.TextXAlignment = LEFT
				t.Parent = root
				table.insert(texts, t)
			elseif item.kind == KIND.Icon then
				local i = Instance.new("ImageLabel")
				i.Name = HudLook.text(KIT.Name)
				i.BackgroundTransparency = 1
				i.Image = HudLook.text(KIT.Icon)
				i.Size = UDim2.fromOffset(m.icon, m.icon)
				iconLook(i)
				i.Parent = root
				table.insert(icons, i)
			end
		end
		place(layout)
		task.spawn(function()
			local measured = AmountRules.layout(newWords, shown, function(s: string): number
				return HudText.width(s, look.size) * scale
			end, m)
			if mine == drawn then -- a newer draw, or the run's destroy, drops this measure
				place(measured)
			end
		end)
	end
	function amount.role(newRole: HudNames.TextRole, tween: TweenInfo?)
		role = newRole
		for _, t in texts do
			HudText.role(t, newRole, tween)
		end
		local colour, alpha = HudLook.textLook(newRole)
		for _, i in icons do
			tweenOr(i, { ImageColor3 = colour, ImageTransparency = alpha }, tween, function()
				iconLook(i)
			end)
		end
	end
	function amount.show(shown: boolean, tween: TweenInfo?)
		for _, t in texts do
			HudText.show(t, shown, tween)
		end
		local _, alpha = HudLook.textLook(role)
		local target = if shown then alpha else 1
		for _, i in icons do
			tweenOr(i, { ImageTransparency = target }, tween, function()
				i.ImageTransparency = target
			end)
		end
	end
	function amount.destroy()
		drawn += 1
		root:Destroy()
	end
	amount.set(words)
	root.Parent = parent
	return amount
end

-- the host's properties the coin follows
local PROP = table.freeze({
	Colour = "TextColor3",
	Transparency = "TextTransparency",
	Align = "TextXAlignment",
	AutoSize = "AutomaticSize",
})

-- every coin in a run
local function eachIcon(root: Frame, fn: (ImageLabel) -> ())
	for _, i in root:GetChildren() do
		if i:IsA("ImageLabel") then
			fn(i)
		end
	end
end

function Amount.into(host: TextLabel | TextButton, words: string, look: TextLook)
	local old = host:FindFirstChild(CHILD.Run)
	if old ~= nil then
		old:Destroy()
	end
	if not Amount.iconShown() or not AmountRules.has(words) then
		HudText.text(host, AmountRules.plain(words))
		return
	end
	HudText.text(host, "")
	local roleNow = host:GetAttribute(HUDTEXT.Role)
	local amount = Amount.new(nil, words, {
		size = look.size,
		role = if type(roleNow) == "string" then roleNow :: HudNames.TextRole else look.role,
		scale = host.TextSize / HudLook.number(look.size .. KIT.SizeSuffix),
	})
	local root = amount.root
	-- where the host's words would stand: its alignment's side, or its left while it sizes itself to the run
	local function anchor()
		local auto = host.AutomaticSize
		local ax = if auto == Enum.AutomaticSize.X or auto == Enum.AutomaticSize.XY
			then 0
			else ANCHOR_X[host.TextXAlignment]
		local ay = if auto == Enum.AutomaticSize.Y or auto == Enum.AutomaticSize.XY then 0 else 0.5
		root.AnchorPoint = Vector2.new(ax, ay)
		root.Position = UDim2.fromScale(ax, ay)
	end
	anchor()
	-- the host's signals, ended with the run (a later into, or the host destroyed)
	local connections = {
		host:GetPropertyChangedSignal(PROP.Align):Connect(anchor),
		host:GetPropertyChangedSignal(PROP.AutoSize):Connect(anchor),
		host:GetAttributeChangedSignal(HUDTEXT.Role):Connect(function()
			local r = host:GetAttribute(HUDTEXT.Role)
			if type(r) == "string" then
				amount.role(r :: HudNames.TextRole)
			end
		end),
		host:GetPropertyChangedSignal(PROP.Transparency):Connect(function()
			eachIcon(root, function(i)
				i.ImageTransparency = host.TextTransparency
			end)
		end),
		host:GetPropertyChangedSignal(PROP.Colour):Connect(function()
			eachIcon(root, function(i)
				i.ImageColor3 = host.TextColor3
			end)
		end),
	}
	root.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
	root.Parent = host
end

return table.freeze(Amount)
