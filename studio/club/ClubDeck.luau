--!strict
-- ECLIPSE's player deck (brief 61 item 44; 6c-design.md decision 13): the one seam between the shift server (DalbitWork's
-- Decks, a player on the ECLIPSE DECKS chip) and the club (ClubLifeDeck, which steps Hina aside while the deck is held and
-- pauses the booth's rotation). Pure Luau over a carrier, so the offline test (studio/club/tests/clubdeck.luau) drives it
-- with a fake. The carrier is the club's Configuration (ReplicatedStorage.ClubLife) and the names ClubDeckNames'; the deck's
-- state is its attributes, so no module keeps any. The club alone publishes Open and clears the holder; the shift server
-- holds, releases and hypes. ModuleScript at ServerScriptService.DalbitClub.ClubDeck.
--
--   ClubDeck.new(names, carrier) -> Deck   names: ClubDeckNames; carrier: the Configuration's attributes as get(name) and
--                                          set(name, value) (the runtime's two closures over GetAttribute and SetAttribute)
--   deck.open() -> boolean                 the club says the deck may be taken
--   deck.setOpen(open)                     the club's: publish whether it may be taken
--   deck.holder() -> number?               the user id at the deck
--   deck.held() -> boolean                 whether a player holds it (what the club's rotation checks before any handover)
--   deck.hold(userId) -> (boolean, string?)  take it; false with a ClubDeckNames.Refusal when closed or another has it
--                                          (the same player again is true)
--   deck.release(userId) -> boolean        let go: true when this player held it
--   deck.clear()                           the club takes it back (an event or a guest set needs the booth)
--   deck.hype(now)                         HYPE at server time now
--   deck.hypeAt() -> number?               the server time of the latest HYPE (the club answers it with a drop)
-- Types: Access, Names, Deck.
local ClubDeck = {}

export type Access = { get: (name: string) -> unknown, set: (name: string, value: unknown) -> () }
export type Names = {
	Attr: { Holder: string, Open: string, HypeAt: string },
	Refusal: { Closed: string, Held: string },
}
export type Deck = {
	open: () -> boolean,
	setOpen: (open: boolean) -> (),
	holder: () -> number?,
	held: () -> boolean,
	hold: (userId: number) -> (boolean, string?),
	release: (userId: number) -> boolean,
	clear: () -> (),
	hype: (now: number) -> (),
	hypeAt: () -> number?,
}

function ClubDeck.new(names: Names, carrier: Access): Deck
	local A = names.Attr
	local function holder(): number?
		local id = carrier.get(A.Holder)
		return if type(id) == "number" then id else nil
	end
	local function open(): boolean
		return carrier.get(A.Open) == true
	end
	local function setOpen(value: boolean)
		if open() ~= value then
			carrier.set(A.Open, value)
		end
	end
	local function hold(userId: number): (boolean, string?)
		local at = holder()
		if at == userId then
			return true, nil
		elseif at ~= nil then
			return false, names.Refusal.Held
		elseif not open() then
			return false, names.Refusal.Closed
		end
		carrier.set(A.Holder, userId)
		return true, nil
	end
	local function release(userId: number): boolean
		if holder() ~= userId then
			return false
		end
		carrier.set(A.Holder, nil)
		return true
	end
	local function clear()
		if holder() ~= nil then
			carrier.set(A.Holder, nil)
		end
	end
	local function hype(now: number)
		carrier.set(A.HypeAt, now)
	end
	local function hypeAt(): number?
		local at = carrier.get(A.HypeAt)
		return if type(at) == "number" then at else nil
	end
	return {
		hypeAt = hypeAt,
		open = open,
		setOpen = setOpen,
		holder = holder,
		held = function(): boolean
			return holder() ~= nil
		end,
		hold = hold,
		release = release,
		clear = clear,
		hype = hype,
	}
end

return table.freeze(ClubDeck)
