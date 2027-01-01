--!strict
-- The lift client's shared context (LiftClient's parts: LiftDoors, LiftDisplays, LiftHud, LiftRide, LiftPrompts,
-- LiftLoad): what the server publishes in ReplicatedStorage.DalbitLifts (Config, the car states under Cars, Halls,
-- LiftRequest; Lifts' header has the contract), the house UI kit's values (ReplicatedStorage.DalbitDisplay, Kit.Display)
-- and the lifts' tagged parts as they stream in and out. Made once by LiftClient (LiftWorld.new) and handed to every
-- part; it reads only.
--
--   LiftWorld.new(folder, player, own) -> World   folder: ReplicatedStorage.DalbitLifts; own: takes each connection
--       for the session's cleanup (LiftClient's Scope). It yields until the server has published Config (on
--       ChildAdded, with no infinite-yield warning), then reads it
-- The World's fields:
--   config, cars, request, player, own       the published folders, the remote, the local player, the cleanup
--   cfg(name), attr(o, name), kit(name)      Config's attribute, an instance's attribute, Kit.Display's entry by name
--   floors, number                           every live floor key (Moonlight's lowest first, then each tower bank's,
--                                            lowest first), key -> counter number
--   groups                                   the floor keys of each bank group (Moonlight's, then each tower bank's),
--                                            each lowest first: a ride's counter maps its numbers within its group
--   figure(key)                              the figure a floor shows: a tower floor's label (Config's Fig_), else
--                                            its key
--   names(key) -> (ko, en)                   a floor's Korean and English names, empty for none
--   listed(list, key)                        whether key is one of list's keys (LiftNames.Separator)
--   carOf(part), standsAt(s, floor)          a tagged part's car state (its LiftCar, found once per part); whether car
--                                            state s stands (not riding) at floor
--   doorFrac(s, t), shown(s, t)              how far car state s's doors are open at server time t; what its counter
--                                            shows then (the floor label, and the floor whose names go with it: during
--                                            a ride the number runs from the start floor's to the destination's, and
--                                            below the street only the ride's stops show: LiftRead.counter)
--   halls()                                  the Halls Configuration (the lit hall calls), or nil while none is published
--   aboardName(), aboard(), riding()         the car the player's PlayerAttribute names, its state; riding returns
--                                            that state and the living rider's Humanoid while riding with a root
--   calm()                                   whether the player has reduce motion on (Config's ReduceMotion attribute)
--   look, glide, period                      Kit.Display's spacing, glide, arrow and pulse values (LiftGui.Look), and
--                                            the arrow's ArrowGlide and ArrowPeriod
--   leaves, displays, strips, callPanels, leds   the tagged parts present now (LeafTag: leaf -> the CFrame it was first
--                                            seen at; DisplayTag, HeldTag, CallTag, CallLedTag: part -> true); written
--                                            only by this module's tag watch
--   wake                                     which car states, and the player, have per-frame work (LiftWake): marked
--                                            as a car state's or the player's attribute changes, the Halls' lamps
--                                            change (and a car named in them keeps its hold), reduce motion turns
--                                            on or off, or a tagged part arrives; the frame in LiftClient asks it
--   follow(set, added, removed)              for one of the part -> true sets above: added(part) for each part in it
--                                            now and as each arrives, removed(part) as each leaves (after the set has
--                                            dropped it); either may be nil. Called from the tag watch's connections,
--                                            which are the session's, so a follower holds no connection of its own
--   LiftWorld.carModel(w, s)                 the car model for a state, if available on this client
-- Types: World, Own, Follower.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftWorld. Mirror of studio/lifts/client/LiftWorld.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local N = require("./LiftNames")
local LiftGui = require("./LiftGui")
local LiftRead = require("./LiftRead")
local LiftWake = require("./LiftWake")

local ATTR, CONFIG, LOOK = N.Attr, N.Config, N.Look

local LiftWorld = {}

export type Own = (RBXScriptConnection) -> ()
-- a part's arrival or leaving, for follow
export type Follower = (BasePart) -> ()
-- one set's followers, called in the order they were added
type Hook = { added: Follower?, removed: Follower? }
type PartSet = { [BasePart]: boolean }
export type World = {
	config: Instance,
	cars: Instance,
	request: RemoteEvent,
	player: Player,
	own: Own,
	cfg: (string) -> any,
	attr: (Instance, string) -> any,
	kit: (string) -> any,
	floors: { string },
	number: { [string]: number },
	groups: { { string } },
	figure: (string) -> string,
	names: (string?) -> (string, string),
	listed: (string, string?) -> boolean,
	carOf: (Instance) -> Instance?,
	standsAt: (Instance, string) -> boolean,
	doorFrac: (Instance, number) -> number,
	shown: (Instance, number) -> (string, string?),
	halls: () -> Instance?,
	aboardName: () -> string?,
	aboard: () -> Instance?,
	riding: () -> (Instance?, Humanoid?),
	calm: () -> boolean,
	look: LiftGui.Look,
	glide: number,
	period: number,
	leaves: { [BasePart]: CFrame },
	displays: { [BasePart]: boolean },
	strips: { [BasePart]: boolean },
	callPanels: { [BasePart]: boolean },
	leds: { [BasePart]: boolean },
	follow: (set: PartSet, added: Follower?, removed: Follower?) -> (),
	wake: LiftWake.Wake,
}

local NO_TEXT = ""

function LiftWorld.carModel(w: World, s: Instance): Model?
	local folder = workspace:FindFirstChild(w.cfg(CONFIG.Folder))
	local found = if folder ~= nil then folder:FindFirstChild(s.Name) else nil
	return if found ~= nil and found:IsA(N.Class.Model) then found :: Model else nil
end

-- tag's parts kept in into (part -> value(part)) as they stream in and out, each arrival and leaving told to hooks (the
-- set's followers); each connection the session's
local function watch<T>(own: Own, tag: string, into: { [BasePart]: T }, value: (BasePart) -> T, hooks: { Hook })
	local function add(part: Instance)
		if part:IsA(N.Class.BasePart) then
			local p = part :: BasePart
			into[p] = value(p)
			for _, hook in hooks do
				if hook.added ~= nil then
					hook.added(p)
				end
			end
		end
	end
	own(CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	own(CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part: Instance)
		local p = part :: BasePart
		if into[p] == nil then
			return -- not one of the set's (not a BasePart): nothing to drop
		end
		into[p] = nil
		for _, hook in hooks do
			if hook.removed ~= nil then
				hook.removed(p)
			end
		end
	end))
	for _, part in CollectionService:GetTagged(tag) do
		add(part)
	end
end

local function present(): boolean
	return true
end

-- Kit.Display's spacing system, glide, arrow and pulse, read by name, for LiftGui
local function lookOf(kit: (string) -> any): LiftGui.Look
	return {
		ReferenceHeight = kit(LOOK.ReferenceHeight),
		MinScale = kit(LOOK.MinScale),
		MaxScale = kit(LOOK.MaxScale),
		Unit = kit(LOOK.Unit),
		ChipPaddingX = kit(LOOK.ChipPaddingX),
		ChipHeight = kit(LOOK.ChipHeight),
		RowGap = kit(LOOK.RowGap),
		PanelPadding = kit(LOOK.PanelPadding),
		SectionGap = kit(LOOK.SectionGap),
		ScreenMargin = kit(LOOK.ScreenMargin),
		ArrowGlide = kit(LOOK.ArrowGlide),
		ArrowAspect = kit(LOOK.ArrowAspect),
		ArrowRound = kit(LOOK.ArrowRound),
		CarPulse = kit(LOOK.CarPulse),
		CarPulseDim = kit(LOOK.CarPulseDim),
	}
end

-- the followers' list of set (a part -> true set of w's), made on first use
local function hooksOf(hooks: { [PartSet]: { Hook } }, set: PartSet): { Hook }
	local list = hooks[set]
	if list == nil then
		list = {}
		hooks[set] = list
	end
	return list
