--!strict
-- ProfileRanks: the role ladders (brief 61 items 34 and 49), pure Luau on plain values with no Roblox API. A ladder is a
-- roster role's steps (Kit.Profile.Ranks.Steps: NEW, CREW, SENIOR, LEAD), each reached at a count of the shifts saved in
-- that role (the profile's `shifts`). The values come in through `new` (Kit.Profile.Ranks).
--
--   ProfileRanks.new(cfg) -> Ranks   cfg: Config below
--   ranks.has(role) -> boolean       whether the role has a ladder
--   ranks.rankOf(shifts) -> string   the highest step reached at that many shifts
--   ranks.word(rank) -> string?      the rank word the ON SHIFT pill shows before the role's word, nil for the first step
--   ranks.read(shifts) -> { [role]: Rank }   every ladder's { shifts, rank, nextAt, nextName } from { [role]: count }; nextAt and nextName are the
--                                    threshold and name of the next step, both nil at the last
--   ranks.risen(before, after) -> string?   the rank reached when `after` shifts is a higher step than `before`, else nil
--   ranks.piping(rank) -> string?    the Kit.Profile.Finish name of the piping at a rank (SENIOR and LEAD), else nil
-- Types: Config, Rank, Ranks. Offline test: tests/ranks.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileRanks. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileRanks.luau.
local ProfileRanks = {}

export type Step = { Name: string, At: number }
export type Config = { Roles: { string }, Steps: { Step }, Piping: { [string]: string } }
export type Rank = { shifts: number, rank: string, nextAt: number?, nextName: string? }
export type Ranks = {
	has: (role: string) -> boolean,
	rankOf: (shifts: number) -> string,
	word: (rank: string) -> string?,
	read: (shifts: { [string]: number }) -> { [string]: Rank },
	risen: (before: number, after: number) -> string?,
	piping: (rank: string) -> string?,
}

-- the index of the highest step reached at `shifts`
local function indexAt(steps: { Step }, shifts: number): number
	local at = 1
	for i, step in steps do
		if shifts >= step.At then
			at = i
		end
	end
	return at
end

function ProfileRanks.new(cfg: Config): Ranks
	local steps = cfg.Steps
	local listed: { [string]: boolean } = {}
	for _, role in cfg.Roles do
		listed[role] = true
	end
	local ranks = {} :: Ranks
	function ranks.has(role: string): boolean
		return listed[role] == true
	end
	function ranks.rankOf(shifts: number): string
		return steps[indexAt(steps, shifts)].Name
	end
	function ranks.word(rank: string): string?
		return if rank ~= steps[1].Name then rank else nil
	end
	function ranks.read(shifts: { [string]: number }): { [string]: Rank }
		local out: { [string]: Rank } = {}
		for _, role in cfg.Roles do
			local n = shifts[role] or 0
			local at = indexAt(steps, n)
			local nextStep = steps[at + 1]
			out[role] = {
				shifts = n,
				rank = steps[at].Name,
				nextAt = if nextStep ~= nil then nextStep.At else nil,
				nextName = if nextStep ~= nil then nextStep.Name else nil,
			}
		end
		return out
	end
	function ranks.risen(before: number, after: number): string?
		local to = indexAt(steps, after)
		if to > indexAt(steps, before) then
			return steps[to].Name
		end
		return nil
	end
	function ranks.piping(rank: string): string?
		return cfg.Piping[rank]
	end
	return table.freeze(ranks)
end

return table.freeze(ProfileRanks)
