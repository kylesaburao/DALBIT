--!strict
-- The club's fixed cast (ClubLife's crowd): who plays Hina, which looks the pit's dancers wear and who among them is an
-- experienced clubber or a rave dancer, and the order they start in. Pure Luau over plain tables, so the offline tests
-- (studio/club/tests/clublifecast.luau, and studio/npc/tests/kit.luau over Kit and the real looks) drive it; the rules
-- modules (HouseRules.roster, Clubbers) and the one Random are passed in, so the draws come in ClubLife's order. Values
-- from cfg (Kit.ClubLife: Dancers, ClubberShare, ClubberDancerLooks, RaveShare, StartDancing).
--
--   ClubLifeCast.wave(waves) -> current     invalidate older return loops
--   ClubLifeCast.build(waves, kind, slot, spawn) -> body?   reserve a cast slot across a yielding build
--   ClubLifeCast.split(looks, djRole, dancerRole) -> (dancerPool, hinaLook?)
--       -- ClubLooks.LOOKS by role: the dancer looks in their order, and the DJ's look (the last with djRole)
--   ClubLifeCast.dancers(dancerPool, clubberLooks, raveLooks, cfg, rules, rng) -> { Entry }
--       -- cfg.Dancers slots in three kinds: the clubbers' (Clubbers.isClubber at ClubberShare, so Clubbers.count of
--       -- them) in the dancers' part of clubberLooks (Clubbers.partition, ClubberDancerLooks of them; Life's clubber
--       -- guests wear the rest); the rave dancers' (Clubbers.count of Dancers at RaveShare, spread evenly over the
--       -- slots that are not a clubber's) in raveLooks (the dark techno crowd's, which the pit's event extras wear
--       -- too); the others, the upscale looks, in dancerPool's. Each pool is worn again past its size (HouseRules.roster
--       -- on a look's head; the clubbers' roster drawn first, then the rave dancers', then the upscale looks'). The
--       -- clubbers and the rave dancers keep their pools' shares of women and men; the upscale looks make up the rest,
--       -- so the whole cast keeps dancerPool's share (two women to each man). A kind whose pool is empty gets no slots,
--       -- the plain looks taking them.
--       -- rules: { HouseRules, Clubbers }. A slot whose pool ran out is left out
--   ClubLifeCast.shuffle(list, draw)     -- shuffles list in place (Fisher-Yates from the end, draw(1, i) choosing)
--   ClubLifeCast.dancingCount(n, share) -> number -- how many of n start dancing (StartDancing's share, rounded)
--   ClubLifeCast.presentation(look) -> number -- a look's presentation for HouseRules.roster: the catalogue id of
--                                        -- the build's head (women's and men's differ; the same in every look module)
-- Mirror of studio/club/ClubLifeCast.luau in the project folder.

local ClubLifeCast = {}

-- the looks the cast deals, ClubLooks' (ClubLookData's dancers and DJs), ClubberLookData's (the clubbers) and
-- RaveLookData's (the rave dancers), and the rules modules passed in: type-only requires (inside typeof nothing loads),
-- so the offline tests load none of them
export type DancerLook = typeof(require("./ClubLooks").LOOKS[1])
export type ClubberLook = typeof(require("./ClubberLookData").LOOKS[1])
export type RaveLook = typeof(require("./RaveLookData").CROWD_LOOKS[1])
export type Look = DancerLook | ClubberLook | RaveLook
export type Entry = { look: Look, clubber: boolean }
type ClubbersRules = typeof(require("../DalbitNpcs/Clubbers"))
type HouseRulesModule = typeof(require("../DalbitNpcs/HouseRules"))
export type Rules = {
	HouseRules: HouseRulesModule,
	Clubbers: ClubbersRules,
}
-- Kit.ClubLife's values dancers reads
export type Cfg = { Dancers: number, ClubberShare: number, ClubberDancerLooks: number, RaveShare: number }
-- a slot's kind of look: the upscale dancer looks, the clubbers' or the rave dancers'
type Kind = string
local KIND = table.freeze({ Plain = "plain", Clubber = "clubber", Rave = "rave" })

function ClubLifeCast.presentation(look: Look): number
	return look.head.id
end

function ClubLifeCast.split(looks: { DancerLook }, djRole: string, dancerRole: string): ({ DancerLook }, DancerLook?)
	local pool, hina = {}, nil
	for _, look in looks do
		if look.role == djRole then
			hina = look
		elseif look.role == dancerRole then
			table.insert(pool, look)
		end
	end
	return pool, hina
end