end

-- a leaf, display, held strip or LED arriving: its car's state (every state, for a part with no car) is marked, so the
-- next frame draws it; leaving, it is passed to forget
local function touchOf(w: World, forget: Follower): Hook
	return {
		removed = forget,
		added = function(part: BasePart)
			local s = w.carOf(part)
			if s ~= nil then
				w.wake.mark(s)
			else
				w.wake.markAll()
			end
		end,
	}
end

-- the tag watches: every tagged part the client draws or toggles, each part -> true set's arrivals and leavings told to
-- its followers (hooks), and a drawn part's arrival to the wake
local function watchAll(w: World, hooks: { [PartSet]: { Hook } }, forget: Follower)
	local cfg = w.cfg
	local touch = touchOf(w, forget)
	local function listOf(set: PartSet): { Hook }
		local list = hooksOf(hooks, set)
		table.insert(list, 1, touch)
		return list
	end
	watch(w.own, cfg(CONFIG.LeafTag), w.leaves, function(part: BasePart): CFrame
		return part.CFrame
	end, { touch })
	watch(w.own, cfg(CONFIG.DisplayTag), w.displays, present, listOf(w.displays))
	watch(w.own, cfg(CONFIG.CallTag), w.callPanels, present, hooksOf(hooks, w.callPanels))
	watch(w.own, cfg(CONFIG.HeldTag), w.strips, present, listOf(w.strips))
	local ledTag = cfg(CONFIG.CallLedTag) -- Lifts' Config publishes it (Kit.Lifts)
	if ledTag ~= nil then
		watch(w.own, ledTag, w.leds, present, listOf(w.leds))
	end
