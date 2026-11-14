--!strict
-- An NPC's client-only glowstick throw (brief 61 item 242; the user's answer 3: each client shows the throw on its own
-- clock): the throw the server publishes on the thrower's model (ClubThrowNames.Attr.Throw, written by ClubThrow beside
-- the throw's Shot record) and when a client releases it. Pure Luau on plain numbers (no Roblox API), so the offline
-- test (studio/club/tests/clubthrow.luau) drives it.
--
--   ClubNpcThrow.pack(throw) -> string        the throw packed in one string, so a client never reads half of it:
--                                             -- at, then the aim's x, y and z, joined by Sep, each by tostring (Luau's
--                                             -- shortest form that reads back the same number)
--   ClubNpcThrow.unpack(text) -> Throw?       the throw; nil for malformed text, the wrong field count or a number
--                                             -- that is not finite
--   ClubNpcThrow.releaseIn(at, releaseTime, now) -> number?
--       -- seconds from now until the stick leaves the hand (at plus releaseTime), 0 once that has passed; nil when it
--       -- passed more than releaseTime ago (a body streaming in, or a client joining, still carries an old throw:
--       -- one wind-up late is a slow packet, later the stick has flown)
--   ClubNpcThrow.Sep                          the field separator
-- A Throw: at (the server time the throw's animation starts, workspace:GetServerTimeNow(), the Shot record's start)
-- and the aim's ax, ay, az (a unit vector).
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubNpcThrow. Mirror of studio/club/client/ClubNpcThrow.luau in the
-- project folder.
local ClubNpcThrow = {}

export type Throw = { at: number, ax: number, ay: number, az: number }

local SEP = ","
local FIELDS = 4
-- a packed number: digits with an optional fraction and exponent (tonumber alone also reads nan, inf, hex and spaces)
local PLAIN = "^%-?%d+%.?%d*$"
local EXPONENT = "^%-?%d+%.?%d*[eE][%-%+]?%d+$"

ClubNpcThrow.Sep = SEP

function ClubNpcThrow.pack(t: Throw): string
	return table.concat({ tostring(t.at), tostring(t.ax), tostring(t.ay), tostring(t.az) }, SEP)
end

-- a packed field's number, or nil
local function number(field: string): number?
	if string.match(field, PLAIN) == nil and string.match(field, EXPONENT) == nil then
		return nil
	end
	return tonumber(field)
end

function ClubNpcThrow.unpack(text: string): Throw?
	local fields = string.split(text, SEP)
	if #fields ~= FIELDS then
		return nil
	end
	local values: { number } = {}
	for i, field in fields do
		local n = number(field)
		if n == nil then
			return nil
		end
		values[i] = n
	end
	return { at = values[1], ax = values[2], ay = values[3], az = values[4] }
end

function ClubNpcThrow.releaseIn(at: number, releaseTime: number, now: number): number?
	local wait = at + releaseTime - now
	if wait < -releaseTime then
		return nil
	end
	return math.max(0, wait)
end

return table.freeze(ClubNpcThrow)
