--!strict
-- Pure wrap-book transitions for Profile. Construct once with the server's catalogue.
-- prepare validates the latest book before a write. preserve unions legacy snapshots.
-- apply consumes a matched classic and its frozen play grant. The caller applies that
-- grant only for award, and can recover a marked winner's effect on acknowledgment.
-- Offline tests: DalbitFood/tests/wrap_recovery.luau (bundle command in its header).
local Names = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local WrapRules = require("../../ReplicatedStorage/DalbitFood/WrapRules")
local Sections = require("../../ReplicatedStorage/DalbitProfile/ProfileSections")

type Book = { [string]: any }
export type Operation = { token: string, classic: string, grantId: string, points: number, word: string }
export type Reducer = {
	ids: { [string]: boolean },
	prefix: string,
	found: string,
	stat: string,
	name: string,
	valid: (classic: string) -> boolean,
	prepare: (raw: any) -> Book?,
	preserve: (raw: any, incoming: Book) -> Book,
	apply: (raw: any, op: Operation, paid: { [string]: boolean }) -> (Book, boolean, boolean),
}

local FOUND = Names.SECTION.Found
local WINNERS = "wrapWinners"
local WrapDiscovery = {}

local function validate(book: any)
	assert(type(book) == "table" and Sections.safe(book), "WrapDiscovery: unsafe book")
	for key in book do
		assert(type(key) == "string", "WrapDiscovery: invalid book")
	end
	local found = book[FOUND]
	assert(type(found) == "table", "WrapDiscovery: missing membership")
	for id, value in found do
		assert(type(id) == "string" and type(value) == "boolean", "WrapDiscovery: invalid membership")
	end
end

function WrapDiscovery.new(classics: { WrapRules.Classic }, marked: boolean): Reducer
	local known: { [string]: boolean } = {}
	for _, row in classics do
		known[row.id] = true
	end
	table.freeze(known)
	local function valid(classic: string): boolean
		return known[classic] == true
	end

	local function prepare(raw: any): Book?
		if raw == nil then
			return nil
		end
		validate(raw)
		local winners = raw[WINNERS]
		if winners ~= nil then
			assert(marked and type(winners) == "table", "WrapDiscovery: incompatible winners")
			for id, token in winners do
				assert(
					valid(id) and raw[FOUND][id] == true and type(token) == "string" and token ~= "",
					"WrapDiscovery: invalid winner"
				)
			end
		end
		return Sections.copy(raw)
	end

	local function preserve(raw: any, incoming: Book): Book
		local book = prepare(raw) or { [FOUND] = {} }
		assert(not marked and incoming[WINNERS] == nil, "WrapDiscovery: snapshot refused")
		validate(incoming)
		for id, found in incoming[FOUND] do
			if found == true then
				book[FOUND][id] = true
			end
		end
		return book
	end

	local function apply(raw: any, op: Operation, paid: { [string]: boolean }): (Book, boolean, boolean)
		local book = prepare(raw) or { [FOUND] = {} }
		local id = op.classic
		assert(valid(id), "WrapDiscovery: unknown classic")
		local winners = book[WINNERS]
		if book[FOUND][id] == true then
			return book, false, winners ~= nil and winners[id] == op.token
		end
		book[FOUND][id] = true
		if paid[op.grantId] == true then
			return book, false, false
		end
		if marked then
			if winners == nil then
				winners = {}
				book[WINNERS] = winners
			end
			winners[id] = op.token
		end
		return book, true, true
	end

	return table.freeze({
		name = Names.SECTION.Wraps,
		ids = known,
		prefix = Names.GRANT.Wrap,
		found = FOUND,
		stat = Names.STAT.WrapsFound,
		valid = valid,
		prepare = prepare,
		preserve = preserve,
		apply = apply,
	})
end

return table.freeze(WrapDiscovery)
