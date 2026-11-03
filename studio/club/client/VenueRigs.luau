--!strict
-- The show rigs' venues and sessions (brief 41 item 21, docs/detail-notes/show-control/venues.md sections 2 to 4): the
-- pure half of the venue runner, so the client script that finds rigs by tag is thin glue and the offline tests drive
-- this. No Roblox API: a rig is any key the caller passes (the runtime's rig Model), and its venue attribute's value is
-- read by the caller and passed in.
--   VenueRigs.resolve(attr, venues, names) -> (Venue?, string?)
--     the rig's venue entry from its venue attribute's value (names.Attr.Venue): nil reads as names.Default (a rig built
--     before the build turn tags it), a string as that venue id; the entry venues holds under the id (Kit.ShowVenues),
--     or nil and the reason when the value isn't a string or names no venue
--   VenueRigs.registry(deps) -> Registry
--     the runner's sessions, one per rig (deps.start makes one for a rig and its venue entry, deps.stop cleans it):
--     registry:add(rig, attr) -> Session?  starts the rig's session from its venue attribute's value (resolve); a rig
--       already added keeps its session (no second start); a rig whose venue can't be resolved runs nothing, its reason
--       warned once per reason through deps.warn
--     registry:remove(rig) -> boolean       stops and drops the rig's session; false when the rig has none
--     registry:session(rig) -> Session?     the rig's session
--     registry:count() -> number            how many rigs have a session
-- State: each registry holds its own sessions and warned reasons; the module holds none. The runner script that creates
-- its registry is that registry's one owner.
-- Test: studio/club/tests/show/venues.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueRigs. Mirror of studio/club/client/VenueRigs.luau.
local MODULE = "VenueRigs"

-- the names resolve reads: VenueNames' (studio/club/client/VenueNames.luau)
export type Names = { Attr: { Venue: string }, Default: string }

export type Deps<Rig, Venue, Session> = {
	venues: { [string]: Venue },
	names: Names,
	start: (rig: Rig, venue: Venue) -> Session,
	stop: (session: Session) -> (),
	-- prints one warning line (the runtime passes Roblox's warn)
	warn: (message: string) -> (),
}

export type Registry<Rig, Session> = {
	add: (self: Registry<Rig, Session>, rig: Rig, attr: unknown) -> Session?,
	remove: (self: Registry<Rig, Session>, rig: Rig) -> boolean,
	session: (self: Registry<Rig, Session>, rig: Rig) -> Session?,
	count: (self: Registry<Rig, Session>) -> number,
}

local VenueRigs = {}

function VenueRigs.resolve<Venue>(attr: unknown, venues: { [string]: Venue }, names: Names): (Venue?, string?)
	if attr == nil then
		attr = names.Default
	end
	if type(attr) ~= "string" then
		return nil,
			string.format(
				"%s: a rig's %s attribute is a %s, not a venue id; that rig runs nothing",
				MODULE,
				names.Attr.Venue,
				typeof(attr)
			)
	end
	local venue = venues[attr]
	if venue == nil then
		return nil,
			string.format(
				"%s: a rig's %s %q names no show venue; that rig runs nothing",
				MODULE,
				names.Attr.Venue,
				attr
			)
	end
	return venue, nil
end

function VenueRigs.registry<Rig, Venue, Session>(deps: Deps<Rig, Venue, Session>): Registry<Rig, Session>
	local sessions: { [Rig]: Session } = {}
	local warned: { [string]: boolean } = {}
	local count = 0

	local registry: Registry<Rig, Session> = {
		add = function(_self: Registry<Rig, Session>, rig: Rig, attr: unknown): Session?
			local existing = sessions[rig]
			if existing ~= nil then
				return existing
			end
			local venue, reason = VenueRigs.resolve(attr, deps.venues, deps.names)
			if venue == nil then
				local why = if reason ~= nil then reason else MODULE .. ": a rig's venue can't be resolved"
				if warned[why] == nil then
					warned[why] = true
					deps.warn(why)
				end
				return nil
			end
			local session = deps.start(rig, venue)
			sessions[rig] = session
			count += 1
			return session
		end,
		remove = function(_self: Registry<Rig, Session>, rig: Rig): boolean
			local session = sessions[rig]
			if session == nil then
				return false
			end
			sessions[rig] = nil
			count -= 1
			deps.stop(session)
			return true
		end,
		session = function(_self: Registry<Rig, Session>, rig: Rig): Session?
			return sessions[rig]
		end,
		count = function(_self: Registry<Rig, Session>): number
			return count
		end,
	}
	return registry
end

return table.freeze(VenueRigs)
