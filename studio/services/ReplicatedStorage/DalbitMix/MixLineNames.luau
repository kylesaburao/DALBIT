--!strict
-- MixLineNames: the names the DJ line rules share, defined once (docs/detail-notes/61/dj-workflow.md sections 1, 2 and 4). Pure Luau,
-- no Roblox API; requires WorkNames (the shift book's names).
--   Kind     -- event kinds: Joined, LeftLine, CallUp, Missed, Dropped, TookDecks, HandoverBegan, HandoverCancelled, TurnPending, TurnEnd,
--               SongCounted, InviteSent, InviteExpired, InviteDeclined, GuestJoined, GuestLeft, HostLeft, IncomingLeft, VoteStarted,
--               VoteBallot, VotePassed, VoteFailed, Barred, Refused, LineClosed and LineOpened (the line paused and resumed:
--               MixLineRules.setClosed; LineClosed's id is the player whose call the pause withdrew, nil with none)
--   Outcome  -- a turn's end: Completed (all songs counted, or handed over at the cap, or left after all songs), Forfeit (voted off or
--               removed), Left (left or disconnected before all songs counted), Short (a second silence fill ended it before all
--               songs counted; not Forfeit, so the server decides its pay)
--   Refusal  -- the reason of a Refused event, or of a returned (false, reason); OtherVenue is a JOIN refused because the player
--               holds the decks at another venue (Mix.server's venue check, not the line's rules)
--   Reason   -- the reason of a Dropped, VoteFailed or Barred event
--   SeatPhase -- a DJ seat's phase (MixLineSeat): Off (no seat), Seated (the shift book holds it), Ending (the line is closing it)
--   SeatEnd  -- why a seat ends, MixLineRules.seatEnded's one input: Left (the player left the server), ShiftEnded (the shift book
--               ended a shift outside the line), Idle (the shift book's idle rule ended it), Removed (staff removal), OutOfArea (the
--               player left the music area), Asked (the player asked to leave the decks: the LEAVE THE DECKS? confirm's LEAVE).
--               Mix.server feeds Left and ShiftEnded (DeckHooks' stopped callback names no reason, so an idle end and CLOCK OUT
--               arrive as ShiftEnded); a staff REMOVE DJ and a passed SKIP DJ vote end the DJ's seat as Removed; MixLinePresence
--               ends it as OutOfArea (a deck holder present outside the venue's area at once, anyone else past the grace)
--   Ordinal  -- the place suffixes (1ST, 2ND, 3RD, then TH) and the digits that pick them
--   State    -- the line's published Configuration: Name (HallMixLine) and Parent (ReplicatedStorage)
--   Strip    -- the attribute keys on that Configuration: what every listener in the hall sees (CanSkip, VoteText, VoteEndsAt,
--               Result, ResultEndsAt, Played: the turn's track keys joined by Encoding.PlayedSeparator, CapEndsAt: the server time
--               the running turn's cap is reached, Closed: true while the line is paused, else absent); no key names a player
--   Encoding -- PlayedSeparator, the Played attribute's separator
--   Mine     -- the Player attribute keys each player sees of themself (State, Place, Action, CalledEndsAt, CanVote, Invite,
--               InviteEndsAt, Notice, and the turn-end card's SetWord, SetWordEndsAt, SetOutcome (an Outcome name), SetGrades
--               (the turn's blend ratings), SetShift and SetJobs (MOON), BarEndsAt (a vote's bar on the player), and Closed
--               (true while the line the player's view comes from is paused, else absent))
--   PanelHall -- the DJ LINE panel's attribute keys on the line's Configuration (brief 61 items 159 and 165): NextName (the first
--               player waiting, never the DJ or guest), NextMore (how many more wait), OnDecks (a player DJs; names nobody),
--               SkipRefusal (why SKIP DJ may not start now, a MixLineNames.Refusal) and SkipOpensAt (when voting opens)
--   PanelMine -- the DJ LINE panel's Player attribute keys: Place (the player's place in the line, a number), Voted (their ballot
--               is in), Locked (no DJ role), BarredUntil (a skipped DJ's bar end), TurnResult and TurnResultEndsAt (the player's
--               own last turn's Outcome name and until when it shows), MarkAt and MarkEndsAt (the server time of the latest line
--               event that marks the player's DJ LINE disc pending, and when that news lapses, nil while it holds until seen:
--               MixLineDisc.marks)
--   Action   -- what the console prompt does for a player: Join, Leave, Take, LeaveDecks (a player on the decks: the DJ, its guest
--               or the incoming DJ; the client opens the LEAVE THE DECKS? confirm, the server does nothing on the press); None
--               is no prompt (an empty Action attribute)
--   Bus      -- the BindableEvents under ServerStorage.<Folder>: SetRated (player, set word, zone, booking token, work-end timestamp) and Crowd (rating word,
--               zone: the venue's zone, fired for every venue)
--   Console  -- the runtime prompt's instance names under Workspace: Folder, Part (the JOIN point's), DeckPart (the second part
--               at the decks, where a venue's booth has one: MixVenues.Booth's deckPrompt) and Prompt (on each part)
--   Path     -- the instance names the server wiring reaches by name: Mix (ReplicatedStorage's folder of this system), Sound and
--               Playlists (the music's server)
--   Stat     -- the profile counter a good set bumps: GreatSets
--   Role     -- the roster role the DJ line asks DeckHooks.may about: Dj (WorkNames.Role.Dj)
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineNames. Tested through tests/mix_line_rules.luau and the server's tests/mix_line.luau.
local WorkNames = require("../DalbitWork/WorkNames")

export type SeatPhase = "Off" | "Seated" | "Ending"
export type SeatEnd = "Left" | "ShiftEnded" | "Idle" | "Removed" | "OutOfArea" | "Asked"

local Kind = table.freeze({
	Joined = "Joined" :: "Joined",
	LeftLine = "LeftLine" :: "LeftLine",
	CallUp = "CallUp" :: "CallUp",
	Missed = "Missed" :: "Missed",
	Dropped = "Dropped" :: "Dropped",
	TookDecks = "TookDecks" :: "TookDecks",
	HandoverBegan = "HandoverBegan" :: "HandoverBegan",
	HandoverCancelled = "HandoverCancelled" :: "HandoverCancelled",
	TurnPending = "TurnPending" :: "TurnPending",
	TurnEnd = "TurnEnd" :: "TurnEnd",
	SongCounted = "SongCounted" :: "SongCounted",
	InviteSent = "InviteSent" :: "InviteSent",
	InviteExpired = "InviteExpired" :: "InviteExpired",
	InviteDeclined = "InviteDeclined" :: "InviteDeclined",
	GuestJoined = "GuestJoined" :: "GuestJoined",
	GuestLeft = "GuestLeft" :: "GuestLeft",
	HostLeft = "HostLeft" :: "HostLeft",
	IncomingLeft = "IncomingLeft" :: "IncomingLeft",
	VoteStarted = "VoteStarted" :: "VoteStarted",
	VoteBallot = "VoteBallot" :: "VoteBallot",
	VotePassed = "VotePassed" :: "VotePassed",
	VoteFailed = "VoteFailed" :: "VoteFailed",
	Barred = "Barred" :: "Barred",
	Refused = "Refused" :: "Refused",
	LineClosed = "LineClosed" :: "LineClosed",
	LineOpened = "LineOpened" :: "LineOpened",
})
local Outcome = table.freeze({
	Completed = "Completed" :: "Completed",
	Forfeit = "Forfeit" :: "Forfeit",
	Left = "Left" :: "Left",
	Short = "Short" :: "Short",
})
local Refusal = table.freeze({
	Barred = "barred",
	AlreadyQueued = "already queued",
	NotQueued = "not queued",
	NotCalled = "not called up",
	Expired = "call-up expired",
	Busy = "decks busy",
	NoTurn = "no turn",
	NotDj = "not the dj",
	NotInHall = "not in the hall",
	Handover = "handover under way",
	Self = "self",
	Blocked = "pair blocked",
	NoInvite = "no invite",
	TooEarly = "too early",
	TooFew = "too few voters",
	VoteSpent = "vote spent",
	VoteRunning = "vote running",
	NoVote = "no vote",
	NotVoter = "not a voter",
	Voted = "already voted",
	OtherVenue = "on the decks at another venue",
})
local Reason = table.freeze({
	Missed = "missed",
	OutOfHall = "out of the hall",
	Barred = "barred",
	Ended = "turn ended",
	TooFew = "not enough yes votes",
})
local SeatPhase = table.freeze({
	Off = "Off" :: "Off",
	Seated = "Seated" :: "Seated",
	Ending = "Ending" :: "Ending",
})
local SeatEnd = table.freeze({
	Left = "Left" :: "Left",
	ShiftEnded = "ShiftEnded" :: "ShiftEnded",
	Idle = "Idle" :: "Idle",
	Removed = "Removed" :: "Removed",
	OutOfArea = "OutOfArea" :: "OutOfArea",
	Asked = "Asked" :: "Asked",
})
local Ordinal = table.freeze({
	Suffix = table.freeze({ [1] = "ST", [2] = "ND", [3] = "RD" }),
	Other = "TH",
	Tens = 10, -- the last digit
	Hundred = 100,
	TeenFirst = 11, -- 11TH, 12TH, 13TH
	TeenLast = 13,
})

local State = table.freeze({ Name = "HallMixLine", Parent = "ReplicatedStorage" })
local Strip = table.freeze({
	CanSkip = "CanSkip",
	VoteText = "VoteText",
	VoteEndsAt = "VoteEndsAt",
	Result = "Result",
	ResultEndsAt = "ResultEndsAt",
	Played = "Played",
	CapEndsAt = "CapEndsAt",
	Closed = "Closed",
})
local Encoding = table.freeze({ PlayedSeparator = "," })
local Mine = table.freeze({
	State = "MixLineState",
	Place = "MixLinePlace",
	Action = "MixLineAction",
	CalledEndsAt = "MixLineCalledEndsAt",
	CanVote = "MixLineCanVote",
	Invite = "MixLineInvite",
	InviteEndsAt = "MixLineInviteEndsAt",
	Notice = "MixLineNotice",
	Answered = "MixLineAnswered",
	SetWord = "MixLineSetWord",
	SetWordEndsAt = "MixLineSetWordEndsAt",
	SetOutcome = "MixLineSetOutcome",
	SetGrades = "MixLineSetGrades",
	SetShift = "MixLineSetShift",
	SetJobs = "MixLineSetJobs",
	BarEndsAt = "MixLineBarEndsAt",
	Closed = "MixLineClosed",
})
local PanelHall = table.freeze({
	NextName = "PanelNextName",
	NextMore = "PanelNextMore",
	OnDecks = "PanelOnDecks",
	SkipRefusal = "PanelSkipRefusal",
	SkipOpensAt = "PanelSkipOpensAt",
})
local PanelMine = table.freeze({
	Place = "MixLinePanelPlace",
	Voted = "MixLineVoted",
	Locked = "MixLineLocked",
	BarredUntil = "MixLineBarredUntil",
	TurnResult = "MixLineTurnResult",
	TurnResultEndsAt = "MixLineTurnResultEndsAt",
	MarkAt = "MixLineMarkAt",
	MarkEndsAt = "MixLineMarkEndsAt",
})
local Action = table.freeze({ Join = "Join", Leave = "Leave", Take = "Take", LeaveDecks = "LeaveDecks", None = "None" })
local Bus = table.freeze({ Folder = "DalbitMix", SetRated = "SetRated", Crowd = "Crowd" })
local Console =
	table.freeze({ Folder = "MixLineConsole", Part = "ConsoleFront", DeckPart = "ConsoleDeck", Prompt = "LinePrompt" })
local Path = table.freeze({
	Mix = "DalbitMix",
	Sound = "DalbitSound",
	Playlists = "Playlists",
})
local Stat = table.freeze({ GreatSets = "greatSets" })
local Role = table.freeze({ Dj = WorkNames.Role.Dj })

return table.freeze({
	Kind = Kind,
	Outcome = Outcome,
	Refusal = Refusal,
	Reason = Reason,
	SeatPhase = SeatPhase,
	SeatEnd = SeatEnd,
	Ordinal = Ordinal,
	State = State,
	Strip = Strip,
	Encoding = Encoding,
	Mine = Mine,
	PanelHall = PanelHall,
	PanelMine = PanelMine,
	Action = Action,
	Bus = Bus,
	Console = Console,
	Path = Path,
	Stat = Stat,
	Role = Role,
})
