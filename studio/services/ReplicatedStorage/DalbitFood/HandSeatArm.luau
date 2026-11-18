--!strict
-- HandSeatArm: the seated own arm, frame by frame (brief 74 item 40). Thin glue over HandArmRules: it reads the steady
-- shoulder and reach from HandRig and the seat's facing from the root, converts to the table's frame (HandScene) and
-- back, and keeps the blend. HandClient's scan says what the cursor is on (aim); its frame asks where the hand goes
-- (step), after HandAim's step. A target out of reach is not usable: the arm stays at rest (the click still goes; the
-- server judges reach). A bite or a sip stays an animation: the IK's weight (HandArm.pauseWeight) is HandClient's.
--
--   HandSeatArm.new(rig, root, scene, side, touch, t) -> Arm   side HandArm.side's; touch: a phone (no hover);
--                                                     t Kit.Food.Hand.Seated
--   HandSeatArm.targetOf(scene, pick, spot, landing) -> Vector3?   what the hand would go to: the pick's model, else the
--                                                     spot's landing, else nil
--   arm:aim(target: Vector3?, usable: boolean)        at each scan: the hovered target (world) and whether a click on it
--                                                     acts; nil or false rests the arm; on a phone only within
--                                                     TapHold of the last tap (HandArmRules.tapHolds)
--   arm:tapped(now)                                   a tap at os.clock() now
--   arm:step(aim, dt) -> Vector3, number              the IK's target (world) from HandAim's point, and the lean 0..1
--                                                     (share of LeanMax) it needs
-- ModuleScript at ReplicatedStorage.DalbitFood.HandSeatArm. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandSeatArm.luau.

local Spots = require("./Spots")
local HandArmRules = require("./HandArmRules")
local HandRig = require("./HandRig")
local HandScene = require("./HandScene")
local HandTarget = require("./HandTarget")

local HandSeatArm = {}
HandSeatArm.__index = HandSeatArm

type Fields = {
	rig: HandRig.Rig,
	root: BasePart,
	scene: HandScene.Scene,
	side: number,
	touch: boolean,
	tappedAt: number?,
	t: HandArmRules.Tuning,
	shoulder: HandArmRules.Shoulder, -- reused each frame
	usable: boolean,
	blend: number,
}
export type Arm = typeof(setmetatable({} :: Fields, HandSeatArm))

function HandSeatArm.new(
	rig: HandRig.Rig,
	root: BasePart,
	scene: HandScene.Scene,
	side: number,
	touch: boolean,
	t: HandArmRules.Tuning
): Arm
	local self: Fields = {
		rig = rig,
		root = root,
		scene = scene,
		side = side,
		touch = touch,
		tappedAt = nil,
		t = t,
		shoulder = { x = 0, y = 0, z = 0, fx = 0, fz = -1 },
		usable = false,
		blend = 0,
	}
	return setmetatable(self, HandSeatArm)
end

function HandSeatArm.targetOf(
	scene: HandScene.Scene,
	pick: HandTarget.Pickable?,
	spot: Spots.Spot?,
	landing: Spots.Point?
): Vector3?
	local model = if pick ~= nil then scene.modelOf[pick] else nil
	if model ~= nil and model:IsA("PVInstance") then
		return (model :: PVInstance):GetPivot().Position
	end
	if spot ~= nil and landing ~= nil then
		return scene:landingWorld(spot, landing)
	end
	return nil
end

-- the shoulder and the seat's facing, in the table's frame (written into self.shoulder)
local function sense(self: Arm)
	local s = self.shoulder
	s.x, s.y, s.z = self.scene:toLocal(self.rig:shoulder())
	local look = self.scene.frame:VectorToObjectSpace(self.root.CFrame.LookVector)
	local flat = math.sqrt(look.X * look.X + look.Z * look.Z)
	if flat > 0 then
		s.fx, s.fz = look.X / flat, look.Z / flat
	end
end

function HandSeatArm.aim(self: Arm, target: Vector3?, usable: boolean)
	if target == nil or not usable or (self.touch and not HandArmRules.tapHolds(os.clock(), self.tappedAt, self.t)) then
		self.usable = false
		return
	end
	sense(self)
	local x, y, z = self.scene:toLocal(target)
	local _, reachable = HandArmRules.leanFor(self.shoulder, self.rig:body(), x, y, z, self.t)
	self.usable = reachable
end

function HandSeatArm.tapped(self: Arm, now: number)
	self.tappedAt = now
end

function HandSeatArm.step(self: Arm, aim: HandArmRules.Point, dt: number): (Vector3, number)
	sense(self)
	self.blend = HandArmRules.ease(self.blend, self.usable, dt, self.t)
	local s = self.shoulder
	local x, y, z, lean = HandArmRules.point(s, self.rig:body(), self.side, aim, self.blend, self.t)
	return self.scene:toWorld(x, y, z), lean
end

return HandSeatArm
