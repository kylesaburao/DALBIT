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
--   VenueRigs.idle(venue, switches) -> string?
--     why a venue's rigs run no RaveRig session, or nil when they run one: a venue with no Rave values runs none
--     (section 1, "A dormant venue"); the reason says whether it is dormant (no show switch in switches true in its
--     Show and no Show.Families entry true) or turns a family on with no Rave values
--   VenueRigs.plan(venue, house, find) -> (Plan?, string?)
--     the plan a venue's Manifest and Room builders read (section 4): house (the house Plan) when the entry names no
--     Plan, else find(venue.Plan), the module the caller finds by that name (the runtime: ReplicatedStorage.DalbitShared's
--     child); nil and the reason, naming the venue and the module, with find's detail, when find gives none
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

-- the venue entry fields idle reads (a Kit.ShowVenues entry)
export type Entry = { Id: string, Show: { [string]: unknown }?, Rave: unknown? }
-- the venue entry fields plan reads (a Kit.ShowVenues entry): Plan names its plan data module, absent for the house Plan
export type PlanEntry = { Id: string, Plan: string? }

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

-- whether a show table turns any switch in switches, or any Families entry, on
local function anyOn(show: { [string]: unknown }, switches: { string }): boolean
	for _, name in switches do
		if show[name] == true then
			return true
		end
	end
	local families = show.Families
	if type(families) ~= "table" then
		return false
	end
	for _, on in families :: { [unknown]: unknown } do
		if on == true then
			return true
		end
	end
	return false
end

function VenueRigs.idle(venue: Entry, switches: { string }): string?
	if venue.Rave ~= nil then
		return nil
	end
	local show = venue.Show
	if show ~= nil and anyOn(show, switches) then
		return string.format(
			"%s: venue %q turns a show family on but has no Rave values; its rigs run no RaveRig session",
			MODULE,
			venue.Id
		)
	end
	return string.format(
		"%s: venue %q is dormant (no show family on, no Rave values); its rigs run no RaveRig session",
		MODULE,
		venue.Id
	)
end

function VenueRigs.plan<Plan>(venue: PlanEntry, house: Plan, find: (name: string) -> (Plan?, string?)): (Plan?, string?)
	local name = venue.Plan
	if name == nil then
		return house, nil
	end
	local found, detail = find(name)
	if found == nil then
		return nil,
			string.format(
				"%s: venue %q names the plan module %q, which can't be loaded (%s); its rigs run no RaveRig session",
				MODULE,
				venue.Id,
				name,
				if detail ~= nil then detail else "not found"
			)
	end
	return found, nil
end

return table.freeze(VenueRigs)
