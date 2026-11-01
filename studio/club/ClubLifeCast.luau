--!strict
-- The club's fixed cast (ClubLife's crowd): who plays Hina, which looks the pit's dancers wear and who among them is an
-- experienced clubber, and the order they start in. Pure Luau over plain tables, so the offline tests
-- (studio/club/tests/clublifecast.luau) drive it; the rules modules (HouseRules.roster, Clubbers) and the one Random
-- are passed in, so the draws come in ClubLife's order. Values from cfg (Kit.ClubLife: Dancers, ClubberShare,
-- ClubberDancerLooks, StartDancing).
--
--   ClubLifeCast.split(looks, djRole, dancerRole) -> (dancerPool, hinaLook?)
--       -- ClubLooks.LOOKS by role: the dancer looks in their order, and the DJ's look (the last with djRole)
--   ClubLifeCast.dancers(dancerPool, clubberLooks, cfg, rules, rng) -> { Entry }
--       -- cfg.Dancers slots: the clubbers' (Clubbers.isClubber at ClubberShare, so Clubbers.count of them) in the
--       -- dancers' part of clubberLooks (Clubbers.partition, ClubberDancerLooks of them; Life's clubber guests wear
--       -- the rest), the others in dancerPool's looks; each pool worn again past its size, women and men keeping its
--       -- share (HouseRules.roster on a look's head, the plain looks' roster drawn first). rules: { HouseRules,
--       -- Clubbers }. A slot whose pool ran out is left out
--   ClubLifeCast.shuffle(list, draw)     -- shuffles list in place (Fisher-Yates from the end, draw(1, i) choosing)
--   ClubLifeCast.dancingCount(n, share) -> number -- how many of n start dancing (StartDancing's share, rounded)
--   ClubLifeCast.presentation(look)      -- a look's presentation for HouseRules.roster: the build's head (women's
--                                        -- and men's differ)
-- Mirror of studio/club/ClubLifeCast.luau in the project folder.

local ClubLifeCast = {}

-- the looks the cast deals, ClubLooks' (ClubLookData's dancers and DJs) and ClubberLookData's (the clubbers), and the
-- rules modules passed in: type-only requires (inside typeof nothing loads), so the offline tests load none of them
export type DancerLook = typeof(require("./ClubLookData").LOOKS[1])
export type ClubberLook = typeof(require("./ClubberLookData").LOOKS[1])
export type Look = DancerLook | ClubberLook
export type Entry = { look: Look, clubber: boolean }
export type Rules = {
	HouseRules: typeof(require("../DalbitNpcs/HouseRules")),
	Clubbers: typeof(require("../DalbitNpcs/Clubbers")),
}
-- Kit.ClubLife's values dancers reads
export type Cfg = { Dancers: number, ClubberShare: number, ClubberDancerLooks: number }

function ClubLifeCast.presentation(look: Look)
	return look.head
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

function ClubLifeCast.dancers(
	dancerPool: { DancerLook },
	clubberLooks: { ClubberLook },
	cfg: Cfg,
	rules: Rules,
	rng: Random
): { Entry }
	local HouseRules, Clubbers = rules.HouseRules, rules.Clubbers
	local clubberPool = Clubbers.partition(clubberLooks, cfg.ClubberDancerLooks)
	local clubberSlots = if #clubberPool > 0 then Clubbers.count(cfg.Dancers, cfg.ClubberShare) else 0
	local plainLooks = HouseRules.roster(dancerPool, cfg.Dancers - clubberSlots, ClubLifeCast.presentation, rng)
	local clubberRoster = HouseRules.roster(clubberPool, clubberSlots, ClubLifeCast.presentation, rng)
	local out: { Entry } = {}
	for k = 1, cfg.Dancers do
		local clubber = clubberSlots > 0 and Clubbers.isClubber(k, cfg.ClubberShare)
		local look = table.remove(if clubber then clubberRoster else plainLooks, 1)
		if look ~= nil then
			table.insert(out, { look = look, clubber = clubber })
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

return table.freeze(ClubLifeCast)
