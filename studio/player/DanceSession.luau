-- The server's picture of who is dancing what (Kit.Emotes: the Playing report, the paired Jumpstyle, the glow sticks):
-- pure Luau on plain tables, with every effect on the world passed in, so Emotes.server runs it and the offline tests
-- (studio/player/tests/dance.luau) drive it with stand-in players. A player's dance is the key the client reports (the
-- Playing remote); no key ends it. A report with pair set offers the dance as a pair: nobody has joined, and join()
-- pairs the joiner with the picker (the picker plays the first half, the joiner the partner half). A player who leaves
-- a pair (leave: a report of no dance, a walk-off, death, quitting) ends their dance; the other carries on alone,
-- offering the pair again. A dance of the sticks key wears the sticks until it ends.
-- Effects (fx):
--   sticks(player) -> off   puts the sticks in the player's hands; off() takes them off
--   offer(player, on)       shows or hides the player's JOIN prompt
--   start(first, second)    the two begin the pair together (Emotes.server sets the joiner in place and tells both)
--   solo(player)            the pair ended; the player carries on alone, as the picker
-- ModuleScript at ServerScriptService.DalbitPlayer.DanceSession. Mirror of studio/player/DanceSession.luau in the
-- project folder.
local DanceSession = {}
DanceSession.__index = DanceSession

export type State = { key: string, off: (() -> ())?, offering: boolean, partner: any?, first: boolean? }
export type Session = typeof(setmetatable({} :: { fx: any, sticks: string, states: { [any]: State } }, DanceSession))

function DanceSession.new(fx: any, sticks: string): Session
	return setmetatable({ fx = fx, sticks = sticks, states = {} }, DanceSession)
end

-- the player's dance key, or nil when not dancing
function DanceSession.key(self: Session, player: any): string?
	local s = self.states[player]
	return s and s.key
end

-- "offer" (alone, offering the pair), "first" or "second" (in a pair), or nil
function DanceSession.role(self: Session, player: any): string?
	local s = self.states[player]
	if not s then
		return nil
	elseif s.partner then
		return if s.first then "first" else "second"
	end
	return if s.offering then "offer" else nil
end

function DanceSession.partner(self: Session, player: any): any?
	local s = self.states[player]
	return s and s.partner
end

-- the players with a pair to keep an eye on: offering or paired
function DanceSession.paired(self: Session): { any }
	local list = {}
	for player, s in self.states do
		if s.offering or s.partner then
			table.insert(list, player)
		end
	end
	return list
end

-- the player's dance ends: sticks off, prompt hidden; a partner carries on alone
function DanceSession.leave(self: Session, player: any)
	local s = self.states[player]
	if not s then
		return
	end
	self.states[player] = nil
	if s.off then
		s.off()
	end
	if s.offering then
		self.fx.offer(player, false)
	end
	local other = s.partner and self.states[s.partner]
	if other then
		other.partner, other.first, other.offering = nil, nil, true
		self.fx.offer(s.partner, true)
		self.fx.solo(s.partner)
	end
end

-- the client reports what it plays now (key nil: nothing), and whether that is the pair offered; it replaces whatever
-- the player was dancing
function DanceSession.report(self: Session, player: any, key: string?, pair: boolean?)
	self:leave(player)
	if not key then
		return
	end
	local s: State = { key = key, offering = pair == true }
	if key == self.sticks then
		s.off = self.fx.sticks(player)
	end
	self.states[player] = s
	if s.offering then
		self.fx.offer(player, true)
	end
end

-- the joiner takes the picker's offer. False (nothing changes) when the picker is not offering or is the joiner, or
-- the joiner is already in a pair. The joiner's own dance ends first
function DanceSession.join(self: Session, joiner: any, owner: any): boolean
	local o = self.states[owner]
	if joiner == owner or not o or not o.offering or o.partner then
		return false
	end
	local j = self.states[joiner]
	if j and j.partner then
		return false
	end
	self:leave(joiner)
	self.states[joiner] = { key = o.key, offering = false, partner = owner }
	o.partner, o.first, o.offering = joiner, true, false
	self.fx.offer(owner, false)
	self.fx.start(owner, joiner)
	return true
end

return DanceSession
