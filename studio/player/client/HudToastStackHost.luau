--!strict
-- HudToastStackHost: the thin runtime glue of HudToastStack.shared(): it reads the screen (HudViewport's height, the
-- current camera's width, touch, the topbar's inset on top), the HUD scale (SettingsRules.scale) and Kit.Display's
-- spacing through HudLook, and the band's bottom (TopStackRules.firstTop), and gives them to the stack whenever the viewport, the override or the topbar changes.
--   HudToastStackHost.start()   begins the watch once per client; later calls do nothing
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudToastStackHost. Mirror of studio/player/client/HudToastStackHost.luau
-- in the project folder.
local UserInputService = game:GetService("UserInputService")

local HudLook = require("./HudLook")
local HudRegions = require("./HudRegions")
local HudToastStack = require("./HudToastStack")
local HudViewport = require("./HudViewport")
local SettingsRules = require("./SettingsRules")
local TopStackRules = require("./TopStackRules")

local HudToastStackHost = {}

local started = false

local function number(name: string): number
	return HudLook.number(name)
end

local function push()
	local N = HudLook.Name
	local ref = number(N.ReferenceHeight)
	local height = HudViewport.height(ref)
	local camera = workspace.CurrentCamera
	local width = if camera ~= nil then camera.ViewportSize.X else height * 16 / 9
	local scale = SettingsRules.scale(height, {
		ReferenceHeight = ref,
		MinScale = number(N.MinScale),
		MaxScale = number(N.MaxScale),
		ScreenMargin = number(N.ScreenMargin),
		ButtonGap = number(N.ButtonGap),
	})
	local screen: HudRegions.Screen = {
		w = width,
		h = height,
		scale = scale,
		touch = HudViewport.touch(UserInputService.TouchEnabled),
		safe = { left = 0, top = HudViewport.topbar(), right = 0, bottom = 0 },
	}
	local spacing: HudRegions.Spacing = {
		ScreenMargin = number(N.ScreenMargin),
		ButtonGap = number(N.ButtonGap),
		RowGap = number(N.RowGap),
		TargetSpacing = number(N.TargetSpacing),
	}
	-- the band the passing messages take at the top: the status block stands under it, and lower only when they need more
	local band = TopStackRules.firstTop({
		ScreenMargin = spacing.ScreenMargin,
		ChipHeight = number(N.ChipHeight),
		RowGap = spacing.RowGap,
	}, scale)
	HudToastStack.shared().setScreen(screen, spacing, band)
end

function HudToastStackHost.start()
	if started then
		return
	end
	started = true
	HudViewport.watchCamera(push)
	HudViewport.watch(push)
	HudViewport.watchTopbar(push)
	push()
end

return table.freeze(HudToastStackHost)
