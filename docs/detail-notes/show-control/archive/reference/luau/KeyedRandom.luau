--!strict
-- Exact FNV-1a variation reference; NOT a cryptographic/security hash.
-- Untested under Luau in this artifact. Compare all hash-golden-vectors.json rows.
local KeyedRandom = {}
local MOD32 = 4294967296
local WORD = 65536
local OFFSET = 2166136261

local function multiplyPrime(value: number): number
    -- 16777619 = 256 * 65536 + 403.
    -- This decomposition keeps each operation exactly representable in a double.
    local low = value % WORD
    local high = math.floor(value / WORD)
    return (low * 403 + ((high * 403 + low * 256) % WORD) * WORD) % MOD32
end

local function byteStep(hash: number, value: number): number
    return multiplyPrime(bit32.bxor(hash, value))
end

function KeyedRandom.hash(fields: { string }): number
    local hash = OFFSET
    for _, field in ipairs(fields) do
        local length = #field -- UTF-8 bytes, not Unicode code-point count.
        assert(length < MOD32, "Field is too long")
        for shift = 24, 0, -8 do
            hash = byteStep(hash, math.floor(length / (2 ^ shift)) % 256)
        end
        for index = 1, length do
            hash = byteStep(hash, string.byte(field, index))
        end
    end
    return hash
end

function KeyedRandom.unit(fields: { string }): number
    return KeyedRandom.hash(fields) / MOD32
end

return table.freeze(KeyedRandom)
