--!strict
-- LineRushLight: ORDER RUSH's look at the ticket rail (brief 61 item 52): a light over the rail while the rule says the
-- rush is on, and the pass bell once as it comes on. Roblox glue over the rail part JobStations finds; the rule is
-- ReplicatedStorage.DalbitLine.LineRush. ModuleScript at ServerScriptService.DalbitLine.LineRushLight.
--
--   LineRushLight.new(ctx) -> RushLight   ctx: { Kit, bell, rail: () -> BasePart?, say }
--   rushLight.set(on, chime)              on: the light is made under the rail when absent and removed when off; chime:
--                                         the bell plays at the rail (a warning and nothing when the rail or sound is missing)
--   rushLight.destroy()                   removes the light
-- The light is Kit.Light.EmberLight and the bell the bell's Kit.Sound.Assets entry, as JobPress's CALL.
-- Types: Ctx, RushLight.
local ServerStorage = game:GetService("ServerStorage")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))

export type Ctx = {
	Kit: KitT,
	bell: string, -- the pass bell: a Kit.Sound.Assets key (WorkConfig.Pass.Bell)
	rail: () -> BasePart?,
	say: (reason: string, message: string) -> (),
}
export type RushLight = { set: (on: boolean, chime: boolean) -> (), destroy: () -> () }

local ASSET_URI = "rbxassetid://" -- an uploaded asset's content URI, before its id
local LIGHT_NAME = "OrderRush" -- the runtime light's Instance name (a name only this module reads)

local LineRushLight = {}

function LineRushLight.new(ctx: Ctx): RushLight
	local light: PointLight? = nil

	local function destroy()
		if light ~= nil then
			light:Destroy()
			light = nil
		end
	end

	local function chimeAt(rail: BasePart)
		local name = ctx.bell
		local asset = ctx.Kit.Sound.Assets[name]
		if asset == nil then
			ctx.say("bell", "DalbitLine.LineRushLight: no bell sound " .. name .. ", so the rush rings nothing")
			return
		end
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = ASSET_URI .. asset.id
		s.Volume = if asset.volume ~= nil then asset.volume else 1
		s.Parent = rail
		s.Ended:Once(function()
			s:Destroy()
		end)
		s:Play()
	end

	local function set(on: boolean, chime: boolean)
		if not on then
			destroy()
			return
		end
		local rail = ctx.rail()
		if rail == nil then
			ctx.say("rail", "DalbitLine.LineRushLight: no ticket rail found, so the rush shows no light")
			return
		end
		if light ~= nil and light.Parent ~= rail then
			destroy() -- the Building was rebuilt: the old rail's light is gone with it
		end
		if light == nil then
			local spec = ctx.Kit.Light.EmberLight
			local made = Instance.new("PointLight")
			made.Name = LIGHT_NAME
			made.Color = spec.Color
			made.Brightness = spec.Brightness
			made.Range = spec.Range
			made.Parent = rail
			light = made
		end
		if chime then
			chimeAt(rail)
		end
	end

	return { set = set, destroy = destroy }
end

return LineRushLight
