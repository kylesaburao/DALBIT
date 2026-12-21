--!strict
-- The one ECLIPSE Building scan and DescendantAdded subscription per client, shared by
-- ClubShake, DancePlay, ProfileFxClient and RaveRig. acquire(arrived?) returns a ClubRig
-- script reader for the default venue and its release. An observer gets every venue's
-- current scripts and each stream-in, including rigs without a tag.
-- forWorkspace binds the same discovery to a client world or RaveMock's stand-in.
-- The last release drops the Building. new supplies the same lifecycle to
-- tests/club_rig_locator.luau with a stand-in root, discovery and membership check.
local Locator = {}
type Acquire<T> = (((T) -> ())?) -> (() -> T?, () -> ())
function Locator.new<T>(
	find: () -> T?,
	watch: (T, (T) -> ()) -> () -> (),
	belongs: (T, T) -> boolean,
	isClub: ((T) -> boolean)?
): Acquire<T>
	local building: T? = nil
	local rigs: { T } = {}
	local stop: (() -> ())? = nil
	local observers: { [() -> ()]: (T) -> () } = {}
	local count = 0
	local function clear()
		local disconnect = stop
		building, stop = nil, nil
		table.clear(rigs)
		if disconnect ~= nil then
			disconnect()
		end
	end
	local function prune(root: T)
		for i = #rigs, 1, -1 do
			if not belongs(rigs[i], root) then
				table.remove(rigs, i)
			end
		end
	end
	local function read(): T?
		local root = find()
		if building ~= root then
			clear()
			if root ~= nil then
				building = root
				stop = watch(root, function(candidate)
					if building == root and belongs(candidate, root) then
						prune(root)
						if table.find(rigs, candidate) == nil then
							table.insert(rigs, candidate)
						end
						for _, arrived in observers do
							arrived(candidate)
						end
					end
				end)
			end
		end
		if root ~= nil then
			prune(root)
		end
		for i = #rigs, 1, -1 do
			local candidate = rigs[i]
			if isClub == nil or isClub(candidate) then
				return candidate
			end
		end
		return nil
	end
	return function(arrived)
		count += 1
		local active = true
		local function release()
			if active then
				active = false
				observers[release] = nil
				count -= 1
				if count == 0 then
					clear()
				end
			end
		end
		read()
		if arrived ~= nil then
			observers[release] = arrived
			for _, current in rigs do
				arrived(current)
			end
		end
		return function()
			return if active then read() else nil
		end, release
	end
end

function Locator.forWorkspace(world: Instance, names: { Root: string, Building: string }): Acquire<Instance>
	local fixtures = require("./ClubFixtures")
	local venues = require("./VenueNames")
	local function watch(root: Instance, found: (Instance) -> ()): () -> ()
		local function take(candidate: Instance)
			if fixtures.rigOf(candidate) ~= nil then
				found(candidate)
			end
		end
		for _, candidate in root:GetDescendants() do
			take(candidate)
		end
		local connection = root.DescendantAdded:Connect(take)
		return function()
			connection:Disconnect()
		end
	end

	return Locator.new(
		function(): Instance?
			local root = world:FindFirstChild(names.Root)
			return if root ~= nil then root:FindFirstChild(names.Building) else nil
		end,
		watch,
		function(candidate: Instance, root: Instance)
			return candidate:IsDescendantOf(root)
		end,
		function(candidate: Instance)
			local rig = candidate.Parent
			local venue = if rig ~= nil then rig:GetAttribute(venues.Attr.Venue) else nil
			return venue == nil or venue == venues.Default
		end
	)
end

local sharedLocator: Acquire<Instance>? = nil
function Locator.acquire(arrived: ((Instance) -> ())?): (() -> Instance?, () -> ())
	local existing = sharedLocator
	if existing ~= nil then
		return existing(arrived)
	end
	local acquire = Locator.forWorkspace(workspace, require("../DalbitShared/PlaceNames"))
	sharedLocator = acquire
	return acquire(arrived)
end
return table.freeze(Locator)
