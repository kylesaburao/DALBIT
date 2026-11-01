--!strict
-- The tablets (part of the food loop, Food.server): one per grill (FoodModels.tablet, attributes Kit.Grills.Key and
-- Kit.Food.Menu.PlaceAttribute), at the grill Part's TabletAt CFrame or else at the table's unseated end, with a
-- ProximityPrompt that opens the MENU panel (MenuServer.showMenu) for a player whose place is at that table
-- (Setting.assigned, brief 22 item 32; their client alone shows it); and one at each tablet place's Attachment
-- (Tables.syncPlaces; its WorldCFrame), its key the place's key and its Place the place's menu place, with the same
-- prompt for a player seated on one of its seats; built again when the Attachment, its place or its
-- Table.TabletPlaceTabletAttribute changes (none where that is false, Tables.hasTablet), destroyed when it goes. Every
-- seat of a tablet place also carries its own MENU prompt (the tablet prompt's words and look, tagged
-- Table.SeatPromptTag, shown to its occupant alone by ReplicatedStorage.DalbitFood.SeatMenuClient): its occupant's
-- press opens MENU for the seat's key. Each tablet's note (FoodModels.note) shows what the table's seated players'
-- meals say (FoodRules.tabletNote).
--
--   FoodTablets.new(m, world, st) -> FoodTablets   m: { Kit, Tables, Setting, FoodRules, FoodModels, MenuServer };
--       world: FoodWorld's; st: FoodState's
--   placeTablet(key)            a grill's tablet at its spot (tabletSpot), listing the default place's menu; marks the
--       key's tablet tried (false) first, so a table with no spot gets none
--   syncPlaceTablets()          the tablet places' tablets and every tablet place seat's MENU prompt, made to match
--       Tables.syncPlaces
--   placeOf(key) -> string      the place a table serves: a tablet place's own, else its tablet's, else the default
--   notes(says)                 each table's tablet note, set when it changes; says: key -> { onItsWay, checked } over
--       the meals seated now
--   reset()                     forgets the tablet places' records (a new Building)
-- Values: Kit.Food.Table (PromptName, ActionText, ObjectText, HoldDuration, Distance, Reach, SeatPromptTag,
-- TabletInset), Kit.Food.Menu (DefaultPlace, PlaceAttribute), Kit.Grills (Key, Tag, TabletAt), Kit.Detail.GRATE_DROP.
local FoodNames = (require(if script then script.Parent.FoodNames else "./FoodNames") :: any) :: typeof(require(
	"./FoodNames"
))
local FoodState = (require(if script then script.Parent.FoodState else "./FoodState") :: any) :: typeof(require(
	"./FoodState"
))

-- the shared state's types (FoodState's; a module's exported types reach only a plain require, which the place's
-- sibling require is not)
type State = typeof(FoodState.new())

local RIG, PREFIX = FoodNames.RIG, FoodNames.PREFIX

-- Instances and CFrames, typed as any so the offline luau-analyze, which has no Roblox type definitions, reports only
-- real problems
type Inst = any

export type Says = { [string]: { onItsWay: boolean, checked: boolean } }

export type FoodTablets = {
	placeTablet: (key: string) -> (),
	syncPlaceTablets: () -> (),
	placeOf: (key: string) -> string,
	notes: (says: Says) -> (),
	reset: () -> (),
}

local FoodTabletsModule = {}

