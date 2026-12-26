--!strict
-- ProfileState: the profile server's per-player state, one table in `states` for each player in this server. It is the
-- one type every profile module takes (ProfileSaves reads the save fields, ProfileLook the worn pieces, the area and
-- hook modules the rest), and the one place a new state is made.
--
--   ProfileState.reader(states) -> stateOf   the ready state for a Player, including leavers while grants settle
--   ProfileState.new(session) -> State   the state of a player who just joined: not ready, nothing worn or granted yet
-- State's fields: session (ProfileRules', the value stored at load plus this session's ledger), ready (the load has been
-- tried: requests apply from then), saving (a save in flight), saveWaiters (threads waiting for it to end), leaving (the
-- player has left: the leave's saves own the state), left (the leave has settled), leftWaiters (threads waiting for that:
-- BindToClose), due (os.clock of the next save, nil when none is set), token (the save timer's), equipsDirty (an equip
-- unsaved), title (the title shown, "" for none), flairKey (the flair last sent to Setting), welcomeSent, welcomeSaved (a
-- save granted the welcome), areas (entered this session), umbraEntered, skyNight (the night last counted in the Sky
-- Garden), area (the area the player's root is in, nil when none: ProfileAreaRun's Enter), warned (load and save warnings given), worn (by wearable slot: { id, model, top (its highest point over its
-- rig part's centre) }) and wornIn (the character they are on).
-- Types: Worn, State. Owner: the profile server (ServerScriptService.DalbitProfile.Profile). No test of its own: every
-- profile suite that builds a state goes through it.
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileState. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileState.luau.
local ProfileState = {}

export type Worn = { id: string, model: Model, top: number? }
export type State = {
	session: any,
	ready: boolean,
	saving: boolean,
	saveWaiters: { thread },
	leaving: boolean,
	left: boolean,
	leftWaiters: { thread },
	due: number?,
	token: number,
	equipsDirty: boolean,
	title: string?,
	flairKey: string?,
	welcomeSent: boolean,
	welcomeSaved: boolean,
	areas: { [string]: boolean },
	umbraEntered: boolean,
	skyNight: number?,
	area: string?,
	warned: { [string]: boolean },
	worn: { [string]: Worn },
	wornIn: Model?,
}

function ProfileState.reader(states: { [Player]: State }): (unknown) -> State?
	return function(player: unknown): State?
		if typeof(player) ~= "Instance" or not player:IsA("Player") then
			return nil
		end
		local state = states[player]
		return if state ~= nil and state.ready then state else nil
	end
end

function ProfileState.new(session: any): State
	return {
		session = session,
		ready = false,
		saving = false,
		saveWaiters = {},
		leaving = false,
		left = false,
		leftWaiters = {},
		due = nil,
		token = 0,
		equipsDirty = false,
		title = nil,
		flairKey = nil,
		welcomeSent = false,
		welcomeSaved = false,
		areas = {},
		umbraEntered = false,
		skyNight = nil,
		area = nil,
		warned = {},
		worn = {},
		wornIn = nil,
	}
end

return table.freeze(ProfileState)
