--!strict
-- HandArm: which arm reaches and how far the body leans (phase 6b3-A, sub-tasks A1 and A5). Pure Luau with no Roblox
-- API, so the offline tests drive it. The right arm reaches by default; LEFT-HANDED in SETTINGS (the player attribute
-- Kit.Food.Hand.LeftHandedAttr) swaps it to the left. The lean (HandAim's 0..1) pitches the waist forward up to LeanMax
-- degrees.
--
--   HandArm.chain(arms, leftHanded) -> Chain       arms Kit.Food.Hand.Arm; leftHanded the setting's value (nil: right)
--   HandArm.side(arms, chain) -> number            the chain's side: 1 right, -1 left (HandArmRules' side)
--   HandArm.observe(arms, make, release) owns one observed rig and carry side across setting changes
--   HandArm.leanAngle(lean, maxDegrees) -> number  radians of forward pitch
--   HandArm.pauseWeight(now, pauseUntil, easeIn) -> number   the IK's weight 0..1 under Hand.ATTR.HandPause
-- ModuleScript at ReplicatedStorage.DalbitFood.HandArm. Mirror of studio/services/ReplicatedStorage/DalbitFood/HandArm.luau.

local HandArm = {}

-- An IK chain's part names: from the upper arm (the chain's root) to the hand (its end).
export type Chain = { Upper: string, Lower: string, Hand: string }
export type Arms = { Right: Chain, Left: Chain }

function HandArm.chain(arms: Arms, leftHanded: any): Chain
	if leftHanded == true then
		return arms.Left
	end
	return arms.Right
end

-- The IK's weight under a pause (Hand.ATTR.HandPause, a server time Eat sets while ToastRaise or Swig keys the arm):
-- 0 until the pause ends, then back to 1 over easeIn seconds. A pause that isn't a number is none.
function HandArm.side(arms: Arms, chain: Chain): number
	return if chain == arms.Left then -1 else 1
end

export type Observer<R> = { rig: R?, side: number, update: (any) -> (), stop: () -> () }
function HandArm.observe<R>(arms: Arms, make: (Chain) -> R?, release: (R) -> ()): Observer<R>
	local o: Observer<R>
	local function stop()
		local rig = o.rig
		o.rig = nil
		if rig ~= nil then
			release(rig)
		end
	end
	local function update(left: any)
		stop()
		local chain = HandArm.chain(arms, left)
		o.side = HandArm.side(arms, chain)
		o.rig = make(chain)
	end
	o = { rig = nil, side = HandArm.side(arms, arms.Right), update = update, stop = stop }
	return o
end

function HandArm.pauseWeight(now: number, pauseUntil: any, easeIn: number): number
	if type(pauseUntil) ~= "number" then
		return 1
	end
	local after = now - pauseUntil
	if after < 0 then
		return 0
	end
	if easeIn <= 0 then
		return 1
	end
	return math.min(1, after / easeIn)
end

function HandArm.leanAngle(lean: number, maxDegrees: number): number
	return math.rad(math.clamp(lean, 0, 1) * maxDegrees)
end

return table.freeze(HandArm)
