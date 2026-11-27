--!strict
-- MixNames: every name the hall player DJ shares between its rules, server, audio, panel and HUD, defined once, in
-- frozen tables (docs/detail-notes/61/dj-workflow.md sections 1, 3 and 4). Pure Luau, no Roblox API; requires nothing.
--   MixNames.Deck        -- the two decks: A, B; Deck.Ids lists them in order
--   MixNames.Control     -- a channel strip's controls: Low, Mid, High, Filter, Fader (each a knob 0..1)
--   MixNames.Verb        -- every request the client sends: the transport (Load, Play, Pause, Cue, CueHold, CueRelease, Tempo,
--                           Sync, NudgeDown, NudgeUp, NudgeRelease, ScrubHold, ScrubRelease, Scrub, Loop, LoopHalve, LoopDouble, JumpBack, JumpFwd, LoopExit, HotCueSet, HotCueJump, HotCueClear, HotCueErase, CueClear, Brake, BrakeLength, KeyLock), the mixer (Channel, Crossfader,
--                           Hype), and the line and the turn (Leave, Invite, Accept, Decline, JoinLine, LeaveLine, TakeDecks,
--                           VoteStart, VoteYes, VoteNo)
--   MixNames.Remote      -- the RemoteEvents under ReplicatedStorage[Remote.Parent]: Request (client to server, every verb) and Rated
--                           (server to a DJ's client: the deck and the rating word). A Request carries its verb's fields,
--                           MixState.Shape[verb]: Tempo, Load, the hot cue verbs and every press carry At (the press
--                           time), and one missing a field is refused with that field's Reject (a missing At: Value); the
--                           panel's requests are MixPanelInputRules' builders
--   MixNames.Field       -- the keys of a request table: Verb, Deck, At (the press time), Track, Value, Control, Guest, Pad (a hot cue pad), Size (the
--                           beat grid's picked size in beats: Loop, JumpBack and JumpFwd carry it), Quantize (a boolean on Loop,
--                           JumpBack, JumpFwd and HotCueJump: snap to the beat; absent is off),
--                           Seq (a MixDecks verb's press sequence number: a whole number from 1, one counter per client session;
--                           optional, and the line's verbs carry none)
--   MixNames.controlKey(verb, deck?, control?)   -- one continuous control's key (a Tempo of a deck, a Channel knob of a deck, the
--                           Crossfader): the server's per-control rate limit and parked value, and the DJ client's local value
--   MixNames.State       -- the state's Configuration: Name (HallMix) and Parent (ReplicatedStorage)
--   MixNames.Attr        -- the attribute keys of the published state: Deck (per-deck fields), Control (a channel's, the Control
--                           names), Shared (Crossfader, CrossOwner, Louder: the server's held louder deck), Separator, Attr.key(deck, field) joins them, and
--                           Attr.hotCue(deck, pad) is one hot cue pad's key (Attr.Deck.HotCue and the pad number), and
--                           Attr.Flag the server's two timestamps per deck (key(deck, Flag.x)): LoadAgainUntil (the server time
--                           LOAD AGAIN TO REPLACE shows until; the name row shows it while it is ahead) and SyncRefusedAt (the
--                           server time a SYNC found no tempo that fits; the BPM readout flashes when it changes) and NextDj (a
--                           boolean: the outgoing DJ's other deck is locked and its name row reads Words.NextDj), and the
--                           state's revision Attr.Rev (a whole number the server raises in each flush that changes a state or
--                           flag key, written after every key it covers) and the server's echo of one player's presses,
--                           Attr.ack(userId): one string attribute, MixNames.Echo's encoding
--   MixNames.Echo        -- one player's echo in one attribute, so its parts can't replicate apart: seq (the Seq of the latest
--                           request the server handled from them, accepted or refused), rev (the state's Rev once that request was
--                           handled: a press is in every published state at or past it) and parked (the lowest Seq among their
--                           continuous values parked for the next tick, Encoding.NoSeq with none). Echo.encode(echo) -> string,
--                           Echo.decode(value) -> Echo? (nil for anything that isn't one)
--   MixNames.Encoding    -- NoTrack (the Track attribute's value for an empty deck) and NoLoop (LoopLength's value for no loop) and NoHotCue (a hot cue pad's value when empty) and NoDeck (Louder's value with no louder deck)
--                           and NoSeq (the echo's parked with nothing parked; below every Seq)
--   MixNames.ScrubKind   -- a scrub step's sound: None, Chop, Backspin (the deck's ScrubKind attribute holds the last Chop or Backspin)
--   MixNames.LoadStatus  -- a deck's track load as the local audio sees it: Loading, Failed
--   MixNames.Filter      -- what the filter knob does: Lowpass, Highpass, Flat
--   MixNames.Reject      -- why a request is refused: Shape, Verb, Deck, Control, Value, Track, Guest, Pad, Seq
--   MixNames.Rating      -- a blend's rating, only to its DJ: Clean, Smooth, Rough
--   MixNames.SetWord     -- a turn's closing word: GreatSet, GoodSet, SetDone
--   MixNames.LineState   -- a player's place in the DJ line: Waiting, CalledUp, OnDecks, Guest, HandingOver, Dropped
--   MixNames.Lock        -- how the decks lock a player of an outgoing turn (MixLineRules.decksOf, MixDecks' apply): Idle (their
--                           inaudible deck that is not on air locks and reads NEXT DJ) and ReadOnly (every request refused)
--   MixNames.Words       -- the screen words, upper case, no middle dot; formats take %s and %d
--   MixNames.Lights      -- the hall lights' beat on this client: Folder (HallLights, the Folder HallPulse makes under the
--                           LocalPlayer, where a respawn leaves it) and Pulse (HallPulse, its 0..1 attribute: the hall's
--                           beat envelope, absent while the hall lights are idle on this client), which ProfileFxClient's
--                           lightsticks read
-- ModuleScript at ReplicatedStorage.DalbitMix.MixNames. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_names.luau.

export type DeckId = string -- "A" or "B": MixNames.Deck
export type ControlName = string -- MixNames.Control
export type LockName = "Idle" | "ReadOnly" -- MixNames.Lock
export type VerbName =
	"Load"
	| "Play"
	| "Pause"
	| "Cue"
	| "CueHold"
	| "CueRelease"
	| "Tempo"
	| "Sync"
	| "NudgeDown"
	| "NudgeUp"
	| "NudgeRelease"
	| "ScrubHold"
	| "ScrubRelease"
	| "Scrub"
	| "Loop"
	| "LoopHalve"
	| "LoopDouble"
	| "JumpBack"
	| "JumpFwd"
	| "LoopExit"
	| "HotCueSet"
	| "HotCueJump"
	| "HotCueClear"
	| "HotCueErase"
	| "CueClear"
	| "Brake"
	| "BrakeLength"
	| "KeyLock"
	| "Channel"
	| "Crossfader"
	| "Hype"
	| "Leave"
	| "Invite"
	| "Accept"
	| "Decline"
	| "JoinLine"
	| "LeaveLine"
	| "TakeDecks"
	| "VoteStart"
	| "VoteYes"
	| "VoteNo"
export type FilterMode = string -- MixNames.Filter
export type RejectReason = string -- MixNames.Reject
export type RatingName = "CLEAN" | "SMOOTH" | "ROUGH"
export type SetWordName = "GREAT SET" | "GOOD SET" | "SET DONE"
export type LineStateName = "Waiting" | "CalledUp" | "OnDecks" | "Guest" | "HandingOver" | "Dropped"

local A, B = "A", "B"
local deckIds: { string } = { A, B }
local Deck = table.freeze({ A = A, B = B, Ids = table.freeze(deckIds) })

local controlIds: { string } = { "Low", "Mid", "High", "Filter", "Fader" }
local Control = table.freeze({
	Low = "Low" :: "Low",
	Mid = "Mid" :: "Mid",
	High = "High" :: "High",
	Filter = "Filter" :: "Filter",
	Fader = "Fader" :: "Fader",
	Ids = table.freeze(controlIds),
})

local Verb = table.freeze({
	Load = "Load" :: "Load",
	Play = "Play" :: "Play",
	Pause = "Pause" :: "Pause",
	Cue = "Cue" :: "Cue",
	CueHold = "CueHold" :: "CueHold",
	CueRelease = "CueRelease" :: "CueRelease",
	Tempo = "Tempo" :: "Tempo",
	Sync = "Sync" :: "Sync",
	NudgeDown = "NudgeDown" :: "NudgeDown",
	NudgeUp = "NudgeUp" :: "NudgeUp",
	NudgeRelease = "NudgeRelease" :: "NudgeRelease",
	ScrubHold = "ScrubHold" :: "ScrubHold",
	ScrubRelease = "ScrubRelease" :: "ScrubRelease",
	Scrub = "Scrub" :: "Scrub",
	Loop = "Loop" :: "Loop",
	LoopHalve = "LoopHalve" :: "LoopHalve",
	LoopDouble = "LoopDouble" :: "LoopDouble",
	JumpBack = "JumpBack" :: "JumpBack",
	JumpFwd = "JumpFwd" :: "JumpFwd",
	LoopExit = "LoopExit" :: "LoopExit",
	HotCueSet = "HotCueSet" :: "HotCueSet",
	HotCueJump = "HotCueJump" :: "HotCueJump",
	HotCueClear = "HotCueClear" :: "HotCueClear",
	HotCueErase = "HotCueErase" :: "HotCueErase",
	CueClear = "CueClear" :: "CueClear",
	Brake = "Brake" :: "Brake",
	BrakeLength = "BrakeLength" :: "BrakeLength",
	KeyLock = "KeyLock" :: "KeyLock",
	Channel = "Channel" :: "Channel",
	Crossfader = "Crossfader" :: "Crossfader",
	Hype = "Hype" :: "Hype",
	Leave = "Leave" :: "Leave",
	Invite = "Invite" :: "Invite",
	Accept = "Accept" :: "Accept",
	Decline = "Decline" :: "Decline",
	JoinLine = "JoinLine" :: "JoinLine",
	LeaveLine = "LeaveLine" :: "LeaveLine",
	TakeDecks = "TakeDecks" :: "TakeDecks",
	VoteStart = "VoteStart" :: "VoteStart",
	VoteYes = "VoteYes" :: "VoteYes",
	VoteNo = "VoteNo" :: "VoteNo",
})

local Field = table.freeze({
	Verb = "verb",
	Deck = "deck",
	At = "at",
	Track = "track",
	Value = "value",
	Control = "control",
	Guest = "guest",
	Pad = "pad",
	Size = "size",
	Quantize = "quantize",
	Seq = "seq",
})
local Remote = table.freeze({ Request = "MixRequest", Rated = "MixRated", Parent = "DalbitMix" })
local State = table.freeze({ Name = "HallMix", Parent = "ReplicatedStorage" })

local DeckAttr = table.freeze({
	Track = "Track",
	Anchor = "Anchor",
	Pos = "Pos",
	Playing = "Playing",
	Preview = "Preview",
	Tempo = "Tempo",
	Nudge = "Nudge",
	Cue = "Cue",
	LoopStart = "LoopStart",
	LoopLength = "LoopLength",
	Owner = "Owner",
	HotCue = "HotCue",
	Held = "Held",
	Resume = "Resume",
	ScrubSerial = "ScrubSerial",
	ScrubKind = "ScrubKind",
	KeyLock = "KeyLock",
	BrakeBeats = "BrakeBeats",
	Braked = "Braked",
	RampFrom = "RampFrom",
	RampTo = "RampTo",
	RampSeconds = "RampSeconds",
})
local FlagAttr = table.freeze({ LoadAgainUntil = "LoadAgainUntil", SyncRefusedAt = "SyncRefusedAt", NextDj = "NextDj" })
local SEPARATOR = "_"
local ECHO_ACK = "Ack"
local Attr = table.freeze({
	Deck = DeckAttr,
	Control = Control,
	Shared = table.freeze({ Crossfader = "Crossfader", CrossOwner = "CrossOwner", Louder = "Louder" }),
	Flag = FlagAttr,
	Separator = SEPARATOR,
	Rev = "Rev",
	-- the attribute key of one deck's field or control, for example key("A", "Low")
	key = function(deck: string, field: string): string
		return deck .. SEPARATOR .. field
	end,
	-- the attribute key of one deck's hot cue pad (1-based), for example hotCue("A", 2)
	hotCue = function(deck: string, pad: number): string
		return deck .. SEPARATOR .. DeckAttr.HotCue .. tostring(pad)
	end,
	-- the attribute key of the server's echo of one player's presses (MixNames.Echo), for example ack(123)
	ack = function(userId: number): string
		return ECHO_ACK .. SEPARATOR .. tostring(userId)
	end,
})

-- one continuous control's key: its verb, deck and control (a missing part reads nil), for example "Channel_A_Low"
local function controlKey(verb: string, deck: string?, control: string?): string
	return verb .. SEPARATOR .. tostring(deck) .. SEPARATOR .. tostring(control)
end

-- what one jog scrub step sounds as (MixScrubRules.kind): None (a forward step or a slow drag), Chop (a slow backward drag) or
-- Backspin (a fast backward spin); the deck's ScrubKind attribute holds the last Chop or Backspin
local ScrubKind = table.freeze({ None = "None", Chop = "Chop", Backspin = "Backspin" })

-- A deck's track load as this client's audio sees it (MixEngine.loadStatus): still loading, or failed
local LoadStatus = table.freeze({ Loading = "Loading", Failed = "Failed" })

-- the hall lights' beat on this client: HallPulse.client writes it, ProfileFxClient reads it
local Lights = table.freeze({ Folder = "HallLights", Pulse = "HallPulse" })

local Encoding = table.freeze({ NoTrack = "", NoLoop = 0, NoHotCue = -1, NoDeck = "", NoSeq = 0 })

-- one player's echo: the latest Seq handled, the state's Rev then, and the lowest parked Seq (Encoding.NoSeq: none)
export type Echo = { seq: number, rev: number, parked: number }
local ECHO_FORMAT = "%d/%d/%d" -- seq, rev, parked
local ECHO_PATTERN = "^(%d+)/(%d+)/(%d+)$" -- ECHO_FORMAT read back
local Echo = table.freeze({
	encode = function(echo: Echo): string
		return string.format(ECHO_FORMAT, echo.seq, echo.rev, echo.parked)
	end,
	decode = function(value: unknown): Echo?
		if type(value) ~= "string" then
			return nil
		end
		local seq, rev, parked = string.match(value, ECHO_PATTERN)
		if seq == nil or rev == nil or parked == nil then
			return nil
		end
		return { seq = tonumber(seq) :: number, rev = tonumber(rev) :: number, parked = tonumber(parked) :: number }
	end,
})

local Filter = table.freeze({
	Lowpass = "Lowpass",
	Highpass = "Highpass",
	Flat = "Flat",
})

local Reject = table.freeze({
	Shape = "shape",
	Verb = "verb",
	Deck = "deck",
	Control = "control",
	Value = "value",
	Track = "track",
	Guest = "guest",
	Pad = "pad",
	Seq = "seq",
})

local Rating = table.freeze({
	Clean = "CLEAN" :: "CLEAN",
	Smooth = "SMOOTH" :: "SMOOTH",
	Rough = "ROUGH" :: "ROUGH",
})

local SetWord = table.freeze({
	GreatSet = "GREAT SET" :: "GREAT SET",
	GoodSet = "GOOD SET" :: "GOOD SET",
	SetDone = "SET DONE" :: "SET DONE",
})

local LineState = table.freeze({
	Waiting = "Waiting" :: "Waiting",
	CalledUp = "CalledUp" :: "CalledUp",
	OnDecks = "OnDecks" :: "OnDecks",
	Guest = "Guest" :: "Guest",
	HandingOver = "HandingOver" :: "HandingOver",
	Dropped = "Dropped" :: "Dropped",
})

local Lock = table.freeze({
	Idle = "Idle" :: "Idle",
	ReadOnly = "ReadOnly" :: "ReadOnly",
})

-- Screen words: upper case, one row, no middle dot. A word with %s or %d is a format (string.format).
local Words = table.freeze({
	-- the booth and the line
	JoinLine = "JOIN DJ LINE",
	LeaveLine = "LEAVE DJ LINE",
	TakeDecks = "TAKE THE DECKS",
	OpenDecks = "OPEN DECKS", -- the reopen prompt at the console while the DJ's panel is closed (MixPanelReopen)
	CalledUp = "YOU'RE UP, TAKE THE DECKS",
	YourPlace = "YOU ARE %s", -- the place as an ordinal: 3RD
	LeftLine = "LEFT THE DJ LINE",
	Missed = "CALL MISSED", -- a first missed call-up
	-- the DJ LINE panel (brief 61 items 159 and 165)
	DjLine = "DJ LINE", -- the disc's hover label and the panel's heading
	PanelBackIn = "BACK IN %s", -- the DJ LINE panel's line action while a skipped DJ's bar runs, its clock: BACK IN 14:20
	InLine = "%d IN LINE", -- the players waiting
	InLineOver = "%d+ IN LINE", -- past MixLineConfig.Panel.MaxCount
	LineEmpty = "LINE EMPTY",
	LinePaused = "LINE PAUSED", -- the panel's tag while the line is paused (MixLineRules.setClosed)
	DecksFree = "DECKS FREE",
	DjRoleLocked = "DJ ROLE LOCKED",
	NextLabel = "NEXT",
	NextYou = "YOU",
	YourPlaceLabel = "YOUR PLACE",
	YoureUp = "YOU'RE UP",
	LeaveConfirm = "LEAVE",
	SkipAsk = "START A SKIP VOTE?",
	VoteYes = "VOTE YES",
	Cancel = "CANCEL",
	Voted = "VOTED",
	B2bInvite = "B2B INVITE",
	UnlockFor = "UNLOCK FOR", -- the unlock's question before its price Amount and Question: UNLOCK FOR [coin] 2,500?
	Question = "?", -- after a question's last word or Amount
	BalanceLabel = "BALANCE", -- the balance row's label: BALANCE [coin] 3,120 TO [coin] 620
	BalanceTo = "TO", -- between the balance before and after a spend, each an Amount
	Confirm = "CONFIRM",
	SkipDjIn = "SKIP DJ IN %s", -- SKIP DJ unavailable until the vote opens, its clock: 1:12
	CouldntJoin = "COULDN'T JOIN", -- a JOIN or LEAVE the line did not take
	Unlock = "UNLOCK",
	DecksBusy = "DECKS BUSY, TRY AGAIN", -- notice: the decks refused a take
	CantTakeDecks = "CAN'T TAKE THE DECKS", -- notice: the seat was refused or the call-up had expired
	-- notices for a refused line or decks press (brief 86 item 7.6; MixLineApply maps each MixLineNames.Refusal to one)
	RemovedByVote = "REMOVED BY VOTE, TRY LATER",
	AlreadyInLine = "ALREADY IN THE LINE",
	NotYourTurn = "NOT YOUR TURN YET",
	HandoverUnderWay = "HANDOVER UNDER WAY",
	CantPair = "CAN'T PAIR WITH THEM NOW",
	NotAtBooth = "THEY'RE NOT AT THE BOOTH", -- notices to the host about the guest (brief 86 item 7.8)
	TheyreBusy = "THEY'RE BUSY",
	TheyCantDj = "THEY CAN'T DJ NOW",
	InviteExpired = "INVITE EXPIRED",
	LeaveDecksFirst = "LEAVE THE DECKS FIRST", -- a JOIN at one venue while on the decks at another
	LeaveDecks = "LEAVE THE DECKS", -- the console prompt and the panel's disc for a player on the decks
	NextDj = "NEXT DJ",
	-- a deck
	DeckA = "DECK A",
	DeckB = "DECK B",
	Mixer = "MIXER",
	Load = "LOAD",
	LoadAgain = "LOAD AGAIN TO REPLACE",
	Play = "PLAY",
	Pause = "PAUSE",
	Cue = "CUE",
	Sync = "SYNC",
	NudgeDown = "NUDGE -",
	NudgeUp = "NUDGE +",
	TempoDown = "TEMPO -",
	TempoUp = "TEMPO +",
	HotCue = "HOT CUE",
	HotCueClear = "CLEAR",
	Reach = "REACH",
	OnAir = "ON AIR",
	InMix = "IN MIX",
	Loading = "LOADING",
	LoadFailed = "LOAD FAILED",
	PanelTitle = "HALL DECKS",
	LoadTo = "LOAD TO %s", -- the deck's word: DECK B
	OtherIs = "%s IS %s", -- the other deck's letter and its BPM: A IS 122.0
	BpmUnit = "BPM",
	OnDeck = "ON DECK %s",
	ListSeparator = " | ",
	NoGuests = "NO ONE ELSE IN THE HALL",
	Played = "PLAYED",
	Party = "PARTY",
	-- the mixer
	Low = "LOW",
	Mid = "MID",
	High = "HIGH",
	Filter = "FILTER",
	Fader = "FADER",
	Crossfader = "CROSSFADER",
	Headphone = "HEADPHONE",
	HeadphoneLevel = "HEADPHONE LEVEL",
	Hype = "HYPE",
	-- the ratings and the set
	Clean = "CLEAN",
	Smooth = "SMOOTH",
	Rough = "ROUGH",
	GreatSet = "GREAT SET",
	GoodSet = "GOOD SET",
	SetDone = "SET DONE",
	RejoinLine = "REJOIN DJ LINE",
	-- the turn-end card (the Moments and States boards)
	LeftEarly = "LEFT EARLY",
	Skipped = "SKIPPED",
	Shift = "SHIFT",
	Jobs = "JOBS",
	MoonPay = "+%d MOON",
	LabelValue = "%s %s", -- a pay beside its label on one line: JOBS +5 MOON
	GradeSeparator = " ", -- between the turn's blend ratings: CLEAN CLEAN SMOOTH
	BackIn = "DJ LINE BACK IN %s", -- a skipped DJ's bar clock: DJ LINE BACK IN 14:20
	-- the vote
	SkipDj = "SKIP DJ",
	SkipVote = "SKIP DJ? YES NO",
	Clock = "%d:%02d",
	Yes = "YES",
	No = "NO",
	VoteTally = "YES %d OF %d NEEDED",
	DjSkipped = "DJ SKIPPED",
	VoteFailed = "VOTE FAILED",
	RemoveDj = "REMOVE DJ",
	RemoveAndBar = "REMOVE AND BAR",
	-- back to back
	InviteB2b = "INVITE B2B",
	B2bWith = "B2B WITH %s",
	Accept = "ACCEPT",
	Decline = "DECLINE",
	-- LEAVE DECKS asks first (the States board, brief 61 item 157 BC-DJ-2): its question and its buttons
	LeaveQuestion = "LEAVE THE DECKS?",
	Leave = "LEAVE",
	Stay = "STAY",
	-- the read-only panel after a handover is taken (item 153.3), and a deck another player holds: DECK B JOON
	HasDecks = "%s HAS THE DECKS",
	DeckOf = "%s %s",
	-- the key hint rows (the Main and States boards, BC-DJ-19): a deck's action with its letter (CUE A), the words after
	-- the caps
	KeyAction = "%s %s",
	Nudge = "NUDGE",
	Fine = "FINE",
	Move = "MOVE",
	Press = "PRESS",
	Adjust = "ADJUST",
	Close = "CLOSE",
})

local MixNames = table.freeze({
	Deck = Deck,
	Control = Control,
	Verb = Verb,
	Field = Field,
	Remote = Remote,
	State = State,
	Attr = Attr,
	Encoding = Encoding,
	Echo = Echo,
	LoadStatus = LoadStatus,
	ScrubKind = ScrubKind,
	Filter = Filter,
	Reject = Reject,
	Rating = Rating,
	SetWord = SetWord,
	LineState = LineState,
	Lock = Lock,
	Words = Words,
	Lights = Lights,
	controlKey = controlKey,
})

return MixNames
