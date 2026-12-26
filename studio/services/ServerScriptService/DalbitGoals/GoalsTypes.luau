--!strict
-- GoalsTypes: the types the retention runtime's pure modules share (types only, nothing runs). The rules reach the
-- runtime as one injected Rules table (the ReplicatedStorage.DalbitGoals modules), and ProfileApi (mb1's
-- ServerScriptService.DalbitProfile.ProfileApi) as the structural Api below, so the offline tests drive both with
-- stand-ins. ModuleScript at ServerScriptService.DalbitGoals.GoalsTypes.
--
--   Who        a player (the tests pass stand-ins with a UserId)
--   Grant      one ProfileApi.granted payload
--   View       ProfileApi.read's result as far as the goals read it
--   Api        the ProfileApi functions the runtime calls
--   Rules      the shared rule modules and the names and values, passed in
--   Ctx, State, RulesView   GoalRules' context, state and view
--   Payload    what the owning client is sent: GoalRules.view and the FIRST NIGHT pill's words ("" for none)
export type Who = Player

export type Source = { token: string, at: number }
export type Grant = {
	at: number?,
	kind: string,
	points: number,
	id: string,
	area: string?,
	role: string?,
	jobStat: string?,
	star: string?,
	item: string?,
	count: number?,
	tableKey: string?,
}

export type RankInfo = { shifts: number, rank: string, nextAt: number?, nextName: string? }

export type View = {
	nightsOut: number,
	meals: number,
	album: { string },
	roles: { string },
	umbraFound: boolean?,
	authoritative: boolean?,
	goalLedger: boolean?,
	sessionId: string?,
	sessionOnly: boolean?,
	canGiftMoon: boolean?,
	ranks: { [string]: RankInfo },
}

export type Api = {
	goal: ((player: Who, op: { token: string, paymentId: string? }) -> boolean)?,
	Kind: { [string]: string },
	grantFixed: (player: any, id: string, points: number, word: string) -> boolean,
	grantPlay: (player: any, id: string, points: number, word: string) -> boolean,
	section: (player: any, name: string) -> { [string]: any }?,
	setSection: (player: any, name: string, data: { [string]: any }) -> (),
	read: (player: any) -> View?,
}

export type Rules = {
	GoalRules: typeof(require("../../ReplicatedStorage/DalbitGoals/GoalRules")),
	FirstNightRules: typeof(require("../../ReplicatedStorage/DalbitGoals/FirstNightRules")),
	MilestoneRules: typeof(require("../../ReplicatedStorage/DalbitGoals/MilestoneRules")),
	FlightRules: typeof(require("../../ReplicatedStorage/DalbitGoals/FlightRules")),
	Config: typeof(require("../../ReplicatedStorage/DalbitGoals/GoalsConfig")),
	Names: typeof(require("../../ReplicatedStorage/DalbitGoals/GoalsNames")),
}

-- GoalRules.Ctx, spelled out (its header is the contract)
export type Ctx = {
	now: number,
	daySeconds: number,
	seed: number,
	roles: { string },
	umbraFound: boolean,
	missingCard: boolean,
	canGiftMoon: boolean,
	nextRank: string?,
	shiftsToRank: number?,
}

-- the rules' State and View types, as GoalRules exports them
local GoalRules = require("../../ReplicatedStorage/DalbitGoals/GoalRules")
export type State = GoalRules.State
export type RulesView = GoalRules.View

export type Payload = { view: RulesView, pill: string }

return {}