end

-- the Config names LiftRead.floorTables reads
local FLOOR_NAMES: LiftRead.FloorNames = table.freeze({
	Floors = CONFIG.Floors,
	Towers = CONFIG.Towers,
	Ground = CONFIG.GroundN,
	Number = N.Prefix.Number,
	Tower = N.Prefix.Tower,
	Separator = N.Separator,
})

-- the figure floor key shows: its Fig_ (a tower floor's label), else the key
local function figureOf(cfg: (string) -> any, key: string): string
	local figure = cfg(N.Prefix.Figure .. key)
	return if figure ~= nil then figure else key
end

-- an instance's attribute (a car state's, ReplicatedStorage.DalbitLifts.Cars.<car>, or a tagged part's), as read
local function attr(o: Instance, name: string): any
	return o:GetAttribute(name)
end

-- the Korean and English names of floor key (Config's), empty for none
local function namesOf(cfg: (string) -> any, key: string?): (string, string)
	if key == nil then
		return NO_TEXT, NO_TEXT
	end
	local ko, en = cfg(N.Prefix.Ko .. key), cfg(N.Prefix.En .. key)
	return if ko ~= nil then ko else NO_TEXT, if en ~= nil then en else NO_TEXT
end

-- the car state under cars a tagged part names (its LiftCar), or nil
local function carIn(cars: Instance, part: Instance): Instance?
	local name = attr(part, ATTR.LiftCar)
	return if name ~= nil then cars:FindFirstChild(name) else nil
end

local function standsAt(s: Instance, floor: string): boolean
	return attr(s, ATTR.Floor) == floor and not attr(s, ATTR.Riding)
end

local function doorFrac(s: Instance, t: number): number
	return LiftRead.doorFrac(
		attr(s, ATTR.DoorState),
		attr(s, ATTR.DoorFrom),
		attr(s, ATTR.DoorT0),
		attr(s, ATTR.DoorDuration),
		t,
		N.Door
	)
end

-- what car state s's counter shows at time t, by the floors' tables (LiftRead.counter: a ride's numbers within its
-- destination's group, a below-street ride's own stops for the numbers no stop has) and the floors' figures (figure)
local function shownOf(
	tables: LiftRead.FloorTables,
	figure: (string) -> string,
	s: Instance,
	t: number
): (string, string?)
	if attr(s, ATTR.Riding) then
		local b = attr(s, ATTR.RideTo)
		local n, key =
			LiftRead.counter(tables, attr(s, ATTR.RideFrom), b, attr(s, ATTR.RideT0), attr(s, ATTR.RideDuration), t)
		if n ~= nil then
			return if key ~= nil then figure(key) else tostring(n), b
		end
	end
	local floor = attr(s, ATTR.Floor)
	return if floor ~= nil then figure(floor) else NO_TEXT, floor
end

-- car state s while it rides and player's character is alive with a root, else nil
local function ridingOf(s: Instance?, player: Player): (Instance?, Humanoid?)
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass(N.Class.Humanoid) :: Humanoid? else nil
	if
		s ~= nil
		and attr(s, ATTR.Riding)
		and humanoid ~= nil
		and humanoid.Health > 0
		and (humanoid.RootPart :: BasePart?) ~= nil
	then
		return s, humanoid
	end
	return nil, nil
end

-- folder's child named name, looked up again after each ChildAdded until it is there (no timeout and no warning:
-- Lifts.start publishes Config last, after building every car and landing, which can take longer than WaitForChild's
-- warning allows). Several children can replicate in one step and a ChildAdded fired between two waits is missed, so
-- the lookup, not the event's child, decides.
local function arrived(folder: Instance, name: string): Instance
	while true do
		local found = folder:FindFirstChild(name)
		if found ~= nil then
			return found
		end
		folder.ChildAdded:Wait()
	end
end

-- the names of the cars the lit hall calls name (a lamp's value is its car's name, "" while unassigned)
local function namedIn(halls: Instance?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if halls ~= nil then
		for _, car in halls:GetAttributes() do
			if type(car) == "string" and car ~= NO_TEXT then
				out[car] = true
			end
		end
	end
	return out
end

-- the connections that mark the wake: each car state's attributes (and states added later), the Halls' lamps, the
-- player's PlayerAttribute, ReduceMotion and character
local function watchChanges(w: World, folder: Instance, setNamed: (Instance?) -> ())
	local wake, own, player = w.wake, w.own, w.player
	local function watchCar(s: Instance)
		wake.track(s)
		own(s.AttributeChanged:Connect(function()
			wake.mark(s)
		end))
	end
	for _, s in w.cars:GetChildren() do
		watchCar(s)
	end
	own(w.cars.ChildAdded:Connect(watchCar))
	local hallsName = w.cfg(CONFIG.HallsName) -- Lifts' Config publishes it (Kit.Lifts)
	local function named(halls: Instance?)
		setNamed(halls)
		wake.markAll()
	end
	local function watchHalls(halls: Instance)
		named(halls)
		own(halls.AttributeChanged:Connect(function()
			named(halls)
		end))
	end
	if hallsName ~= nil then
		own(folder.ChildAdded:Connect(function(child: Instance)
			if child.Name == hallsName then
				watchHalls(child)
			end
		end))
		local halls = w.halls()
		if halls ~= nil then
			watchHalls(halls)
		end
	end
	local function markPlayer()
		wake.mark(LiftWake.Player)
	end
	wake.track(LiftWake.Player)
	local carName, motion = w.cfg(CONFIG.PlayerAttribute), w.cfg(CONFIG.ReduceMotion)
	if carName ~= nil then
		own(player:GetAttributeChangedSignal(carName):Connect(markPlayer))
	end
	if motion ~= nil then
		own(player:GetAttributeChangedSignal(motion):Connect(wake.markAll))
	end
	own(player.CharacterAdded:Connect(markPlayer))
	own(player.CharacterRemoving:Connect(markPlayer))
end

function LiftWorld.new(folder: Instance, player: Player, own: Own): World
	local config = arrived(folder, N.Inst.Config) -- parented last, so Cars, the Halls and LiftRequest are there by now
	local cars = folder:WaitForChild(N.Inst.Cars)
	local request = folder:WaitForChild(N.Inst.Request) :: RemoteEvent
	local display = ReplicatedStorage:WaitForChild(N.Module.Display) -- Kit.Display, the house UI kit
	local function cfg(name: string): any
		return config:GetAttribute(name)
	end
	local function kit(name: string): any
		return display:GetAttribute(name)
	end
	local tables = LiftRead.floorTables(cfg, FLOOR_NAMES)
	if tables.street == nil then
		warn("LiftWorld: Config has no " .. CONFIG.GroundN .. "; a below-street ride's counter shows its bare numbers")
	end
	local function figure(key: string): string
		return figureOf(cfg, key)
	end
	local hallsName = cfg(CONFIG.HallsName) -- Lifts' Config publishes it (Kit.Lifts)
	local function aboardName(): string?
		return attr(player, cfg(CONFIG.PlayerAttribute))
	end
	local function aboard(): Instance?
		local name = aboardName()
		return if name ~= nil then cars:FindFirstChild(name) else nil
	end
	local owner: { [Instance]: Instance } = {} -- part -> its car state, found once, dropped as the part leaves
	local named: { [string]: boolean } = {} -- the cars the lit hall calls name
	local heldName = cfg(CONFIG.HeldAttribute) -- the attribute a held car carries
	local function hold(key: any, t: number): number
		if key == LiftWake.Player then
			return if aboardName() ~= nil then math.huge else -math.huge
		end
		local s = key :: Instance
		return LiftWake.carHold(
			attr(s, ATTR.Riding) == true,
			attr(s, heldName) == true,
			named[s.Name] == true,
			attr(s, ATTR.DoorState),
			attr(s, ATTR.DoorT0),
			attr(s, ATTR.DoorDuration),
			t,
			N.Door
		)
	end
	local hooks: { [PartSet]: { Hook } } = {} -- each set's followers (follow)
	local function follow(set: PartSet, added: Follower?, removed: Follower?)
		table.insert(hooksOf(hooks, set), { added = added, removed = removed })
		if added ~= nil then
			for part in set do
				added(part)
			end
		end
	end
	local w: World = {
		config = config,
		cars = cars,
		request = request,
		player = player,
		own = own,
		cfg = cfg,
		attr = attr,
		kit = kit,
		floors = tables.floors,
		number = tables.number,
		groups = tables.groups,
		figure = figure,
		names = function(key: string?): (string, string)
			return namesOf(cfg, key)
		end,
		listed = function(list: string, key: string?): boolean
			return LiftRead.listed(list, key, N.Separator)
		end,
		carOf = function(part: Instance): Instance?
			local s: Instance? = owner[part]
			if s == nil then
				s = carIn(cars, part)
				if s ~= nil then
					owner[part] = s
				end
			end
			return s
		end,
		standsAt = standsAt,
		doorFrac = doorFrac,
		shown = function(s: Instance, t: number): (string, string?)
			return shownOf(tables, figure, s, t)
		end,
		halls = function(): Instance?
			return if hallsName ~= nil then folder:FindFirstChild(hallsName) else nil
		end,
		aboardName = aboardName,
		aboard = aboard,
		riding = function(): (Instance?, Humanoid?)
			return ridingOf(aboard(), player)
		end,
		calm = function(): boolean
			local name = cfg(CONFIG.ReduceMotion)
			return name ~= nil and attr(player, name) == true
		end,
		look = lookOf(kit),
		glide = kit(LOOK.ArrowGlide),
		period = kit(LOOK.ArrowPeriod),
		leaves = {},
		displays = {},
		strips = {},
		callPanels = {},
		leds = {},
		follow = follow,
		wake = LiftWake.new(kit(LOOK.InvertFade), hold),
	}
	watchChanges(w, folder, function(halls: Instance?)
		named = namedIn(halls)
	end)
	watchAll(w, hooks, function(part: BasePart)
		owner[part] = nil
	end)
	return w
end

return table.freeze(LiftWorld)
