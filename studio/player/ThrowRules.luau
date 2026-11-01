--!strict
-- The glowstick throw's checks on the Sticks remote (Emotes.server): pure Luau on plain values, no Roblox API, so the
-- offline tests (studio/player/tests/throw.luau) drive it. Emotes.server reads the remote's first argument with verb,
-- the aim's components with aim, and each player's last throw time with allow; it checks the Vector3 type, the
-- Glowsticks attribute and the living character itself, then hands the throw to the club's owner API.
-- API:
--   ThrowRules.VERB.<v>                       -- verb's answers: Toggle, Throw, Other
--   verb(first, throwName) -> VERB            -- a boolean is the toggle, throwName the throw, anything else Other
--   aim(x, y, z, minAim) -> (x, y, z)?        -- the unit direction of a finite vector longer than minAim, else nil
--   allow(last, now, gap) -> boolean          -- a throw at now is allowed when there was none (last nil) or the
--                                                last was gap seconds or more before
-- ModuleScript at ServerScriptService.DalbitPlayer.ThrowRules. Mirror of studio/player/ThrowRules.luau in the project
-- folder.
local ThrowRules = {}

export type Verb = "toggle" | "throw" | "other"

ThrowRules.VERB = table.freeze({
	Toggle = "toggle" :: Verb,
	Throw = "throw" :: Verb,
	Other = "other" :: Verb,
})

function ThrowRules.verb(first: unknown, throwName: string): Verb
	if type(first) == "boolean" then
		return ThrowRules.VERB.Toggle
	end
	if first == throwName then
		return ThrowRules.VERB.Throw
	end
	return ThrowRules.VERB.Other
end

local function finite(n: number): boolean
	return n == n and math.abs(n) ~= math.huge
end

function ThrowRules.aim(x: number, y: number, z: number, minAim: number): (number?, number?, number?)
	if not (finite(x) and finite(y) and finite(z)) then
		return nil, nil, nil
	end
	local length = math.sqrt(x * x + y * y + z * z)
	-- a length that overflows (huge finite components) has no direction to keep
	if not (finite(length) and length > minAim) then
		return nil, nil, nil
	end
	return x / length, y / length, z / length
end

function ThrowRules.allow(last: number?, now: number, gap: number): boolean
	return last == nil or now - last >= gap
end

return ThrowRules
