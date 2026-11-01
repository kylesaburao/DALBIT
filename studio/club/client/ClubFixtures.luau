--!strict
-- ECLIPSE's fixtures as a client meets them streaming in (README "ECLIPSE rave", "ECLIPSE LIGHTS"): which instance is
-- the club rig's script and which a haze machine's emitter, so RaveRig and ClubLightsRig find them one way.
--   ClubFixtures.rigOf(inst) -> Model?
--       the rig (Build's Model Rig) when inst is its ClubRig script; the rig streams whole, so its script arriving is
--       the rig arriving
--   ClubFixtures.machineOf(inst) -> ParticleEmitter?
--       inst when it is a haze machine's nozzle emitter (Club.hazeMachine's Haze in its Nozzle, streamed by part)
-- Names: RaveRigNames.Rig's; class names ClubClientNames.Class'.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubFixtures. Mirror of studio/club/client/ClubFixtures.luau in the
-- project folder.
local RaveRigNames = require("./RaveRigNames")
local ClubClientNames = require("./ClubClientNames")

local RIG = RaveRigNames.Rig
local CLASS = ClubClientNames.Class

local ClubFixtures = {}

function ClubFixtures.rigOf(inst: Instance): Model?
	local m = inst.Parent
	if inst.Name == RIG.Script and m ~= nil and m:IsA(CLASS.Model) and m.Name == RIG.Model then
		return m :: Model
	end
	return nil
end

function ClubFixtures.machineOf(inst: Instance): ParticleEmitter?
	local m = inst.Parent
	if inst.Name == RIG.Haze and m ~= nil and m.Name == RIG.Nozzle and inst:IsA(CLASS.ParticleEmitter) then
		return inst :: ParticleEmitter
	end
	return nil
end

return table.freeze(ClubFixtures)
