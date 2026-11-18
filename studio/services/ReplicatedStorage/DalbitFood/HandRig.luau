--!strict
-- HandRig: one character's IK arm and lean on this client (phase 6b3-A, sub-tasks A1 and A4; contract C2's keyed parts:
-- while the hand is on, the IK owns the hand side's UpperArm, LowerArm and Hand). Thin Roblox glue over HandArm: an
-- IKControl (Position, from the upper arm to the hand) under the Humanoid aims at a local Attachment under Terrain,
-- and the waist's Motor6D pitches forward by the lean. The elbow's pole (Kit.Food.Hand.Seated's PoleName, an Attachment
-- under the upper torso at HandArmRules.pole) bends the elbow down and out, never backwards. The own hand and every
-- other diner's hand use it; nothing here replicates. R15 only: a character without the chain's parts or its root gets
-- no rig (nil, with a warning once).
--
--   HandRig.new(character, chain, t) -> Rig?     chain HandArm.chain's; t Kit.Food.Hand
--   rig:set(position: Vector3, lean: number)     the hand's target (world) and lean (0..1), each frame
--   rig:shoulder() -> Vector3                    the steady shoulder (world): the root's shoulder offset, measured once,
--                                                so the lean never moves it
--   rig:body() -> HandArmRules.Body              the arm's length and the shoulder's height over the waist, measured once
--   rig:weight(w)                                the IK's weight 0..1 (a HandPause lets the animation have the arm)
--   rig:destroy()                               the IKControl and target go, the waist is put back
-- ModuleScript at ReplicatedStorage.DalbitFood.HandRig. Mirror of studio/services/ReplicatedStorage/DalbitFood/HandRig.luau.

local HandArm = require("./HandArm")
local HandArmRules = require("./HandArmRules")

local HandRig = {}
HandRig.__index = HandRig

export type Tuning = {
	IkName: string,
	TargetName: string,
	UpperTorso: string,
	Waist: string,
	Root: string,
	Arm: HandArm.Arms,
	Seated: HandArmRules.Tuning & { PoleName: string },
}

type Fields = {
	ik: IKControl,
	target: Attachment,
	pole: Attachment?,
	root: BasePart,
	shoulderAt: Vector3, -- the shoulder in the root's space
	bodyOf: HandArmRules.Body,
	waist: Motor6D?,
	waistC0: CFrame,
	lean: number,
	leanMax: number,
}
export type Rig = typeof(setmetatable({} :: Fields, HandRig))

-- the smallest lean change that turns the waist again (a share of the full lean)
local LEAN_STEP = 0.01
-- the class the IKControl goes under
local HUMANOID = "Humanoid"

-- the elbow's pole under the upper torso, to the arm's side and below (HandArmRules.pole)
local function newPole(torso: BasePart, side: number, t: Tuning): Attachment
	local x, y, z = HandArmRules.pole(side, t.Seated)
	local pole = Instance.new("Attachment")
	pole.Name = t.Seated.PoleName
	pole.Position = Vector3.new(x, y, z)
	pole.Parent = torso
	return pole
end

local warned = false
local function warnOnce(why: string)
	if not warned then
		warned = true
		warn("HandRig: no arm rig: " .. why)
	end
end

function HandRig.new(character: Model, chain: HandArm.Chain, t: Tuning): Rig?
	local humanoid = character:FindFirstChildOfClass(HUMANOID)
	local upper = character:FindFirstChild(chain.Upper)
	local lower = character:FindFirstChild(chain.Lower)
	local hand = character:FindFirstChild(chain.Hand)
	local root = character:FindFirstChild(t.Root)
	if
		humanoid == nil
		or not (upper ~= nil and upper:IsA("BasePart"))
		or not (lower ~= nil and lower:IsA("BasePart"))
		or not (hand ~= nil and hand:IsA("BasePart"))
		or not (root ~= nil and root:IsA("BasePart"))
	then
		warnOnce(
			character.Name .. " has no " .. chain.Upper .. " to " .. chain.Hand .. " or " .. t.Root .. " (R15 only)"
		)
		return nil
	end
	local target = Instance.new("Attachment")
	target.Name = t.TargetName
	target.WorldPosition = hand.Position
	target.Parent = workspace.Terrain
	local ik = Instance.new("IKControl")
	ik.Name = t.IkName
	ik.Type = Enum.IKControlType.Position
	ik.ChainRoot = upper
	ik.EndEffector = hand
	ik.Target = target
	ik.SmoothTime = 0 -- HandAim eases; the IK follows at once
	local torso = character:FindFirstChild(t.UpperTorso)
	local waist = if torso ~= nil then torso:FindFirstChild(t.Waist) else nil
	local motor: Motor6D? = if waist ~= nil and waist:IsA("Motor6D") then waist else nil
	local pole = if torso ~= nil and torso:IsA("BasePart") then newPole(torso, HandArm.side(t.Arm, chain), t) else nil
	if pole ~= nil then
		ik.Pole = pole
	end
	ik.Parent = humanoid
	-- the shoulder: the upper arm's top, which its joint turns about
	local shoulder = (upper.CFrame * Vector3.new(0, upper.Size.Y / 2, 0))
	local waistAt = if torso ~= nil
			and torso:IsA("BasePart")
			and motor ~= nil
		then (torso.CFrame * motor.C1).Position
		else root.Position
	local chainLength = upper.Size.Y + lower.Size.Y + hand.Size.Y / 2
	local lift = root.CFrame:VectorToObjectSpace(shoulder - waistAt).Y
	local self: Fields = {
		ik = ik,
		target = target,
		pole = pole,
		root = root,
		shoulderAt = root.CFrame:PointToObjectSpace(shoulder),
		bodyOf = table.freeze({ arm = HandArmRules.armLength(chainLength, t.Seated), lift = math.max(0, lift) }),
		waist = motor,
		waistC0 = if motor ~= nil then motor.C0 else CFrame.identity,
		lean = 0,
		leanMax = t.Seated.LeanMax,
	}
	return setmetatable(self, HandRig)
end

function HandRig.set(self: Rig, position: Vector3, lean: number)
	self.target.WorldPosition = position
	local waist = self.waist
	if waist ~= nil and math.abs(lean - self.lean) >= LEAN_STEP then
		self.lean = lean
		waist.C0 = self.waistC0 * CFrame.Angles(-HandArm.leanAngle(lean, self.leanMax), 0, 0)
	end
end

function HandRig.shoulder(self: Rig): Vector3
	return self.root.CFrame * self.shoulderAt
end

function HandRig.body(self: Rig): HandArmRules.Body
	return self.bodyOf
end

-- the IK's weight (HandArm.pauseWeight's: 0 while an animation has the arm)
function HandRig.weight(self: Rig, w: number)
	if self.ik.Weight ~= w then
		self.ik.Weight = w
		self.ik.Enabled = w > 0
	end
end

function HandRig.destroy(self: Rig)
	local waist = self.waist
	if waist ~= nil and waist.Parent ~= nil then
		waist.C0 = self.waistC0
	end
	self.ik:Destroy()
	self.target:Destroy()
	local pole = self.pole
	if pole ~= nil then
		pole:Destroy()
	end
end

return HandRig
