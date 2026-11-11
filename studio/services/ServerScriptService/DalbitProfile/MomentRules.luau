--!strict
-- MomentRules: what the bought moments allow and say, on plain values (no Roblox API; the offline test is
-- tests/moments.luau). Moments passes the values in.
--   MomentRules.Kind                  the moment kinds: Kit.Store.Moments' keys
--   MomentRules.Start                 what starting a moment gives back: Started, Live (a staff show is in the sky: wait
--                                     for its end), Unavailable (not there yet: try again)
--   MomentRules.Reason                why a moment is refused before it starts: Full, NotInEclipse, NotVip, Used, Saving
--   MomentRules.Ledger                the free moment's ledger entry: Kind, IdPrefix (the id is IdPrefix .. day)
--   MomentRules.canBuy(kind, full, inEclipse) -> (boolean, string?)   the pre-prompt check: not full, and a confetti
--                                     only while the buyer is in ECLIPSE
--   MomentRules.canFree(d) -> (boolean, string?)   d: { vip, last: number?, today, full, inEclipse }: the daily free
--                                     confetti
--   MomentRules.freeConfetti(vip, last, today) -> boolean   the free confetti is there to take
--   MomentRules.banner(words, kind, name, max, anonymous) -> string?   the toast text, nil for a kind with no words
--   MomentRules.view(running, waiting, full, freeConfetti) -> View   the State's `moments`
-- Types: View, Words. Owner: Moments. ModuleScript at ServerScriptService.DalbitProfile.MomentRules. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/MomentRules.luau in the project folder.
local MomentQueue = require("./MomentQueue")

local MomentRules = {}

export type Words = { [string]: string }
export type View = {
	now: string?,
	next: { { kind: string, name: string } },
	full: boolean,
	freeConfetti: boolean,
}

MomentRules.Kind = table.freeze({ DroneShow = "DroneShow", Confetti = "Confetti" })
MomentRules.Start = table.freeze({ Started = "Started", Live = "Live", Unavailable = "Unavailable" })
MomentRules.Reason = table.freeze({
	Full = "Full",
	NotInEclipse = "NotInEclipse",
	NotVip = "NotVip",
	Used = "Used",
	Saving = "Saving",
})
MomentRules.Ledger = table.freeze({ Kind = "FreeMoment", IdPrefix = "freemoment:" })

local KIND, REASON = MomentRules.Kind, MomentRules.Reason

function MomentRules.canBuy(kind: string, full: boolean, inEclipse: boolean): (boolean, string?)
	if full then
		return false, REASON.Full
	end
	if kind == KIND.Confetti and not inEclipse then
		return false, REASON.NotInEclipse
	end
	return true, nil
end

function MomentRules.freeConfetti(vip: boolean, last: number?, today: number): boolean
	return vip and (last == nil or last < today)
end

function MomentRules.canFree(
	d: { vip: boolean, last: number?, today: number, full: boolean, inEclipse: boolean }
): (boolean, string?)
	if not d.vip then
		return false, REASON.NotVip
	end
	if not MomentRules.freeConfetti(d.vip, d.last, d.today) then
		return false, REASON.Used
	end
	return MomentRules.canBuy(KIND.Confetti, d.full, d.inEclipse)
end

-- the name in upper case, cut to `max` letters (a space the cut leaves at the end is dropped)
local function nameText(name: string, max: number): string
	local upper = string.upper(name)
	local length = utf8.len(upper)
	local cut = if length ~= nil and length > max then utf8.offset(upper, max + 1) else nil
	if cut == nil then
		return upper
	end
	return (string.gsub(string.sub(upper, 1, cut - 1), "%s+$", ""))
end

function MomentRules.banner(words: Words, kind: string, name: string, max: number, anonymous: string): string?
	local text = words[kind]
	if text == nil then
		return nil
	end
	local shown = if name == "" then anonymous else nameText(name, max)
	return (string.format(text, shown))
end

function MomentRules.view(
	running: MomentQueue.Entry?,
	waiting: { MomentQueue.Entry },
	full: boolean,
	freeConfetti: boolean
): View
	local nextUp = {}
	for _, entry in waiting do
		table.insert(nextUp, { kind = entry.kind, name = entry.name })
	end
	return {
		now = if running ~= nil then running.kind else nil,
		next = nextUp,
		full = full,
		freeConfetti = freeConfetti,
	}
end

return table.freeze(MomentRules)
