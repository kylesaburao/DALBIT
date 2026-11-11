--!strict
-- LineHudLook: the colours of the cook's HUD, read from Kit (brief 61 item 52). Bands are monochrome Led, told apart by
-- transparency (the MIX HUD's way, with no restricted Palette colour): green (PERFECT) is Kit.Display's RingLit at
-- RingLitTransparency, amber (GOOD) the same Led at RingStrongTransparency, red (PLAIN) at RingDisabledTransparency, and
-- neutral the ring at rest (Ring at RingRestTransparency): brightest to dimmest, so red reads as gone past. FLIP's bar takes the grill's meat ramp (the beef tones, in the grill's stage order). The sheen is the
-- display's lit ring colour. The names a colour is chosen by are LineHudRules.Band and GrillPiece.STAGE.
--
--   LineHudLook.new(Kit) -> Look
--   Look.band(band) -> Color3     a LineHudRules.Band's colour
--   Look.bandTransparency(band) -> number   its transparency
--   Look.stage(stage) -> Color3   a grill stage's colour
--   Look.lit: Color3              the ticks' and the marker's, and the sheen's, colour
--   Look.track: Color3            the empty ring's rim, shown at Look.trackTransparency
--   Look.trackTransparency: number
-- Types: Look.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrillPiece = require("../DalbitFood/GrillPiece")
local LineHudRules = require("../DalbitLine/LineHudRules")

type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))

export type Look = {
	band: (band: string) -> Color3,
	bandTransparency: (band: string) -> number,
	stage: (stage: string) -> Color3,
	lit: Color3,
	track: Color3,
	trackTransparency: number,
}

local LineHudLook = {}

function LineHudLook.new(Kit: KitT): Look
	local palette, display = Kit.Palette, Kit.Display
	local STAGE, Band = GrillPiece.STAGE, LineHudRules.Band
	local bands: { [string]: Color3 } = {
		[Band.Neutral] = display.Ring,
		[Band.Green] = display.RingLit,
		[Band.Amber] = display.RingLit,
		[Band.Red] = display.RingLit,
	}
	local levels: { [string]: number } = {
		[Band.Neutral] = display.RingRestTransparency,
		[Band.Green] = display.RingLitTransparency,
		[Band.Amber] = display.RingStrongTransparency,
		[Band.Red] = display.RingDisabledTransparency,
	}
	local stages: { [string]: Color3 } = {
		[STAGE.Raw] = palette.BeefRaw[2] :: Color3,
		[STAGE.Browning] = palette.BeefBrowning[2] :: Color3,
		[STAGE.Done] = palette.BeefDone[2] :: Color3,
		[STAGE.Burnt] = palette.BeefBurnt[2] :: Color3,
	}
	local function pick<T>(from: { [string]: T }, name: string): T
		local c: T? = from[name]
		if c == nil then
			error("LineHudLook: no value for " .. tostring(name), 2)
		end
		return c
	end
	return {
		band = function(band: string): Color3
			return pick(bands, band)
		end,
		bandTransparency = function(band: string): number
			return pick(levels, band)
		end,
		stage = function(stage: string): Color3
			return pick(stages, stage)
		end,
		lit = display.RingLit,
		track = display.Ring,
		trackTransparency = display.RingTransparency,
	}
end

return LineHudLook
