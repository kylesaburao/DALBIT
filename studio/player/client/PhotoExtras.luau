--!strict
-- Owns the local camera effects and the shot layer. Choice pages read the
-- same ordered configuration. Only an eligible player can apply a choice.
local Photo = require("./PhotoSheet")
local Sheet = require("./MoonSheet")
local Fusion = require("../Packages/Fusion")
local Props = require("./HudProps")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local PhotoExtrasRules = require("./PhotoExtrasRules")
local PhotoNames = require("./PhotoNames")
local WARN = "DalbitPlayer.PhotoExtras: "
local A, LOOK, INST = PhotoNames.Attr, PhotoNames.Look, PhotoNames.Inst
local PhotoExtras = {}
export type Context = {
	player: Player,
	config: Instance, -- ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode)
	display: Instance, -- ReplicatedStorage.DalbitDisplay
	loadingName: string, -- the child of display carrying Kit.Loading (PlaceNames.DisplayLoading)
	gui: ScreenGui, -- photo mode's own: the shot layer goes in it
}
export type Extras = {
	holder: () -> boolean,
	stamped: () -> boolean,
	stamp: () -> (),
	choices: (boolean, () -> (), () -> ()) -> Sheet.Page,
	enter: (camera: Camera) -> (),
	leave: () -> (),
	scale: (s: number) -> (),
	destroy: () -> (),
}

-- an entry of Filters or Frames: Look's values and its chip's words
type Entry = PhotoExtrasRules.Look & { Chip: string }

-- one entry from its child Configuration's attributes
local function entryOf(child: Instance): Entry
	local function attr(name: string): any
		return child:GetAttribute(name)
	end
	return {
		Chip = attr(LOOK.Chip),
		Order = attr(LOOK.Order),
		Brightness = attr(LOOK.Brightness),
		Contrast = attr(LOOK.Contrast),
		Saturation = attr(LOOK.Saturation),
		Tint = attr(LOOK.Tint),
		BloomIntensity = attr(LOOK.BloomIntensity),
		BloomSize = attr(LOOK.BloomSize),
		BloomThreshold = attr(LOOK.BloomThreshold),
	}
end

-- the entries of the child Configuration `name` of `config`, by id; none (warned) when it is missing
local function entries(config: Instance, name: string): { [string]: Entry }
	local out: { [string]: Entry } = {}
	local folder = config:FindFirstChild(name)
	if folder == nil then
		warn(WARN .. name .. " is not published by Kit.PhotoMode, so its choices are empty")
		return out
	end
	for _, child in folder:GetChildren() do
		out[child.Name] = entryOf(child)
	end
	return out
end

-- each id's Order, for PhotoExtrasRules.ordered
local function orders(from: { [string]: Entry }): { [string]: number }
	local out: { [string]: number } = {}
	for id, entry in from do
		out[id] = entry.Order
	end
	return out
end

