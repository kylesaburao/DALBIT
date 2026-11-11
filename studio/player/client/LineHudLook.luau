--!strict
-- LineHudLook: the colours of the cook's HUD, read from Kit (brief 61 item 52). Bands take the house's own palette
-- entries (no new Palette value): green is the exit-sign green, amber the gold, red the seal vermilion, neutral the
-- display's ring; FLIP's bar takes the grill's meat ramp (the beef tones, in the grill's stage order). The sheen is the
-- display's lit ring colour. The names a colour is chosen by are LineHudRules.Band and GrillPiece.STAGE.
--
--   LineHudLook.new(Kit) -> Look
--   Look.band(band) -> Color3     a LineHudRules.Band's colour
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
		[Band.Green] = palette.ExitGreen[2] :: Color3,
		[Band.Amber] = palette.Gold[2] :: Color3,
		[Band.Red] = palette.SealRed[2] :: Color3,
	}
	local stages: { [string]: Color3 } = {
		[STAGE.Raw] = palette.BeefRaw[2] :: Color3,
		[STAGE.Browning] = palette.BeefBrowning[2] :: Color3,
		[STAGE.Done] = palette.BeefDone[2] :: Color3,
		[STAGE.Burnt] = palette.BeefBurnt[2] :: Color3,
	}
	local function pick(from: { [string]: Color3 }, name: string): Color3
		local c: Color3? = from[name]
		if c == nil then
			error("LineHudLook: no colour for " .. tostring(name), 2)
		end
		return c
	end
	return {
		band = function(band: string): Color3
			return pick(bands, band)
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
