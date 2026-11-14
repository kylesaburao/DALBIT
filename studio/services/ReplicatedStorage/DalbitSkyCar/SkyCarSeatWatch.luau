--!strict
-- The sky car the local character sits in (brief 69 items 18 and 40): thin Roblox glue that tells the flying screens which
-- car a passenger rides, from the Humanoid's SeatPart and the sky car seat tag (Kit.SkyCar.Names.SeatTag). The car is the
-- seat's ancestor directly in the cars' folder (Workspace[Kit.SkyCar.Names.CarFolder]).
--   SkyCarSeatWatch.new(player, names) -> Watch      names: Kit.SkyCar.Names (CarFolder, SeatTag)
--   watch.car() -> Model?                            the sky car the character sits in now, nil when none
--   watch.onChanged(fn) -> () -> ()                  fn(car) when the car the character sits in changes (a respawn, a
--                                                    seat taken or left); returns its disconnect
--   watch.destroy()                                  ends every connection
-- Types: Watch, Names.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarSeatWatch. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSeatWatch.luau.
local CollectionService = game:GetService("CollectionService")

local Scope = require("../DalbitShared/Scope")

export type Names = { CarFolder: string, SeatTag: string }
export type Watch = {
	car: () -> Model?,
	onChanged: (fn: (Model?) -> ()) -> () -> (),
	destroy: () -> (),
}

local CLASS = table.freeze({ Humanoid = "Humanoid", Model = "Model" })
local SEAT_PART = "SeatPart"

local SkyCarSeatWatch = {}

function SkyCarSeatWatch.new(player: Player, names: Names): Watch
	local life = Scope.new()
	local characterScope = life:add(Scope.new())
	local current: Model? = nil
	local listeners: { (Model?) -> () } = {}
	local humanoid: Humanoid? = nil

	local function carOf(seat: BasePart?): Model?
		if seat == nil or not CollectionService:HasTag(seat, names.SeatTag) then
			return nil
		end
		local folder = workspace:FindFirstChild(names.CarFolder)
		local at: Instance? = seat
		while at ~= nil and at.Parent ~= folder do
			at = at.Parent
		end
		return if at ~= nil and at:IsA(CLASS.Model) then at :: Model else nil
	end

	local function settle()
		local h = humanoid
		local car = carOf(if h ~= nil then h.SeatPart else nil)
		if car == current then
			return
		end
		current = car
		for _, fn in table.clone(listeners) do
			fn(car)
		end
	end

	local function onCharacter(character: Model)
		characterScope:clean()
		humanoid = nil
		local found = character:WaitForChild(CLASS.Humanoid)
		if not found:IsA(CLASS.Humanoid) or character.Parent == nil then
			return
		end
		local h = found :: Humanoid
		humanoid = h
		characterScope:add(h:GetPropertyChangedSignal(SEAT_PART):Connect(settle))
		settle()
	end

	life:add(player.CharacterAdded:Connect(function(character: Model)
		task.spawn(onCharacter, character)
	end))
	life:add(player.CharacterRemoving:Connect(function()
		characterScope:clean()
		humanoid = nil
		settle()
	end))
	if player.Character ~= nil then
		task.spawn(onCharacter, player.Character)
	end

	local watch: Watch = {
		car = function(): Model?
			return current
		end,
		onChanged = function(fn: (Model?) -> ()): () -> ()
			table.insert(listeners, fn)
			return function()
				local at = table.find(listeners, fn)
				if at ~= nil then
					table.remove(listeners, at)
				end
			end
		end,
		destroy = function()
			life:clean()
		end,
	}
	return watch
end

return table.freeze(SkyCarSeatWatch)