function PhotoExtras.new(ctx: Context): Extras
	local scope = Fusion.scoped(Fusion)
	local config, player = ctx.config, ctx.player
	local function cfg(name: string): any
		return config:GetAttribute(name)
	end
	local passAttribute: string, staffAttribute: string = cfg(A.PassAttribute), cfg(A.StaffAttribute)
	local filters, frames = entries(config, A.Filters), entries(config, A.Frames)
	local geometry: PhotoExtrasRules.FrameGeometry = {
		FrameCardInset = cfg(A.FrameCardInset),
		FrameStrip = cfg(A.FrameStrip),
		FrameHoles = cfg(A.FrameHoles),
		FrameHoleHeight = cfg(A.FrameHoleHeight),
		FrameHoleWidth = cfg(A.FrameHoleWidth),
		FrameHoleRadius = cfg(A.FrameHoleRadius),
		FrameInstantSide = cfg(A.FrameInstantSide),
		FrameInstantBottom = cfg(A.FrameInstantBottom),
		FrameBorder = cfg(A.FrameBorder),
	}

	-- the choices, kept between photo mode's turns
	local filter: string? = nil
	local frame: string? = nil
	local stampOn = false
	local camera: Camera? = nil -- the camera photo mode flies; nil when it is off
	local hudScale = 1
	-- ------------------------------------------------------------ the shot layer
	local shot = scope:New("Frame")({
		Name = INST.Shot,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		Visible = false,
		Parent = ctx.gui,
	}) :: Frame
	local frameBox =
		scope:New("Frame")({ Parent = shot, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }) :: Frame
	local partsScope: Props.Scope? = nil
	local function clearParts()
		if partsScope ~= nil then
			Fusion.doCleanup(partsScope)
			partsScope = nil
		end
	end
	table.insert(scope, clearParts)
	local ink: Color3, paper: Color3 = cfg(A.FrameInk), cfg(A.FramePaper)
	local function drawPart(inner: Props.Scope, p: PhotoExtrasRules.Part)
		local f = inner:New("Frame")({}) :: Frame
		f.BorderSizePixel = 0
		f.Position = UDim2.fromScale(p.x, p.y)
		f.Size = UDim2.fromScale(p.w, p.h)
		local colour = if p.fill == "Ink" then ink else paper
		if p.outline then
			f.BackgroundTransparency = 1
			HudLook.stroke(f, colour, 0, cfg(A.FrameCardStroke) * hudScale)
			HudLook.corner(f, cfg(A.FrameCardRadius) * hudScale)
		else
			f.BackgroundColor3 = colour
			if p.radius > 0 then
				inner:New("UICorner")({ CornerRadius = UDim.new(p.radius, 0), Parent = f })
			end
		end
		f.Parent = frameBox
	end

	local stamp = scope:New("Frame")({
		Name = INST.Stamp,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		Visible = false,
	}) :: Frame
	local padY = UDim.new(0, cfg(A.StampGap))
	local padX = UDim.new(0, cfg(A.ChipPaddingX))
	scope:New("UIListLayout")({
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = padY,
		Parent = stamp,
	})
	scope:New("UIPadding")({
		PaddingLeft = padX,
		PaddingRight = padX,
		PaddingTop = padY,
		PaddingBottom = padY,
		Parent = stamp,
	})
	HudText.plate(stamp, HudText.PlateRole.Panel)
	HudLook.corner(stamp, cfg(A.CornerRadius))
	local stampScale = scope:New("UIScale")({ Parent = stamp }) :: UIScale

	local loading = ctx.display:FindFirstChild(ctx.loadingName)
	local lines = {
		{ key = PhotoNames.Loading.Korean, size = A.StampKoreanSize },
		{ key = PhotoNames.Loading.Latin, size = A.StampLatinSize },
	}
	if loading == nil then
		warn(WARN .. "the loading screen's wordmark source " .. ctx.loadingName .. " is missing, so the stamp is empty")
	else
		for order, line in lines do
			local word = loading:GetAttribute(line.key)
			if type(word) ~= "string" then
				warn(WARN .. "the wordmark has no " .. line.key .. " line")
			else
				local t =
					HudText.new("TextLabel", nil, { text = word, size = cfg(line.size), role = HudText.Role.Primary })
				t.LayoutOrder = order
				t.AutomaticSize = Enum.AutomaticSize.XY
				t.Size = UDim2.new()
				t.Parent = stamp
			end
		end
	end
	stamp.Parent = shot

	-- ------------------------------------------------------------ what shows
	local function holder(): boolean
		return PhotoExtrasRules.holds(player:GetAttribute(passAttribute), player:GetAttribute(staffAttribute))
	end

	-- the filter's effects under the camera, replaced on every change
	local function clearEffects(cam: Camera)
		for _, name in { INST.Effect, INST.Bloom } do
			local old = cam:FindFirstChild(name)
			if old ~= nil then
				old:Destroy()
			end
		end
	end
	local function drawFilter(show: boolean)
		local cam = camera
		if cam == nil then
			return
		end
		clearEffects(cam)
		local look = if filter ~= nil then filters[filter] else nil
		if look == nil or not show then
			return
		end
		local fx = PhotoExtrasRules.effects(look, Color3.new(1, 1, 1))
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = INST.Effect
		cc.Brightness, cc.Contrast = fx.correction.Brightness, fx.correction.Contrast
		cc.Saturation, cc.TintColor = fx.correction.Saturation, fx.correction.TintColor
		cc.Parent = cam
		if fx.bloom ~= nil then
			local bloom = Instance.new("BloomEffect")
			bloom.Name = INST.Bloom
			bloom.Intensity, bloom.Size, bloom.Threshold = fx.bloom.Intensity, fx.bloom.Size, fx.bloom.Threshold
			bloom.Parent = cam
		end
	end

	local function aspect(): number
		local size = shot.AbsoluteSize
		return if size.Y > 0 then size.X / size.Y else 1
	end

	local function drawFrame(show: boolean)
		clearParts()
		stamp.Visible = show and stampOn
		local ratio = aspect()
		local right, bottom = PhotoExtrasRules.cornerInset(if show then frame else nil, geometry, ratio)
		local margin: number = cfg(A.StampMargin)
		stamp.Position = UDim2.new(1 - right, -margin * hudScale, 1 - bottom, -margin * hudScale)
		stampScale.Scale = hudScale
		if show and frame ~= nil then
			local parts = PhotoExtrasRules.frameParts(frame, geometry, ratio)
			if #parts == 0 then
				warn(WARN .. "frame " .. frame .. " has no rectangles in PhotoExtrasRules.frameParts")
			end
			local inner: Props.Scope = Fusion.scoped(Fusion)
			partsScope = inner
			for _, p in parts do
				drawPart(inner, p)
			end
		end
	end

	local function apply()
		local on = camera ~= nil
		shot.Visible = on
		drawFilter(on and holder())
		drawFrame(on and holder())
	end
	local function choices(isFilter: boolean, back: () -> (), preview: () -> ()): Sheet.Page
		local source = if isFilter then filters else frames
		local options: { Photo.Option } = {}
		for _, id in PhotoExtrasRules.ordered(orders(source)) do
			table.insert(options, { id = id, word = source[id].Chip })
		end
		return Photo.choices(
			cfg(if isFilter then A.FilterText else A.FrameText),
			options,
			if isFilter then filter else frame,
			function(value)
				if not holder() then
					back()
					return
				end
				if isFilter then
					filter = value
				else
					frame = value
				end
				apply()
				preview()
			end,
			back
		)
	end
	-- the pass arriving or going, and the screen's size, redraw
	table.insert(scope, player:GetAttributeChangedSignal(passAttribute):Connect(apply))
	table.insert(scope, player:GetAttributeChangedSignal(staffAttribute):Connect(apply))
	table.insert(
		scope,
		shot:GetPropertyChangedSignal(PhotoNames.Prop.AbsoluteSize):Connect(function()
			drawFrame(camera ~= nil and holder())
		end)
	)
	apply()
	return {
		holder = holder,
		choices = choices,
		stamped = function()
			return stampOn
		end,
		stamp = function()
			if holder() then
				stampOn = not stampOn
				apply()
			end
		end,
		enter = function(cam: Camera)
			camera = cam
			apply()
		end,
		leave = function()
			local was = camera
			camera = nil
			if was ~= nil then
				clearEffects(was)
			end
			apply()
		end,
		scale = function(s: number)
			if s ~= hudScale then
				hudScale = s
				drawFrame(camera ~= nil and holder())
			end
		end,
		destroy = function()
			Fusion.doCleanup(scope)
		end,
	}
end

return table.freeze(PhotoExtras)
