--!strict
-- One show rig's sight: whether the camera is near enough to the rig for its show to be seen, so a rig far from every
-- player costs a clock check per frame instead of a show (F7-04; Kit.ClientGate's entries). RaveRig makes one for each
-- rig it starts a session for and hands it to the drive (RigSession.RigDeps.sight); RigSession applies it.
--   RigSight.of(rig, values) -> Sight
--     rig     the rig model; its bounding box is taken once, now (a show rig streams in whole)
--     values  a Kit.ClientGate entry: Margin (studs from the box within which the rig is in sight), Hysteresis (studs
--             beyond Margin before it is out of sight: it stays in sight between) and Interval (seconds between
--             measurements)
--     Sight   (dt) -> boolean, called once each frame with the frame's seconds: whether the rig is in sight (a
--             ProximityGate over the camera's distance to the box). It measures once each Interval and answers the last
--             decision between; no camera yet counts as in sight, so an unknown never hides a show
-- State: each Sight is its own gate; the module holds none.
-- Test: studio/club/tests/rave_runner.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RigSight. Mirror of studio/club/client/RigSight.luau.
local ProximityGate = require("../DalbitShared/ProximityGate")

export type Values = { Margin: number, Hysteresis: number, Interval: number }
export type Sight = (dt: number) -> boolean

local RigSight = {}

function RigSight.of(rig: Model, values: Values): Sight
	local at, size = rig:GetBoundingBox()
	local half = size / 2
	local gate = ProximityGate.new(values.Margin, values.Hysteresis, values.Interval)
	-- the camera's distance to the box, or nil without a camera
	local function distance(): number?
		local camera = workspace.CurrentCamera
		if camera == nil then
			return nil
		end
		local p = at:PointToObjectSpace(camera.CFrame.Position)
		return ProximityGate.boxDistance(p.X, p.Y, p.Z, half.X, half.Y, half.Z)
	end
	return function(dt: number): boolean
		local active = ProximityGate.step(gate, dt, distance)
		return active
	end
end

return table.freeze(RigSight)
