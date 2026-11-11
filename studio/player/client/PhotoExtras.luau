--!strict
-- Photo mode's extras on the photographing client (brief 61 item 33; README section 28): the FILTER row (six looks), the
-- FRAME row (four frames) and the STAMP chip, in the top plate, for the PHOTO EXTRAS pass. What is chosen (which look,
-- which frame, the stamp) is the rules' (PhotoExtrasRules); this draws it.
-- The rows. Two rows of HudChips (a label, then one chip per entry of Kit.PhotoMode.Filters or Frames in their Order,
-- the FRAME row ending with STAMP), each Control tall, RowGap apart, text through HudText. A chip is lit when it is the
-- one in use; a tap on the lit one turns it off. Without the pass (the player's PassAttribute or StaffAttribute not
-- true) every chip is Unavailable (dimmed), a pressable PHOTO EXTRAS chip with the price (PassRobuxName's attribute,
-- none when the store has no price) ends the FRAME row, and a tap on any chip calls requestPass.
-- The look. A filter is a ColorCorrectionEffect, with a BloomEffect where it has Bloom values, parented under the
-- camera photo mode flies (never Lighting): made on enter, replaced on a new choice, destroyed on leave. A frame and the
-- stamp are in the shot layer, a Frame in photo mode's own ScreenGui outside its overlay, so hiding the overlay for a
-- clean shot (a tap on empty screen) or the HUD (PhotoHold) leaves them in the shot. A frame is Frames, a UIStroke and
-- UICorners in shares of the screen, redrawn when the screen's size changes. The stamp is the loading screen's wordmark
-- (Kit.Loading's Korean over Latin line, read from Kit.Display's child Configuration PlaceNames.DisplayLoading) on a
-- panel plate in the bottom right corner, inside the frame's border.
-- Everything is on this client only.
-- API:
--   PhotoExtras.new(ctx) -> Extras: builds the rows into ctx.plate and the shot layer into ctx.gui
--   PhotoExtras.rowCount: the rows added to the plate (PhotoRules.topHeight's extraRows)
--   extras.enter(camera): photo mode is on, flying `camera`: the choices show
--   extras.leave(): off: the effects destroyed, the shot layer hidden (the choices are kept for next time)
--   extras.scale(s): the HUD scale (the stamp's, the frame's line)
--   extras.destroy(): ends the extras' connections and removes what it made
-- Values: ctx.config (Kit.PhotoMode as published); Names (PhotoNames). requestPass asks the profile server to prompt the
-- pass: ProfileState.send of BuyRobux (Kit.Store.Kinds.Pass, Kit.PhotoMode.PassKey), which the MOON panel's request
-- queue sends; a repeated tap sends again (the panel's queue spaces them and the store prompts once a purchase is open).
-- ProfileState is required on the first tap and only once the MOON Configuration is published (else one warning and no
-- request: the rows stay as they are).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoExtras. Mirror of studio/player/client/PhotoExtras.luau in the
-- project folder.
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local PhotoExtrasRules = require("./PhotoExtrasRules")
local PhotoNames = require("./PhotoNames")
local PlayerNames = require("./PlayerNames")

-- ProfileState waits for Moon.server's Configuration without a limit, so it is required only once that exists
type ProfileStateT = typeof(require("./ProfileState"))

local WARN = "DalbitPlayer.PhotoExtras: "
local A, LOOK, INST = PhotoNames.Attr, PhotoNames.Look, PhotoNames.Inst

local ROW_TEXTS = table.freeze({ A.FilterText, A.FrameText })

local PhotoExtras = {}
PhotoExtras.rowCount = #ROW_TEXTS

export type Context = {
	player: Player,
	config: Instance, -- ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode)
	display: Instance, -- ReplicatedStorage.DalbitDisplay
	loadingName: string, -- the child of display carrying Kit.Loading (PlaceNames.DisplayLoading)
	plate: Frame, -- the top plate: the rows go in it, from firstOrder
	firstOrder: number,
	gui: ScreenGui, -- photo mode's own: the shot layer goes in it
	rowHeight: number, -- a row's height (Kit.PhotoMode.KeyHeight)
	rowGap: number,
	controlSize: string, -- the rows' text size (HudText.Size.Control)
}
export type Extras = {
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
		warn(WARN .. name .. " is not published by Kit.PhotoMode, so its row has no chips")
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
	local scope = Scope.new()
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
	local warnedPass = false

	-- the purchase request: BuyRobux for the pass, through the profile client's request path
	local function requestPass()
		if script.Parent:FindFirstChild(PlayerNames.Config.Moon) == nil then
			if not warnedPass then
				warnedPass = true
				warn(WARN .. "the MOON panel's Configuration is not published: the PHOTO EXTRAS pass can't be bought")
			end
			return
		end
		local ProfileState: ProfileStateT = require("./ProfileState")
		ProfileState.send(Kit.Profile.Actions.BuyRobux, Kit.Store.Kinds.Pass, Kit.PhotoMode.PassKey)
	end

	-- ------------------------------------------------------------ the shot layer
	local shot = Instance.new("Frame")
	shot.Name = INST.Shot
	shot.BackgroundTransparency = 1
	shot.BorderSizePixel = 0
	shot.Size = UDim2.fromScale(1, 1)
	shot.ZIndex = 0 -- under the overlay (ZIndex 1), so the controls are never behind a frame
	shot.Visible = false
	shot.Parent = ctx.gui
	scope:add(shot)
	local frameBox = Instance.new("Frame")
	frameBox.BackgroundTransparency = 1
	frameBox.BorderSizePixel = 0
	frameBox.Size = UDim2.fromScale(1, 1)
	frameBox.Parent = shot

	local ink: Color3, paper: Color3 = cfg(A.FrameInk), cfg(A.FramePaper)
	local function drawPart(p: PhotoExtrasRules.Part)
		local f = Instance.new("Frame")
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
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(p.radius, 0)
				c.Parent = f
			end
		end
		f.Parent = frameBox
	end

	local stamp = Instance.new("Frame")
	stamp.Name = INST.Stamp
	stamp.BackgroundTransparency = 1
	stamp.BorderSizePixel = 0
	stamp.AnchorPoint = Vector2.new(1, 1)
	stamp.AutomaticSize = Enum.AutomaticSize.XY
	stamp.Visible = false
	local stampList = Instance.new("UIListLayout")
	stampList.SortOrder = Enum.SortOrder.LayoutOrder
	stampList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stampList.Padding = UDim.new(0, cfg(A.StampGap))
	stampList.Parent = stamp
	local stampPad = Instance.new("UIPadding")
	local padX: number = cfg(A.ChipPaddingX)
	stampPad.PaddingLeft, stampPad.PaddingRight = UDim.new(0, padX), UDim.new(0, padX)
	stampPad.PaddingTop, stampPad.PaddingBottom = UDim.new(0, cfg(A.StampGap)), UDim.new(0, cfg(A.StampGap))
	stampPad.Parent = stamp
	HudText.plate(stamp, HudText.PlateRole.Panel)
	HudLook.corner(stamp, cfg(A.CornerRadius))
	local stampScale = Instance.new("UIScale")
	stampScale.Parent = stamp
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
	local filterChips: { [string]: HudChips.Chip } = {}
	local frameChips: { [string]: HudChips.Chip } = {}
	local stampChip: HudChips.Chip? = nil
	local priceChip: HudChips.Chip? = nil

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
		frameBox:ClearAllChildren()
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
			for _, p in parts do
				drawPart(p)
			end
		end
	end

	-- every chip's state and every effect, for what is chosen and whether the player holds the pass
	local function apply()
		local holds = holder()
		local on = camera ~= nil
		for id, chip in filterChips do
			HudChips.state(chip, PhotoExtrasRules.chipState(holds, filter == id))
		end
		for id, chip in frameChips do
			HudChips.state(chip, PhotoExtrasRules.chipState(holds, frame == id))
		end
		if stampChip ~= nil then
			HudChips.state(stampChip, PhotoExtrasRules.chipState(holds, stampOn))
		end
		if priceChip ~= nil then
			priceChip.root.Visible = not holds
		end
		shot.Visible = on
		drawFilter(on and holds)
		drawFrame(on and holds)
	end

	-- ------------------------------------------------------------ the rows
	local function newRow(text: string, order: number): Frame
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.BorderSizePixel = 0
		row.Size = UDim2.fromOffset(0, ctx.rowHeight)
		row.AutomaticSize = Enum.AutomaticSize.X
		row.LayoutOrder = order
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, ctx.rowGap)
		list.Parent = row
		local label =
			HudText.new("TextLabel", row, { text = text, size = ctx.controlSize, role = HudText.Role.Secondary })
		label.Size = UDim2.fromOffset(cfg(A.LabelWidth), ctx.rowHeight)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.LayoutOrder = 0
		row.Parent = ctx.plate
		return row
	end

	local function newChip(row: Frame, text: string, order: number, onTap: () -> ()): HudChips.Chip
		local chip = HudChips.chip(row, {
			text = text,
			kind = HudNames.ChipKind.Chip,
			height = ctx.rowHeight,
			size = ctx.controlSize,
			pressable = true,
			onActivated = function()
				if holder() then
					onTap()
					apply()
				else
					requestPass()
				end
			end,
		})
		chip.root.LayoutOrder = order
		return chip
	end

	local filterRow = newRow(cfg(A.FilterText), ctx.firstOrder)
	for i, id in PhotoExtrasRules.ordered(orders(filters)) do
		filterChips[id] = newChip(filterRow, filters[id].Chip, i, function()
			filter = PhotoExtrasRules.pick(filter, id)
		end)
	end
	local frameRow = newRow(cfg(A.FrameText), ctx.firstOrder + 1)
	local frameCount = 0
	for i, id in PhotoExtrasRules.ordered(orders(frames)) do
		frameCount = i
		frameChips[id] = newChip(frameRow, frames[id].Chip, i, function()
			frame = PhotoExtrasRules.pick(frame, id)
		end)
	end
	stampChip = newChip(frameRow, cfg(A.StampText), frameCount + 1, function()
		stampOn = not stampOn
	end)
	local price = PhotoExtrasRules.priceText(cfg(A.PriceFormat), config:GetAttribute(cfg(A.PassRobuxName)))
	local passText: string = cfg(A.PassText)
	local pass = HudChips.chip(frameRow, {
		text = if price ~= nil then passText .. " " .. price else passText,
		kind = HudNames.ChipKind.Chip,
		height = ctx.rowHeight,
		size = ctx.controlSize,
		state = HudNames.State.Unavailable,
		pressable = true,
		onActivated = requestPass,
	})
	pass.root.LayoutOrder = frameCount + 2
	priceChip = pass

	-- the pass arriving or going, and the screen's size, redraw
	scope:add(player:GetAttributeChangedSignal(passAttribute):Connect(apply))
	scope:add(player:GetAttributeChangedSignal(staffAttribute):Connect(apply))
	scope:add(shot:GetPropertyChangedSignal(PhotoNames.Prop.AbsoluteSize):Connect(function()
		drawFrame(camera ~= nil and holder())
	end))
	scope:add(function()
		for _, chips in { filterChips, frameChips } do
			for _, chip in chips do
				HudChips.destroy(chip)
			end
		end
		filterRow:Destroy()
		frameRow:Destroy()
	end)
	apply()

	return {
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
			scope:clean()
		end,
	}
end

return table.freeze(PhotoExtras)
