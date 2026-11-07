--!strict
-- The show core's keyed variation (brief 41 item 3): a seekable, order-free random value from a list of text fields,
-- so a choice (a scene's variation, a fixture's noise knot) depends only on its key and never on evaluation order,
-- frame rate or a stored generator. It is FNV-1a 32 over each field's UTF-8 bytes, each field preceded by its byte
-- length as 4 bytes big-endian (algorithm fnv1a32-length-prefixed-utf8-v1, the reference's clock.keyed_u32). It is for
-- reproducible artistic variation and is NOT a cryptographic or security hash.
--
-- API:
--   hash(fields: { string }) -> number: the u32 hash of the fields, an integer in [0, 2^32);
--   unit(fields: { string }) -> number: hash / 2^32, in [0, 1);
--   fromInt(n: number) -> string: an integer's canonical decimal text, Python's str(int): digits with a leading
--     minus for negatives and "0" for both zeros (never "-0"). Integer key fields go through it, so a Luau key hashes
--     exactly as the reference's int field does;
--   EMPTY: number: the hash of no fields;
--   extend(hash: number, field: string) -> number: the hash with one more field appended, so hash({ a, b }) is
--     extend(extend(EMPTY, a), b). A per-frame caller hashes through it without building a fields table;
--   extendInt(hash: number, n: number) -> number: the hash with n's low 32 bits appended as 4 bytes big-endian: no text
--     and no allocation, for a keyed value drawn per frame. It is not extend(hash, fromInt(n));
--   toUnit(hash: number) -> number: a hash as a unit value, hash / 2^32.
-- An invalid argument (a field of 2^32 bytes or more, a non-integer or non-finite fromInt) raises an error naming
-- the module: these are programming errors, not runtime conditions.
-- Pure: no Roblox API, no Kit, no state. ModuleScript at ReplicatedStorage.DalbitClub.Show.KeyedRandom. Mirror of
-- studio/club/client/Show/KeyedRandom.luau.

local KeyedRandom = {}

-- 2^32: hashes are reduced modulo this, and unit values divide by it
local MOD32 = 4294967296
-- 2^16: the multiply splits a 32-bit value into two 16-bit halves so every product stays exact in a double
local WORD = 65536
-- FNV-1a 32's offset basis
local OFFSET = 2166136261
-- FNV-1a 32's prime 16777619 is 256 * 65536 + 403; these are its two parts for the split multiply
local PRIME_LOW = 403
local PRIME_HIGH = 256
-- the length prefix is 4 bytes, big-endian: shifts from the top byte down, and one byte's range
local LENGTH_TOP_SHIFT = 24
local BITS_PER_BYTE = 8
local BYTE = 256

local function multiplyPrime(value: number): number
	local low = value % WORD
	local high = math.floor(value / WORD)
	return (low * PRIME_LOW + ((high * PRIME_LOW + low * PRIME_HIGH) % WORD) * WORD) % MOD32
end

local function byteStep(hash: number, value: number): number
	return multiplyPrime(bit32.bxor(hash, value))
end

KeyedRandom.EMPTY = OFFSET

function KeyedRandom.extend(hash: number, field: string): number
	local length = #field -- UTF-8 bytes, not code points
	if length >= MOD32 then
		error("KeyedRandom.extend: a field must be shorter than 2^32 bytes", 2)
	end
	local h = hash
	for shift = LENGTH_TOP_SHIFT, 0, -BITS_PER_BYTE do
		h = byteStep(h, math.floor(length / (2 ^ shift)) % BYTE)
	end
	for index = 1, length do
		h = byteStep(h, string.byte(field, index))
	end
	return h
end

function KeyedRandom.extendInt(hash: number, n: number): number
	local h = hash
	for shift = LENGTH_TOP_SHIFT, 0, -BITS_PER_BYTE do
		h = byteStep(h, math.floor(n / (2 ^ shift)) % BYTE)
	end
	return h
end

function KeyedRandom.toUnit(hash: number): number
	return hash / MOD32
end

function KeyedRandom.hash(fields: { string }): number
	local h = OFFSET
	for _, field in fields do
		h = KeyedRandom.extend(h, field)
	end
	return h
end

function KeyedRandom.unit(fields: { string }): number
	return KeyedRandom.hash(fields) / MOD32
end

function KeyedRandom.fromInt(n: number): string
	if n ~= n or n == math.huge or n == -math.huge or n ~= math.floor(n) then
		error("KeyedRandom.fromInt: expected a finite integer, got " .. tostring(n), 2)
	end
	if n == 0 then
		return "0" -- both zeros: Python's int has no negative zero
	end
	return string.format("%.0f", n)
end

return table.freeze(KeyedRandom)
