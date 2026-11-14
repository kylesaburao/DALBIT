--!strict
-- MixWaveArrow: the solid triangle of the hall DJ panel's wave strip (brief 61 item 217; WaveStrip.dc.html), drawn as GUI
-- Frames, no image and no text character. Roblox glue over MixStripArrow, which decides every band.
--   MixWaveArrow.new(parent, pointsLeft, colour, created) -> Frame   a holder Frame (transparent) in `parent`, its bands
--                                    shares of it: set its Size (MixStripConfig.Chip.ArrowDepth by ArrowBase at the panel's
--                                    scale), Position and AnchorPoint; every Instance made also goes in `created`
--   MixWaveArrow.size(scale) -> UDim2    the holder's size at the panel's scale
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixWaveArrow. Mirror of studio/player/client/MixWaveArrow.luau.
local MixStripArrow = require("../DalbitMix/MixStripArrow")
local MixStripConfig = require("../DalbitMix/MixStripConfig")

local Chip = MixStripConfig.Chip

local MixWaveArrow = {}

function MixWaveArrow.new(parent: Instance, pointsLeft: boolean, colour: Color3, created: { Instance }): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Parent = parent
	table.insert(created, holder)
	for _, band in MixStripArrow.bands(pointsLeft) do
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = colour
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromScale(band.x, band.y)
		frame.Size = UDim2.fromScale(band.w, band.h)
		frame.Parent = holder
	end
	return holder
end

function MixWaveArrow.size(scale: number): UDim2
	return UDim2.fromOffset(Chip.ArrowDepth * scale, Chip.ArrowBase * scale)
end

return table.freeze(MixWaveArrow)