-- each slot's kind, 1 to cfg.Dancers: the clubbers' by Clubbers.isClubber, the rave dancers' spread evenly over the
-- rest (the j-th slot that is not a clubber's is a rave dancer's by the same even spread at raveSlots of them)
local function slotKinds(cfg: Cfg, clubberSlots: number, raveSlots: number, Clubbers: ClubbersRules): { Kind }
	local kinds: { Kind } = {}
	local rest = cfg.Dancers - clubberSlots
	local j = 0
	for k = 1, cfg.Dancers do
		if clubberSlots > 0 and Clubbers.isClubber(k, cfg.ClubberShare) then
			table.insert(kinds, KIND.Clubber)
		else
			j += 1
			local rave = raveSlots > 0 and Clubbers.isClubber(j, raveSlots / rest)
			table.insert(kinds, if rave then KIND.Rave else KIND.Plain)
		end
	end
	return kinds
end

-- the upscale looks for plainSlots slots, so the whole cast keeps the upscale pool's share of each presentation (its
-- roster over every Dancers slot): each presentation takes that share less what the other rosters (taken) already hold,
-- at least none and at most the slots left, in that presentation's looks of dancerPool
local function plainRoster(
	dancerPool: { DancerLook },
	plainSlots: number,
	taken: { Look },
	cfg: Cfg,
	HouseRules: HouseRulesModule,
	rng: Random
): { Look }
	local presentation = ClubLifeCast.presentation
	local target: { [number]: number }, held: { [number]: number } = {}, {}
	for _, look in HouseRules.roster(dancerPool, cfg.Dancers, presentation, nil) do
		target[presentation(look)] = (target[presentation(look)] or 0) + 1
	end
	for _, look in taken do
		held[presentation(look)] = (held[presentation(look)] or 0) + 1
	end
	local byKind: { [number]: { DancerLook } }, order: { number } = {}, {}
	for _, look in dancerPool do
		local k = presentation(look)
		if byKind[k] == nil then
			byKind[k] = {}
			table.insert(order, k)
		end
		table.insert(byKind[k], look)
	end
	local out: { Look }, left = {}, plainSlots
	for _, k in order do
		local n = math.min(math.max((target[k] or 0) - (held[k] or 0), 0), left)
		left -= n
		for _, look in HouseRules.roster(byKind[k], n, presentation, rng) do
			table.insert(out, look)
		end
	end
	return out
end

function ClubLifeCast.dancers(
	dancerPool: { DancerLook },
	clubberLooks: { ClubberLook },
	raveLooks: { RaveLook },
	cfg: Cfg,
	rules: Rules,
	rng: Random
): { Entry }
	local HouseRules, Clubbers = rules.HouseRules, rules.Clubbers
	local clubberPool = Clubbers.partition(clubberLooks, cfg.ClubberDancerLooks)
	local clubberSlots = if #clubberPool > 0 then Clubbers.count(cfg.Dancers, cfg.ClubberShare) else 0
	local raveSlots = if #raveLooks > 0 then Clubbers.count(cfg.Dancers, cfg.RaveShare) else 0
	local plainSlots = cfg.Dancers - clubberSlots - raveSlots
	local clubbers = HouseRules.roster(clubberPool, clubberSlots, ClubLifeCast.presentation, rng)
	local raves = HouseRules.roster(raveLooks, raveSlots, ClubLifeCast.presentation, rng)
	local taken: { Look } = table.clone(clubbers)
	table.move(raves, 1, #raves, #taken + 1, taken)
	local rosters: { [Kind]: { Look } } = {
		[KIND.Plain] = plainRoster(dancerPool, plainSlots, taken, cfg, HouseRules, rng),
		[KIND.Clubber] = clubbers,
		[KIND.Rave] = raves,
	}
	local out: { Entry } = {}
	for _, kind in slotKinds(cfg, clubberSlots, raveSlots, Clubbers) do
		local look = table.remove(rosters[kind], 1)
		if look ~= nil then
			table.insert(out, { look = look, clubber = kind == KIND.Clubber })
		end
	end
	return out
end

function ClubLifeCast.shuffle<T>(list: { T }, draw: (number, number) -> number)
	for i = #list, 2, -1 do
		local j = draw(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

function ClubLifeCast.dancingCount(n: number, share: number): number
	return math.round(n * share)
end

export type Waves = { generation: number, pending: { [string]: { [number]: boolean } } }
function ClubLifeCast.waves(): Waves
	return { generation = 0, pending = {} }
end

function ClubLifeCast.wave(waves: Waves): () -> boolean
	waves.generation += 1
	local mine = waves.generation
	return function()
		return waves.generation == mine
	end
end

function ClubLifeCast.build<T>(waves: Waves, kind: string, slot: number, spawnBody: () -> T?): T?
	local pending = waves.pending[kind]
	if pending == nil then
		pending = {}
		waves.pending[kind] = pending
	end
	if pending[slot] then
		return nil
	end
	pending[slot] = true
	local body = spawnBody()
	pending[slot] = nil
	return body
end

return table.freeze(ClubLifeCast)
