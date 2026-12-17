--!strict
-- Offline test of the swap stamp (studio/build/SwapStamp.luau) on a stand-in root holding attributes: an unstamped root
-- reads nil; writeToken writes the token under SwapStamp.Attr and read returns it; a non-string value reads nil; a new
-- token replaces the old; an empty token is refused; write takes its token from token() (here a stand-in game whose
-- HttpService hands out GUIDs, as Studio's GenerateGUID(false) does), and two writes leave two different tokens. Run from
-- the repo root:
--   luau studio/build/tests/swap_stamp.luau
-- Prints PASS or FAIL per check, then "ALL PASS"; errors on a failure.
local SwapStamp = require("../SwapStamp")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

-- a root that keeps attributes, standing in for an Instance
local function newRoot(): Instance
	local attrs: { [string]: unknown } = {}
	local root = {
		SetAttribute = function(_, name: string, value: unknown)
			attrs[name] = value
		end,
		GetAttribute = function(_, name: string): unknown
			return attrs[name]
		end,
	}
	return (root :: any) :: Instance
end

local root = newRoot()
check(SwapStamp.read(root) == nil, "an unstamped root reads nil")

local TOKEN_A, TOKEN_B = "token A", "token B"
check(SwapStamp.writeToken(root, TOKEN_A) == TOKEN_A, "writeToken returns its token")
check(root:GetAttribute(SwapStamp.Attr) == TOKEN_A, "the token sits under SwapStamp.Attr")
check(SwapStamp.read(root) == TOKEN_A, "read returns the token written")
SwapStamp.writeToken(root, TOKEN_B)
check(SwapStamp.read(root) == TOKEN_B, "a new token replaces the old")

root:SetAttribute(SwapStamp.Attr, 1)
check(SwapStamp.read(root) == nil, "a non-string value reads nil")

check(not pcall(SwapStamp.writeToken, root, ""), "an empty token is refused")

-- a stand-in game whose HttpService hands out a new GUID per call
local issued = 0
local httpService = {
	GenerateGUID = function(_, wrapped: boolean): string
		assert(wrapped == false, "token() asks for an unwrapped GUID")
		issued += 1
		return string.format("00000000-0000-0000-0000-%012d", issued)
	end,
}
local env = getfenv(SwapStamp.token) :: any
env.game = {
	GetService = function(_, name: string): any
		assert(name == "HttpService", "token() asks HttpService")
		return httpService
	end,
}

local fresh = newRoot()
local first = SwapStamp.write(fresh)
check(SwapStamp.read(fresh) == first, "write leaves the token it returns")
local second = SwapStamp.write(fresh)
check(second ~= first and SwapStamp.read(fresh) == second, "a second write leaves a new token")
check(issued == 2, "each write takes one token from HttpService")

local replacement = newRoot()
check(SwapStamp.read(replacement) == nil, "whole replacement starts unstamped")
local published = SwapStamp.publish(replacement, "Building")
check(
	replacement.Name == "Building" and SwapStamp.read(replacement) == published and published ~= second,
	"whole swap publishes a fresh stamp"
)
check(table.isfrozen(SwapStamp), "the module is frozen")

if failures > 0 then
	error(`swap_stamp: {failures} failures`)
end
print("ALL PASS")
