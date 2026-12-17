--!strict
-- The server's picture of who is dancing what and who holds the glowsticks (Kit.Emotes: the Playing report, the paired
-- Jumpstyle, the Sticks toggle):
-- pure Luau on plain tables, with every effect on the world passed in, so Emotes.server runs it and the offline tests
-- (studio/player/tests/dance.luau) drive it with stand-in players. A player's dance is the key the client reports (the
-- Playing remote); no key ends it. A report with pair set offers the dance as a pair: nobody has joined, and join()
-- pairs the joiner with the picker (the picker plays the first half, the joiner the partner half). A player who leaves
-- a pair (leave: a report of no dance, a walk-off, death, quitting) ends their dance; the other carries on alone,
-- offering the pair again. The glowsticks are gear apart from the dance: sticks(player, on) puts them on or takes them
-- off, whatever the player dances or not, and they stay over every dance change and pair until toggled off or
-- gone(player) (death, a new character, quitting), which ends the dance too.
-- Effects (fx):
--   sticks(player) -> off   puts the sticks in the player's hands; off() takes them off
--   offer(player, on)       shows or hides the player's JOIN prompt
--   dropHeld(joiner)        cancel any queued Playing report once JOIN has been accepted
--   start(first, second)    the two begin the pair together (Emotes.server sets the joiner in place and tells both)
--   solo(player)            the pair ended; the player carries on alone, as the picker
--   dancing(player, on)     the player began dancing (true) or stopped (false), once per change: a new dance over the
--                           one playing, or a joiner's dance replaced by the pair, is no change (Emotes.server sets the
--                           character's Kit.Food.Tools.StowFoodAttribute through EmoteFood)
-- A player's role (DanceSession.role) is one of DanceSession.ROLE's: Offer (alone, offering the pair), First or Second
-- (in a pair).
-- The pair's placement, pure functions of numbers (studio units) that Emotes.server turns into its Vector3s:
--   DanceSession.inReach(dx, dy, dz, range, slack) -- whether a joiner that far from the picker may join: the distance
--                                                  -- at most range + slack (Kit.Emotes.PairRange, PairSlack)
--   DanceSession.pairStand(ax, az, lookX, lookZ, by, gap) -- where the joiner stands and the point they face: gap
--                                                  -- (Kit.Emotes.PairGap) in front of the picker at (ax, az) along
--                                                  -- their flat look (lookX, lookZ; +Z when they look straight up or
--                                                  -- down), at the joiner's own height by, facing the picker at that
--                                                  -- height. Returns standX, standY, standZ, faceX, faceY, faceZ
-- ModuleScript at ServerScriptService.DalbitPlayer.DanceSession. Mirror of studio/player/DanceSession.luau in the
-- project folder.
local DanceSession = {}
DanceSession.__index = DanceSession

-- a player's part in the pair, keyed by itself
DanceSession.ROLE = table.freeze({
	Offer = "offer",
	First = "first",
	Second = "second",
})

-- the effects on the world (the header lists them); a player is whatever the caller passes in
export type Fx = {
	sticks: (player: any) -> () -> (),
	offer: (player: any, on: boolean) -> (),
	dropHeld: (joiner: any) -> (),
	start: (first: any, second: any) -> (),
	solo: (player: any) -> (),
	dancing: (player: any, on: boolean) -> (),
}
export type State = { key: string, offering: boolean, partner: any?, first: boolean? }
export type Session = typeof(setmetatable(
	{} :: { fx: Fx, states: { [any]: State }, held: { [any]: () -> () } },
	DanceSession
))

function DanceSession.new(fx: Fx): Session
	return setmetatable({ fx = fx, states = {}, held = {} }, DanceSession)
end

-- the player's dance key, or nil when not dancing
function DanceSession.key(self: Session, player: any): string?
	local s = self.states[player]
	return if s ~= nil then s.key else nil
end

-- the player's ROLE: Offer (alone, offering the pair), First or Second (in a pair), or nil
function DanceSession.role(self: Session, player: any): string?
	local s = self.states[player]
	if s == nil then
		return nil
	elseif s.partner ~= nil then
		return if s.first == true then DanceSession.ROLE.First else DanceSession.ROLE.Second
	end
	return if s.offering then DanceSession.ROLE.Offer else nil
