--!strict
-- The one ECLIPSE Building scan and DescendantAdded subscription per client, shared by
-- ClubShake, DancePlay, ProfileFxClient and RaveRig. acquire(arrived?) returns a ClubRig
-- script reader and its release. An observer gets the current script and each stream-in.
-- forWorkspace binds the same discovery to a client world or RaveMock's stand-in.
-- The last release drops the Building. new supplies the same lifecycle to
-- tests/club_rig_locator.luau with a stand-in root, discovery and membership check.
local Locator = {}
type Acquire<T> = (((T) -> ())?) -> (() -> T?, () -> ())
function Locator.new<T>(find: () -> T?, watch: (T, (T) -> ()) -> () -> (), belongs: (T, T) -> boolean): Acquire<T>
	local building: T? = nil
	local rig: T? = nil
	local stop: (() -> ())? = nil
	local observers: { [() -> ()]: (T) -> () } = {}
	local count = 0
	local function clear()
		local disconnect = stop
		building, rig, stop = nil, nil, nil
		if disconnect ~= nil then
			disconnect()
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
						rig = candidate
						for _, arrived in observers do
							arrived(candidate)
						end
					end
				end)
			end
		end
		if rig ~= nil and root ~= nil and not belongs(rig, root) then
			rig = nil
		end
		return rig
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
		local current = read()
		if arrived ~= nil then
			observers[release] = arrived
			if current ~= nil then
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
