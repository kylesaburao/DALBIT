--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the DJ front light RaveRig drives on each client (ClubRig's ObjectValue
-- DjLight; it streams with the booth).
--   RaveRigDj.new() -> Dj       -- no light held
--   RaveRigDj.drive(h, ctx, c, params, C, lampLevel?, lampColour?)
--                               -- the light this frame from ClubRave.dj (ctx.state): Kit's DjBrightness times its
--                               -- level, in the room's accent while it takes it, else the rig's white; with the
--                               -- pattern slot's (brief 85: its Led layer's DJ element, lampLevel and lampColour, both
--                               -- set while a pattern plays) Kit's DjBrightness times lampLevel in lampColour in place
--                               -- of ClubRave.dj's; a new light (or none) hands the old one back first
--   RaveRigDj.back(h)           -- the light held back to its built brightness and colour, and let go
-- The handle and the write are DjLight's, which the stadium's counters share (StadiumDjLights).
-- State: the handle's light and its built brightness and colour, written by DjLight only.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigDj. Mirror of studio/club/client/RaveRigDj.luau in the project
-- folder.
local ClubRave = require("./ClubRave")
local DjLight = require("./DjLight")
local RigCache = require("./RigCache")
local N = require("./RaveRigNames")
local RaveRigState = require("./RaveRigState")

type Ctx = RaveRigState.State

export type Dj = DjLight.Held

local RaveRigDj = {}

RaveRigDj.new = DjLight.new
RaveRigDj.back = DjLight.back

function RaveRigDj.drive(
	h: Dj,
	ctx: Ctx,
	c: RigCache.Cache,
	params: ClubRave.Params,
	C: ClubRave.Values,
	lampLevel: number?,
	lampColour: Color3?
)
	local ref = c.script:FindFirstChild(N.Rig.DjLight)
	local value = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	DjLight.hold(h, if value ~= nil and value:IsA("Light") then value else nil)
	if lampLevel ~= nil and lampColour ~= nil then
		DjLight.show(h, C.DjBrightness * lampLevel, lampColour)
	else
		DjLight.write(h, ctx.state, params, C, ctx.accentLight, c.white)
	end
end

return table.freeze(RaveRigDj)