end

function DanceSession.partner(self: Session, player: any): any?
	local s = self.states[player]
	return if s ~= nil then s.partner else nil
end

-- the players with a pair to keep an eye on: offering or paired. With `into` the list is written there (cleared first)
-- and returned, so a caller that asks every frame reuses one table; else a new list
function DanceSession.paired(self: Session, into: { any }?): { any }
	local list = if into ~= nil then into else {}
	table.clear(list)
	for player, s in self.states do
		if s.offering or s.partner ~= nil then
			table.insert(list, player)
		end
	end
	return list
end

-- the player's dance ends as leave's does, without telling dancing; whether they were dancing
local function drop(self: Session, player: any): boolean
	local s = self.states[player]
	if s == nil then
		return false
	end
	self.states[player] = nil
	if s.offering then
		self.fx.offer(player, false)
	end
	local partner = s.partner
	local other = if partner ~= nil then self.states[partner] else nil
	if other ~= nil then
		other.partner, other.first, other.offering = nil, nil, true
		self.fx.offer(partner, true)
		self.fx.solo(partner)
	end
	return true
end

-- the player's dance ends: prompt hidden; a partner carries on alone (the sticks stay)
function DanceSession.leave(self: Session, player: any)
	if drop(self, player) then
		self.fx.dancing(player, false)
	end
end

-- the client reports what it plays now (key nil: nothing), and whether that is the pair offered; it replaces whatever
-- the player was dancing
function DanceSession.report(self: Session, player: any, key: string?, pair: boolean?)
	local was = drop(self, player)
	if key == nil then
		if was then
			self.fx.dancing(player, false)
		end
		return
	end
	local s: State = { key = key, offering = pair == true }
	self.states[player] = s
	if s.offering then
		self.fx.offer(player, true)
	end
	if not was then
		self.fx.dancing(player, true)
	end
end

-- the joiner takes the picker's offer. False (nothing changes) when the picker is not offering or is the joiner, or
-- the joiner is already in a pair. The joiner's own dance ends first
function DanceSession.join(self: Session, joiner: any, owner: any): boolean
	local o = self.states[owner]
	if joiner == owner or o == nil or not o.offering or o.partner ~= nil then
		return false
	end
	local j = self.states[joiner]
	if j ~= nil and j.partner ~= nil then
		return false
	end
	self.fx.dropHeld(joiner)
	local was = drop(self, joiner)
	self.states[joiner] = { key = o.key, offering = false, partner = owner }
	o.partner, o.first, o.offering = joiner, true, false
	self.fx.offer(owner, false)
	self.fx.start(owner, joiner)
	if not was then
		self.fx.dancing(joiner, true)
	end
	return true
end

-- the player's glowsticks on or off, whatever they dance; asking for the state they are in changes nothing
function DanceSession.sticks(self: Session, player: any, on: boolean)
	local off = self.held[player]
	if on and off == nil then
		self.held[player] = self.fx.sticks(player)
	elseif not on and off ~= nil then
		self.held[player] = nil
		off()
	end
end

-- whether the player holds the glowsticks
function DanceSession.holding(self: Session, player: any): boolean
	return self.held[player] ~= nil
end

-- the player is gone (death, a new character, quitting): their dance ends and the sticks come off
function DanceSession.gone(self: Session, player: any)
	self:leave(player)
	self:sticks(player, false)
end

-- whether a joiner (dx, dy, dz) from the picker is within range + slack of them
function DanceSession.inReach(dx: number, dy: number, dz: number, range: number, slack: number): boolean
	return math.sqrt(dx * dx + dy * dy + dz * dz) <= range + slack
end

-- the joiner's stand point gap in front of the picker along their flat look, at the joiner's height by, and the point
-- they face there: the picker at that height (the header has the details)
function DanceSession.pairStand(
	ax: number,
	az: number,
	lookX: number,
	lookZ: number,
	by: number,
	gap: number
): (number, number, number, number, number, number)
	local length = math.sqrt(lookX * lookX + lookZ * lookZ)
	local ux, uz = 0, 1
	if length > 0 then
		ux, uz = lookX / length, lookZ / length
	end
	return ax + ux * gap, by, az + uz * gap, ax, by, az
end

return DanceSession
