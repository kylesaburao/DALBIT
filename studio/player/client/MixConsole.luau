--!strict
-- The existing instrument owners supply the controls and per-deck tools. Lay
-- out those exact pieces in physical pixels, including independent A/B banks.
local Sheet = require("./WorkSheet")
type Parts = typeof(require("../DalbitMix/MixPanelNames"))
type Names = typeof(require("../DalbitMix/MixNames"))
type Read = (string) -> { x: number, y: number, w: number, h: number }?
local Console = {}
export type Bank = { height: number, mixer: number, tracks: number }
function Console.place(
	m: Parts,
	names: Names,
	rectOf: Read,
	tools: { [string]: boolean }?,
	width: number,
	s: Sheet.Style
): Bank
	local e, d, c = m.Element, m.DeckPart, m.ChannelPart
	local y = 0
	local function row(keys: { string }, h: number?, square: boolean?, vertical: boolean?)
		local count = 0
		for _, name in keys do
			if rectOf(name) then
				count += 1
			end
		end
		if count == 0 then
			return
		end
		local height = h or s.Target
		local span = (width + s.Gap) / count
		local index = 0
		for _, name in keys do
			local entry = rectOf(name)
			if not entry then
				continue
			end
			local w = if vertical then s.Target elseif square then math.min(height, span - s.Gap) else span - s.Gap
			local x = span * index + (span - s.Gap - w) / 2
			local rect = entry
			rect.x, rect.y, rect.w, rect.h = x, y, w, if square then w else height
			index += 1
		end
		y += height + s.Gap
	end
	local function pair(part: string, h: number?, square: boolean?, vertical: boolean?)
		row({ m.deck(names.Deck.A, part), m.deck(names.Deck.B, part) }, h, square, vertical)
	end
	local small = s.Meta + s.Gap
	row({ e.SongLabel, e.Song, e.CapLabel, e.Cap }, small)
	row({ e.LineNotice }, small)
	pair(d.Name, small)
	pair(d.Air, small)
	pair(d.TrackRow, small)
	pair(d.Notice, small)
	pair(d.Time, small)
	pair(d.LaneTag, small)
	pair(d.Lane)
	pair(d.Overview)
	pair(d.PhraseHint, small)
	pair(d.PhraseCount, small)
	pair(d.PhaseTag, small)
	row({ e.PhaseMeter, e.PhaseReadout }, small)
	pair(d.Jog, math.min(3 * s.Target, (width - s.Gap) / 2), true)
	pair(d.BpmLabel, small)
	pair(d.Bpm, small)
	local function transport(left: string, right: string)
		local function parts(id: string): { string }
			local open = tools ~= nil and tools[id] == true
			local k = if open then right else left
			return { m.deck(id, k) }
		end
		row({ parts(names.Deck.A)[1], parts(names.Deck.B)[1] })
	end
	transport(d.Cue, d.Cue)
	transport(d.Play, d.Play)
	pair(d.Tools)
	transport(d.Sync, d.Quantize)
	transport(d.Loop, d.Size)
	transport(d.Brake, d.BrakeLength)
	for i, tool in { d.JumpBack, d.JumpFwd, d.Halve, d.Double } do
		transport(m.PadParts[i], tool)
	end
	pair(d.Key)
	pair(d.CrossTag, small)
	row({ e.Crossfader })
	pair(d.TempoLabel, small)
	pair(d.Tempo, small)
	pair(d.TempoFineUp)
	pair(d.TempoTop, small)
	pair(d.TempoFader, 3 * s.Target, false, true)
	pair(d.TempoFoot, small)
	pair(d.TempoFineDown)
	row({ e.Hype, e.More })
	row({ e.MoreInvite, e.MoreLeave })
	local mixer = y
	for _, part in { c.Tag, c.High, c.Mid, c.Low, c.Filter, c.Fader, c.Meter, c.Headphone } do
		local fader = part == c.Fader or part == c.Meter
		row(
			{ m.channel(names.Deck.A, part), m.channel(names.Deck.B, part) },
			if fader then 3 * s.Target else s.Target,
			false,
			fader
		)
	end
	row({ e.HeadphoneLevel })
	local tracks = y
	pair(d.Load)
	return { height = y - s.Gap, mixer = mixer, tracks = tracks }
end
return table.freeze(Console)
