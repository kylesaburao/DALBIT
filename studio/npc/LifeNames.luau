--!strict
-- The house life's names (6b3-L, the Life split): every string the Life modules use as a name (instances they find
-- or make, attributes, want kinds and purposes, the party machine's states and events, the servers' states and goals,
-- Claims key prefixes), so no Life module writes one as a literal. Pure Luau: no Roblox API, so the offline tests read
-- it (studio/npc/tests/lifenames.luau).
--
-- The party machine's states and events are Machine's own (Machine.STATES, Machine.EVENTS), keyed by themselves. The
-- rest are Life's names for values other modules own, written here once: Staff's states and goals (Staff.luau's
-- GOALS), Service's job kinds, HouseRules' answers (clubRoom's sets, rejoin, unblock), the swing doors' attributes
-- (DoorSwing, a Build script), CelebRuntime's photographer post, Kitchen's riding stage.
--
--   LifeNames.State.<s>    -- a party's state (Machine.STATES): Arrive, Greet, Seek, ToSeats, Order, Wait, Stay, Pay,
--                          -- Leave, Gone
--   LifeNames.Event.<e>    -- a party machine's event (Machine.EVENTS): Arrived, Failed, Greeted, Found, NoSeats, ...
--   LifeNames.Want.<k>     -- a walker's want kind (LifeWalkers.runWant): Walk, Seat, Club, Follow, Ride, Stand
--   LifeNames.What.<w>     -- a Walk want's purpose, named in a reset's warning
--   LifeNames.Why.<r>      -- a walk's reasons (NpcWalk.walkTo's NoPath, LifeWalk's Halted and error)
--   LifeNames.Goal.<g>, LifeNames.StaffEvent.<e>, LifeNames.Server.<s> -- Staff's goals, the events a server's walk
--                          -- reports (Staff.handle) and its states
--   LifeNames.Job.<k>, LifeNames.Role.<r> -- Service's job kinds (Service.KIND itself), the roster's roles Life tells
--                          -- apart
--   LifeNames.Side.<s>     -- a counter's side (HouseRules.post): N, S, E, W
--   LifeNames.Key.<k>      -- Claims and service-queue key prefixes: Lobby, Bill, Visit and their separator
--   LifeNames.Set.<s>      -- the club's spot sets (HouseRules.clubRoom): Vip, Stand, Pit
--   LifeNames.Rejoin.<r>   -- HouseRules.rejoin's answers: Seat, Club, Stand, Party
--   LifeNames.Unblock.Cab  -- HouseRules.unblock's in-the-car answer
--   LifeNames.Anim.<a>     -- Kit.Npc.Anim keys Life plays by name
--   LifeNames.Group.<g>    -- NpcWalk.stats groups (house, staff); LifeNames.Stat.<s> its counts Life adds to
--   LifeNames.Attr.<a>     -- attributes on instances Life does not own (the swing doors')
--   LifeNames.Inst.<i>     -- instances Life makes or finds by name (its folders, the Building, a character's parts)
--   LifeNames.Module.<m>   -- modules Life requires or finds by name, and their folders
--   LifeNames.Class.<c>    -- class names Life finds children by (FindFirstChildOfClass)
--   LifeNames.Post.Photo   -- a visit's photographer's post (CelebRuntime's)
--   LifeNames.Stage.Ride   -- a Kitchen ticket's riding stage
--   LifeNames.GuestName    -- a plain guest's name prefix (GuestName .. party id .. GuestSep .. index)
-- Mirror of studio/npc/LifeNames.luau in the project folder.

-- the machine and the queue: by instance in the place, by path in the offline tests
local folder: any = if script then script.Parent else nil
local Machine = require(if folder then folder.Machine else "./Machine") :: any
local Service = require(if folder then folder.Service else "./Service") :: any

local LifeNames = {}

local function keyed(list: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for _, name in list do
		out[name] = name
	end
	return table.freeze(out)
end

LifeNames.State = keyed(Machine.STATES)
LifeNames.Event = keyed(Machine.EVENTS)

LifeNames.Want = keyed({ "Walk", "Seat", "Club", "Follow", "Ride", "Stand" })
LifeNames.What = keyed({
	"Greet",
	"Regroup",
	"Spot",
	"Gather",
	"Board",
	"Pickup",
	"Post",
	"Table",
	"Landing",
	"Lift",
	"Exit",
	"Ride",
})
LifeNames.Why = table.freeze({ NoPath = "NoPath", Halted = "Halted", Error = "error" })

LifeNames.Goal = keyed({ "Pickup", "Ride", "Post", "Lift" })
LifeNames.StaffEvent = keyed({ "Arrived", "Failed" })
LifeNames.Server = keyed({ "AtPost", "ToLift", "Acting", "ToTable", "ToPickup", "AtPickup", "Riding" })
LifeNames.Job = Service.KIND
LifeNames.Role = keyed({ "Server", "Host" })

LifeNames.Side = keyed({ "N", "S", "E", "W" })
LifeNames.Key = table.freeze({ Lobby = "Lobby:", Bill = "Bill:", Visit = "Visit:", Sep = ":" })
LifeNames.Set = keyed({ "Vip", "Stand", "Pit" })
LifeNames.Rejoin = keyed({ "Seat", "Club", "Stand", "Party" })
LifeNames.Unblock = keyed({ "Cab" })
LifeNames.Anim = keyed({ "Eat", "Drink", "Bow", "Cook", "CarryTray" })
LifeNames.Group = table.freeze({ House = "house", Staff = "staff" })
LifeNames.Stat = table.freeze({ StepOuts = "stepOuts" })

LifeNames.Attr = keyed({ "HoldOpen", "Open", "SwingTime" })
LifeNames.Inst = keyed({
	"DalbitHouse",
	"HostLine",
	"DalbitHouseParked",
	"Dalbit",
	"Building",
	"HumanoidRootPart",
	"Head",
	"SkySync",
})
LifeNames.Module = keyed({
	-- the build's data
	"DalbitBuild",
	"Kit",
	"BuildingFrame",
	"FloorLanding",
	"Plan",
	"Build",
	"Circulation",
	-- DalbitNpcs' modules
	"Machine",
	"Service",
	"Seating",
	"Population",
	"Staff",
	"Claims",
	"SeatGroups",
	"NpcBody",
	"NpcWalk",
	"NpcLooks",
	"HouseLooks",
	"ClubSpots",
	"HouseRules",
	"Clubbers",
	"Kitchen",
	"FoodBus",
	"StaffBus",
	"HostDesk",
	"StaffLines",
	"StaffSpeech",
	"Crowd",
	-- the other systems', found on first use
	"DalbitLifts",
	"Lifts",
	"ServiceLift",
	"DalbitClub",
	"EventLooks",
	"ClubberLookData",
	"ClubLooks",
	"DalbitSky",
	"NightCount",
	"DalbitCeleb",
	"Celeb",
	"StreetGuests",
	"DalbitFood",
	"Eat",
	"MenuData",
	"DalbitPlayer",
	"Tipsy",
	"SprintRules",
	"SeatPoseNames",
})
LifeNames.Class = keyed({ "Humanoid", "BubbleChatConfiguration" })
LifeNames.Post = keyed({ "Photo" })
LifeNames.Stage = table.freeze({ Ride = "ride" })
LifeNames.GuestName = "Guest"
LifeNames.GuestSep = "_"

return table.freeze(LifeNames)
