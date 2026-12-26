--!strict
-- The pilot glue's questions to the world (brief 69 items 9, 13, 18, 31 and 38), each answered on the server from its
-- own physics, never from a client's word. Thin Roblox glue over SkyCarPilotCheck's and SkyCarPilotPlace's rules.
-- Every ray and box meets only collidable parts (RespectCanCollide), past the sky cars' folder and every player's
-- character, so a cloud, a zone volume, a car or a player is never ground or a ceiling. Every read also looks past NPCs
-- as the pilot's casts do (item 73: people never hold the car off; props and structure still do): the rays and the
-- sweep through SkyCarProbe.ray and SkyCarProbe.block, past at most Kit.SkyCar.Flight.ProbePeople a read, and open's
-- box query through SkyCarProbe.things, so a person never stops a set-down, a sink, an exit, a summon's spot or a
-- flight's corridor, and never counts as a roof.
--   SkyCarPilotProbe.new(folder) -> Probe        folder: the sky cars' folder (Workspace[Kit.SkyCar.Names.CarFolder])
--   probe.below(at, depth, anySlope?) -> Vector3?   the collidable surface straight down from at within depth, if flat
--                                                enough to stand a car on (its normal's up at least
--                                                Kit.SkyCar.Pilot.FlatNormal), or any surface with anySlope (a set-down)
--   probe.height(root) -> number                 a car's height above the surface below (item 46's rule: from
--                                                Kit.SkyCar.Flight.ProbeLift over Root to HeightProbe below it;
--                                                nothing within reads HeightProbe)
--   probe.low(root) -> boolean                   SkyCarPilotCheck.low of that height (item 18)
--   probe.stopped(root) -> boolean               SkyCarPilotCheck.stopped of Root's assembly speed (item 13)
--   probe.roof(root) -> boolean                  SkyCarPilotCheck.roof of the surface below the car against the
--                                                street's published height (SkyCarFlightNames.Attr.Street on folder)
--   probe.indoors(character) -> boolean          item 9, kept simple: a collidable part within
--                                                Kit.SkyCar.Pilot.IndoorsProbe straight up from the character's head
--                                                (its root without one) is a roof over the player
--   probe.open(ground, size) -> boolean          a car of size (its extents) fits standing on ground (a box query clear
--                                                of collidable parts, raised LIFT off the ground); the air it comes in
--                                                through is probe.sweep's
--   probe.sweepPlan(plan, size) -> boolean       sweep a summon from its start, sampling only through the first hit
--   probe.sweep(points, size, rotation?) -> boolean          item 69: a car of size flies the path through points (a corridor of
--                                                its Root's, SkyCarPilotPlace.corridor) without meeting a collidable
--                                                part: its box (size, axis-aligned with its footprint squared to the
--                                                longer side, so any heading fits) cast along each chord, its bottom
--                                                LIFT over the Root, or the exact hull at Root for a fixed rotation
--   probe.deep(at)   first flat floor down to the published street, never beyond a steep obstruction
--   probe.level(frame, offset, size, deck)   same-deck hull and leg footprint
--   probe.stand(door, point, height)   supported exit with a clear path and headroom
--   probe.friends(player, owner) -> boolean      Player:IsFriendsWithAsync under pcall with one retry, the answer cached
--                                                per pair; an unreadable answer is not friends (warned) and is asked
--                                                again next time
--   probe.forget(player)                         a leaving player's cached answers dropped
-- Types: Probe.
-- ModuleScript at ServerScriptService.DalbitSkyCar.SkyCarPilotProbe. Mirror of
-- studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau.
local Players = game:GetService("Players")

local Kit = require("../../ReplicatedStorage/DalbitShared/Kit")
local SayOnce = require("../../ReplicatedStorage/DalbitShared/SayOnce")
local SkyCarFlightNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarFlightNames")
local SkyCarNames = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarProbe = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarProbe")
local SkyCarTypes = require("../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarPilotPlace = require("./SkyCarPilotPlace")
local SkyCarPilotCheck = require("./SkyCarPilotCheck")

export type Probe = {
	deep: (at: Vector3) -> Vector3?,
	level: (frame: CFrame, offset: Vector3, size: Vector3, deck: number) -> boolean,
	stand: (door: Vector3, point: Vector3, height: number) -> Vector3?,
	below: (at: Vector3, depth: number, anySlope: boolean?) -> Vector3?,
	height: (root: BasePart) -> number,
	low: (root: BasePart) -> boolean,
	stopped: (root: BasePart) -> boolean,
	roof: (root: BasePart) -> boolean,
	indoors: (character: Model) -> boolean,
	open: (ground: Vector3, size: Vector3, rotation: CFrame?) -> boolean,
	sweepPlan: (plan: SkyCarPilotPlace.Plan, size: Vector3) -> boolean,
	sweep: (points: { SkyCarTypes.Vec }, size: Vector3, rotation: CFrame?) -> boolean,
	friends: (player: Player, owner: number) -> boolean,
	forget: (player: Player) -> (),
}

local F, P = Kit.SkyCar.Flight, Kit.SkyCar.Pilot
local MODULE = "DalbitSkyCar.SkyCarPilotProbe: "
local UP = Vector3.yAxis
-- studs a fitting car's box is raised off the ground, so the ground itself does not count as in the way
local LIFT = 1
-- the character part a head ray starts from (a Roblox character's own name)
local HEAD = "Head"
-- the attempts at a friends lookup (the first and one retry)
local FRIEND_TRIES = 2

local say = SayOnce.new(warn)

local SkyCarPilotProbe = {}

function SkyCarPilotProbe.new(folder: Instance): Probe
	local friendsOf: { [Player]: { [number]: boolean } } = {}

	local function ignored(): { Instance }
		local list: { Instance } = { folder }
		for _, p in Players:GetPlayers() do
			local character = p.Character
			if character ~= nil then
				table.insert(list, character)
			end
		end
		return list
	end

	local function rayParams(): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignored()
		params.RespectCanCollide = true
		return params
	end

	local probe = {} :: Probe

	function probe.below(at: Vector3, depth: number, anySlope: boolean?): Vector3?
		local hit = SkyCarProbe.ray(rayParams(), at, -UP * depth, F.ProbePeople)
		if
			hit == nil
			or SkyCarProbe.person(hit.Instance) ~= nil
			or (anySlope ~= true and hit.Normal.Y < P.FlatNormal)
		then
			return nil
		end
		return hit.Position
	end

	function probe.deep(at: Vector3): Vector3?
		local street = folder:GetAttribute(SkyCarFlightNames.Attr.Street)
		local depth = SkyCarPilotPlace.depth(at.Y, if type(street) == "number" then street else nil, F.ProbeLift)
		if depth == nil then
			return nil
		end
		local from = at + UP * F.ProbeLift
		local params = rayParams()
		for _ = 1, math.ceil(depth / F.HeightProbe) do
			local span = math.min(depth, F.HeightProbe)
			local by = -UP * span
			local hit = SkyCarProbe.ray(params, from, by, F.ProbePeople)
			if hit ~= nil then
				return if hit.Normal.Y >= P.FlatNormal
						and hit.Position.Y <= at.Y
						and SkyCarProbe.person(hit.Instance) == nil
					then hit.Position
					else nil
			end
			from += by
			depth -= span
		end
		return nil
	end

	function probe.level(frame: CFrame, offset: Vector3, size: Vector3, deck: number): boolean
		local mid = probe.below(frame:PointToWorldSpace(offset) + UP * F.ProbeLift, F.ExitDrop + F.ProbeLift)
		if mid == nil or math.abs(mid.Y - deck) > F.LegLevel then
			return false
		end
		local top = SkyCarProbe.footprint(rayParams(), frame, offset, size, F.ExitDrop, F)
		return math.abs(top - deck) <= F.LegLevel
	end

	function probe.height(root: BasePart): number
		local from = root.Position + UP * F.ProbeLift
		local hit = SkyCarProbe.ray(rayParams(), from, -UP * (F.HeightProbe + F.ProbeLift), F.ProbePeople)
		return if hit ~= nil then math.max(0, root.Position.Y - hit.Position.Y) else F.HeightProbe
	end

	function probe.low(root: BasePart): boolean
		return SkyCarPilotCheck.low(probe.height(root), F)
	end

	function probe.stopped(root: BasePart): boolean
		return root.Anchored or SkyCarPilotCheck.stopped(root.AssemblyLinearVelocity.Magnitude, F)
	end

	function probe.roof(root: BasePart): boolean
		local street = folder:GetAttribute(SkyCarFlightNames.Attr.Street)
		local surface = root.Position.Y - probe.height(root)
		return SkyCarPilotCheck.roof(surface, if type(street) == "number" then street else nil, F)
	end

	function probe.indoors(character: Model): boolean
		local head = character:FindFirstChild(HEAD)
		local from: BasePart? = if head ~= nil and head:IsA(SkyCarNames.Class.BasePart)
			then head :: BasePart
			else character.PrimaryPart
		if from == nil then
			return false
		end
		return SkyCarProbe.ray(rayParams(), from.Position, UP * P.IndoorsProbe, F.ProbePeople) ~= nil
	end

	local function room(ground: Vector3, size: Vector3, lift: number, rotation: CFrame?): boolean
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = ignored()
		overlap.RespectCanCollide = true
		local centre = ground + UP * (lift + size.Y / 2)
		return not SkyCarProbe.things(
			workspace:GetPartBoundsInBox(CFrame.new(centre) * (rotation or CFrame.identity), size, overlap)
		)
	end

	function probe.open(ground: Vector3, size: Vector3, rotation: CFrame?): boolean
		return room(ground, size, if rotation ~= nil then 0 else LIFT, rotation)
	end

	function probe.stand(door: Vector3, point: Vector3, height: number): Vector3?
		local gap = Kit.SkyCar.ExitGap
		local params = rayParams()
		local function floorAt(p: Vector3): Vector3?
			local hit = SkyCarProbe.ray(params, p + UP * F.ProbeLift, -UP * (F.ProbeLift + F.ExitDrop), F.ProbePeople)
			if
				hit == nil
				or hit.Normal.Y < P.FlatNormal
				or hit.Position.Y > p.Y + F.LegLevel
				or SkyCarProbe.person(hit.Instance) ~= nil
			then
				return nil
			end
			return hit.Position
		end
		local floor = floorAt(point)
		if floor == nil then
			return nil
		end
		for _, x in { -gap / 2, gap / 2 } do
			for _, z in { -gap / 2, gap / 2 } do
				local edge = floorAt(point + Vector3.new(x, 0, z))
				if edge == nil or math.abs(edge.Y - floor.Y) > F.LegLevel then
					return nil
				end
			end
		end
		-- Keep the foot plane out of the overlap query. The step band is checked by the support rays.
		local box = Vector3.new(gap, height - F.LandHeight, gap)
		local start = door + UP * math.max(0, floor.Y - door.Y)
		local dir = floor - start
		if not room(floor, box, F.LandHeight) or not room(start, box, F.LandHeight) then
			return nil
		end
		if
			dir.Magnitude > 0
			and SkyCarProbe.block(
					params,
					CFrame.new(start + UP * (F.LandHeight + box.Y / 2)),
					box,
					dir,
					F.ProbePeople
				)
				~= nil
		then
			return nil
		end
		return floor
	end

	local function sweepVisitor(size: Vector3, rotation: CFrame?): (SkyCarTypes.Vec) -> boolean
		local across = math.max(size.X, size.Z)
		local box = if rotation ~= nil then size else Vector3.new(across, size.Y, across)
		local rise = UP * ((if rotation ~= nil then 0 else LIFT) + size.Y / 2)
		local params = rayParams()
		local previous: SkyCarTypes.Vec? = nil
		return function(b: SkyCarTypes.Vec): boolean
			local a = previous
			previous = b
			if a == nil then
				return true
			end
			local from = Vector3.new(a.x, a.y, a.z) + rise
			local by = Vector3.new(b.x, b.y, b.z) + rise - from
			-- Long vertical recovery casts use the same bounded span as the height ray.
			local segments = math.ceil(by.Magnitude / F.HeightProbe)
			for k = 1, segments do
				local delta = by / segments
				if
					SkyCarProbe.block(
						params,
						CFrame.new(from + delta * (k - 1)) * (rotation or CFrame.identity),
						box,
						delta,
						F.ProbePeople
					) ~= nil
				then
					return false
				end
			end
			return true
		end
	end

	function probe.sweepPlan(plan: SkyCarPilotPlace.Plan, size: Vector3): boolean
		return SkyCarPilotPlace.walkCorridor(plan, 0, { x = size.X, y = size.Y, z = size.Z }, sweepVisitor(size))
	end

	function probe.sweep(points: { SkyCarTypes.Vec }, size: Vector3, rotation: CFrame?): boolean
		local visit = sweepVisitor(size, rotation)
		for _, point in points do
			if not visit(point) then
				return false
			end
		end
		return true
	end

	function probe.friends(player: Player, owner: number): boolean
		local mine = friendsOf[player]
		local known = if mine ~= nil then mine[owner] else nil
		if known ~= nil then
			return known
		end
		for _ = 1, FRIEND_TRIES do
			local ok, yes = pcall(player.IsFriendsWithAsync, player, owner)
			if ok then
				local list = friendsOf[player]
				if list == nil then
					list = {}
					friendsOf[player] = list
				end
				list[owner] = yes == true
				return yes == true
			end
		end
		say("friends", MODULE .. "a friends lookup failed twice; the LOCKed car's seat is refused this time")
		return false
	end

	function probe.forget(player: Player)
		friendsOf[player] = nil
	end

	return probe
end

return table.freeze(SkyCarPilotProbe)
