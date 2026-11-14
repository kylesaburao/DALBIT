--!strict
-- The pilot glue's questions to the world (brief 69 items 9, 13, 18, 31 and 38), each answered on the server from its
-- own physics, never from a client's word. Thin Roblox glue over SkyCarPilotCheck's and SkyCarPilotPlace's rules.
-- Every ray and box meets only collidable parts (RespectCanCollide), past the sky cars' folder and every character, so a
-- cloud, a zone volume, a car or a person is never ground or a ceiling.
--   SkyCarPilotProbe.new(folder) -> Probe        folder: the sky cars' folder (Workspace[Kit.SkyCar.Names.CarFolder])
--   probe.below(at, depth) -> Vector3?           the collidable surface straight down from at within depth, if flat
--                                                enough to stand a car on (its normal within FLAT of straight up)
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
--                                                of collidable parts, raised a stud off the ground) under open sky (a ray
--                                                up from its top to Kit.SkyCar.Pilot.SkyHeight meets nothing), so it can
--                                                drop in there and lift off again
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
local SkyCarPilotCheck = require("./SkyCarPilotCheck")

export type Probe = {
	below: (at: Vector3, depth: number) -> Vector3?,
	height: (root: BasePart) -> number,
	low: (root: BasePart) -> boolean,
	stopped: (root: BasePart) -> boolean,
	roof: (root: BasePart) -> boolean,
	indoors: (character: Model) -> boolean,
	open: (ground: Vector3, size: Vector3) -> boolean,
	friends: (player: Player, owner: number) -> boolean,
	forget: (player: Player) -> (),
}

local F, P = Kit.SkyCar.Flight, Kit.SkyCar.Pilot
local MODULE = "DalbitSkyCar.SkyCarPilotProbe: "
local UP = Vector3.yAxis
-- the least up-component of a surface's normal a car may stand on: about 25 degrees of slope (a deck, a plaza, a
-- sidewalk's camber; never a wall or a roof's pitch)
local FLAT = 0.9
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

	function probe.below(at: Vector3, depth: number): Vector3?
		local hit = workspace:Raycast(at, -UP * depth, rayParams())
		if hit == nil or hit.Normal.Y < FLAT then
			return nil
		end
		return hit.Position
	end

	function probe.height(root: BasePart): number
		local from = root.Position + UP * F.ProbeLift
		local hit = workspace:Raycast(from, -UP * (F.HeightProbe + F.ProbeLift), rayParams())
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
		return workspace:Raycast(from.Position, UP * P.IndoorsProbe, rayParams()) ~= nil
	end

	function probe.open(ground: Vector3, size: Vector3): boolean
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = ignored()
		overlap.RespectCanCollide = true
		local centre = ground + UP * (LIFT + size.Y / 2)
		if #workspace:GetPartBoundsInBox(CFrame.new(centre), size, overlap) > 0 then
			return false
		end
		return workspace:Raycast(centre + UP * (size.Y / 2), UP * P.SkyHeight, rayParams()) == nil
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
