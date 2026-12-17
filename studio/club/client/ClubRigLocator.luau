--!strict
-- The one ECLIPSE Building scan and DescendantAdded subscription per client, shared by
-- ClubShake and DancePlay's music readers. acquire() returns a ClubRig script reader and
-- its release. The last release drops the Building. new supplies the same lifecycle to
-- tests/club_rig_locator.luau with a stand-in root, discovery and membership check.
local Locator = {}
type Acquire<T> = () -> (() -> T?, () -> ())
function Locator.new<T>(find: () -> T?, watch: (T, (T) -> ()) -> () -> (), belongs: (T, T) -> boolean): Acquire<T>
	local building: T? = nil
	local rig: T? = nil
	local stop: (() -> ())? = nil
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
					if building == root then
						rig = candidate
					end
				end)
			end
		end
		if rig ~= nil and root ~= nil and not belongs(rig, root) then
			rig = nil
		end
		return rig
	end
	return function()
		count += 1
		local active = true
		read()
		return function()
			return if active then read() else nil
		end, function()
			if active then
				active = false
				count -= 1
				if count == 0 then
					clear()
				end
			end
		end
	end
end

local function make(): Acquire<Instance>
	local B = require("../DalbitShared/BuildNames")
	local function watch(root: Instance, found: (Instance) -> ()): () -> ()
		local function take(candidate: Instance)
			local parent = candidate.Parent
			if
				candidate.Name == B.Templates.ClubRig
				and parent ~= nil
				and parent:IsA("Model")
				and parent.Name == B.Rig.Model
			then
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

	local P = require("../DalbitShared/PlaceNames")
	return Locator.new(
		function(): Instance?
			local root = workspace:FindFirstChild(P.Root)
			return if root ~= nil then root:FindFirstChild(P.Building) else nil
		end,
		watch,
		function(candidate: Instance, root: Instance)
			return candidate:IsDescendantOf(root)
		end
	)
end

local sharedLocator: Acquire<Instance>? = nil
function Locator.acquire(): (() -> Instance?, () -> ())
	local existing = sharedLocator
	if existing ~= nil then
		return existing()
	end
	local acquire = make()
	sharedLocator = acquire
	return acquire()
end
return table.freeze(Locator)