function FoodTabletsModule.new(m: any, world: any, st: State): FoodTablets
	local Kit, Tables, Setting, FoodRules, FoodModels, MenuServer =
		m.Kit, m.Tables, m.Setting, m.FoodRules, m.FoodModels, m.MenuServer
	local T, N = Kit.Food.Table, Kit.Grills

	-- where the tablet's foot stands, turned as the diners face (a world CFrame): the grill Part's TabletAt, else the
	-- table's unseated end: the long axis is the one its seats spread less across; the end is the top's furthest reach
	-- along it (the parts whose top is the table top), TabletInset in, turned as a diner facing that end
	local function tabletSpot(key: string): Inst?
		local part = Tables.partOf(key)
		local at = part and part:GetAttribute(N.TabletAt)
		if typeof(at) == "CFrame" then
			return at
		end
		local model = Tables.modelOf(key)
		local plane = Tables.plane(key)
		if not model or not plane then
			return nil
		end
		local centre = plane.Position
		local topY = centre.Y + Kit.Detail.GRATE_DROP
		local sx, sz = 0, 0
		for _, seat in Tables.seatsOf(key) do
			local d = seat.Position - centre
			sx += math.abs(d.X)
			sz += math.abs(d.Z)
		end
		local along = if sx > sz then Vector3.zAxis else Vector3.xAxis
		local reach = 0
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= N.Tag then
				local cf, size = p.CFrame, p.Size
				local half = Vector3.new(
					math.abs(cf.XVector.X) * size.X + math.abs(cf.YVector.X) * size.Y + math.abs(cf.ZVector.X) * size.Z,
					math.abs(cf.XVector.Y) * size.X + math.abs(cf.YVector.Y) * size.Y + math.abs(cf.ZVector.Y) * size.Z,
					math.abs(cf.XVector.Z) * size.X + math.abs(cf.YVector.Z) * size.Y + math.abs(cf.ZVector.Z) * size.Z
				) / 2
				if math.abs(p.Position.Y + half.Y - topY) <= Kit.Detail.GRATE_DROP / 2 then
					reach = math.max(reach, math.abs((p.Position - centre):Dot(along)) + math.abs(half:Dot(along)))
				end
			end
		end
		if reach <= T.TabletInset then
			return nil
		end
		local mid = Vector3.new(centre.X, topY, centre.Z)
		local spot = mid + along * (reach - T.TabletInset)
		return CFrame.lookAt(spot, spot + (spot - mid))
	end

	-- a MENU prompt with the tablet's words and look, unparented (its Triggered dies with it)
	local function menuPrompt(): Inst
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = T.PromptName
		prompt.ActionText = T.ActionText
		prompt.ObjectText = T.ObjectText
		prompt.HoldDuration = T.HoldDuration
		prompt.MaxActivationDistance = T.Distance
		prompt.RequiresLineOfSight = false
		return prompt
	end

	-- a table's tablet at `at` (its foot, turned as its diners face), carrying the table's key (Kit.Grills.Key) and its
	-- menu place, with its note and its MENU prompt; it becomes the key's state's tablet
	local function buildTablet(key: string, at: Inst, place: string)
		local s = FoodState.stateOf(st, key)
		-- built unturned at its spot, then pivoted onto the CFrame (its pivot is its foot)
		local x, y, z = world.planOf(at.Position)
		local built = FoodModels.tablet(world.tabletsRoot, x, y, z, 0)
		built.model:PivotTo(at)
		built.model.Name = PREFIX.Tablet .. key
		built.model:SetAttribute(N.Key, key)
		built.model:SetAttribute(Kit.Food.Menu.PlaceAttribute, place)
		-- the tablet's note: a line or two of words on its screen (FoodModels.note), off until there is one
		s.note, s.noteText = FoodModels.note(built.screen), nil
		local prompt = menuPrompt()
		prompt.Parent = built.tablet
		prompt.Triggered:Connect(function(player: Inst)
			local character = player.Character
			local rootPart = character and character:FindFirstChild(RIG.Root)
			-- only the table's diners (item 32: their place is there, seated or away within its hold), or at a tablet
			-- place (which holds no place) a player seated on its seats; the clients hide it from everyone else
			-- (PlaceClient)
			local mine = if Tables.placeOf(key) then world.seatOf(player) == key else Setting.assigned(player, key)
			if mine and rootPart and (rootPart.Position - built.tablet.Position).Magnitude <= T.Distance + T.Reach then
				MenuServer.showMenu(player, key)
			end
		end)
		s.tablet = built.model
	end

	local function placeTablet(key: string)
		FoodState.stateOf(st, key).tablet = false -- tried: a table with no spot gets none
		local at = tabletSpot(key)
		if at then
			buildTablet(key, at, Kit.Food.Menu.DefaultPlace)
		end
	end

	-- the tablet places' records: what each tablet was built for (tried once: a failed build is not retried every pass)
	local placeTablets: { [string]: { anchor: Inst, place: string, tablet: boolean } } = {}
	-- every tablet place seat's MENU prompt: a press by the seat's occupant opens MENU for the key it was made for
	-- while the seat is still that key's. Seat -> { prompt, key }
	local seatPrompts: { [Inst]: { prompt: Inst, key: string } } = {}
	local function seatPrompt(seat: Inst, key: string): Inst
		local prompt = menuPrompt()
		prompt:AddTag(T.SeatPromptTag)
		prompt.Triggered:Connect(function(player: Inst)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass(RIG.Humanoid)
			if humanoid and seat.Occupant == humanoid and Tables.ofSeat(seat) == key then
				MenuServer.showMenu(player, key)
			end
		end)
		prompt.Parent = seat
		return prompt
	end

	local function syncSeatPrompts()
		local want: { [Inst]: string } = {}
		for _, key in Tables.places() do
			for _, seat in Tables.seatsOf(key) do
				if Tables.ofSeat(seat) == key then
					want[seat] = key
				end
			end
		end
		for seat, rec in seatPrompts do
			if want[seat] ~= rec.key or rec.prompt.Parent ~= seat then
				rec.prompt:Destroy()
				seatPrompts[seat] = nil
			end
		end
		for seat, key in want do
			if not seatPrompts[seat] and seat.Parent then
				seatPrompts[seat] = { prompt = seatPrompt(seat, key), key = key }
			end
		end
	end

	local function dropTablet(key: string)
		local s = st.tables[key]
		if s and s.tablet then
			s.tablet:Destroy()
		end
		FoodState.drop(st, key)
	end

	local function syncPlaceTablets()
		Tables.syncPlaces()
		local live = {}
		for _, key in Tables.places() do
			live[key] = true
			local anchor, place = Tables.anchorOf(key), Tables.placeOf(key)
			local tablet = Tables.hasTablet(key)
			local had = placeTablets[key]
			if not had or had.anchor ~= anchor or had.place ~= place or had.tablet ~= tablet then
				dropTablet(key)
				placeTablets[key] = { anchor = anchor, place = place, tablet = tablet }
				if tablet then
					local ok, err = pcall(buildTablet, key, anchor.WorldCFrame, place)
					if not ok then
						warn("FoodTablets: the tablet at " .. key .. ": " .. tostring(err))
					end
				end
			end
		end
		syncSeatPrompts()
		for key in placeTablets do
			if not live[key] then
				dropTablet(key)
				placeTablets[key] = nil
			end
		end
	end

	local function placeOf(key: string): string
		local s = st.tables[key]
		local tablet: any = if s ~= nil then s.tablet else nil
		local fromTablet = if tablet then tablet:GetAttribute(Kit.Food.Menu.PlaceAttribute) else nil
		return Tables.placeOf(key) or fromTablet or Kit.Food.Menu.DefaultPlace
	end

	local function notes(says: Says)
		for key, s in st.tables do
			if s.note then
				local say = says[key]
				local lines =
					FoodRules.tabletNote(say ~= nil and say.onItsWay, say ~= nil and say.checked, Kit.Food.Menu)
				local text = if lines then table.concat(lines, "\n") else ""
				if text ~= s.noteText then
					s.noteText = text
					FoodModels.setNote(s.note, lines)
				end
			end
		end
	end

	return {
		placeTablet = placeTablet,
		syncPlaceTablets = syncPlaceTablets,
		placeOf = placeOf,
		notes = notes,
		reset = function()
			table.clear(placeTablets)
		end,
	}
end

return table.freeze(FoodTabletsModule)
