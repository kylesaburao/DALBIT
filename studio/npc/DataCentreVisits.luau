--!strict
-- One worker owns one deck. Draw a visit on arrival, then follow its beats
-- in order. A shot borrows the whole body. Only display checks change facing
-- in place (the opposite panel, or the command table at the aisle midpoint).
local Visits = {}
export type Beat = {
	pitch: number,
	yaw: number,
	lean: number,
	raise: number,
	bend: number,
	weight: number,
	left: boolean?,
	shot: boolean?,
	across: boolean?,
	command: boolean?,
}
export type Card = { Beat }
export type Pool = { reads: { Card }, records: { Card } }
export type Deck = {
	pool: Pool,
	reads: { Card },
	records: { Card },
	seen: { [Card]: number },
	count: number,
	shotAt: number,
	last: Beat?,
}

-- Additions in degrees to the relaxed work pose. Yaw mirrors with the
-- inspection direction. Weight divides the worker's reading time.
local function beat(pitch: number, yaw: number, lean: number, raise: number, bend: number, weight: number): Beat
	return { pitch = pitch, yaw = yaw, lean = lean, raise = raise, bend = bend, weight = weight }
end
local shot = beat(0, 0, 0, 0, 0, 0)
shot.shot = true
local upper = beat(22, 0, 1, 0, 0, 1)
local lower = beat(-13, 4, -4, 3, 6, 1)
local column = beat(5, 14, -2, 5, 9, 1.2)
local across = beat(12, 0, 0, 0, 0, 1.3)
across.across = true
local command = beat(-3, 0, -1, 0, 0, 1.4)
command.command = true
local tablet = beat(-24, 0, -4, 7, 18, 0.9)
tablet.left = true
local confirm = beat(-5, -4, -2, 1, 4, 0.65)
local focus = beat(6, 0, -5, 2, 3, 1.4)

local function pool(reads: { Card }, records: { Card }): Pool
	for _, cards in { reads, records } do
		for _, card in cards do
			for _, step in card do
				if not table.isfrozen(step) then
					table.freeze(step)
				end
			end
			table.freeze(card)
		end
		table.freeze(cards)
	end
	return table.freeze({ reads = reads, records = records })
end

Visits.Operations = pool({
	{ upper, lower },
	{ lower, column, upper },
	{ column, focus },
	{ focus, upper, confirm },
	{ across, column },
	{ upper, across, lower },
	{ lower, across, focus, lower },
	{ tablet, upper, column },
	{ column, tablet, confirm },
	{ focus, tablet, focus },
	{ confirm, lower, column, confirm },
	{ tablet, across, upper, tablet },
}, {
	{ lower, shot, upper },
	{ tablet, column, shot },
	{ upper, across, shot, confirm },
	{ focus, shot, focus, lower },
	{ shot, upper, column, lower },
	{ command, shot, focus },
})

local seam = beat(-8, 6, -8, 9, 5, 1.25)
local base = beat(-23, -3, -8, 2, 7, 1)
local rail = beat(20, 6, 2, 5, 0, 1)
local serial = beat(-4, -13, -5, 12, 11, 1.3)
local latch = beat(-10, 0, -5, 16, 17, 0.85)
local back = beat(4, -22, 1, 0, 0, 0.8)
Visits.Racks = pool({
	{ seam, base },
	{ base, rail, confirm },
	{ rail, seam, base },
	{ serial, seam, serial },
	{ seam, latch, confirm },
	{ rail, serial, back },
	{ latch, base, rail, latch },
	{ back, base, serial },
	{ serial, rail },
	{ base, seam, back, base },
	{ confirm, latch, serial },
	{ rail, base, seam, back },
}, {
	{ seam, shot, confirm },
	{ base, shot, rail },
	{ serial, latch, shot, serial },
	{ rail, seam, shot, back },
	{ latch, shot, seam, base },
	{ back, serial, shot },
})

local glass = beat(-18, -9, -5, 0, 5, 1.15)
local header = beat(18, 9, 1, 1, 0, 1)
local trace = beat(3, 18, -2, 12, 10, 1.35)
local gauge = beat(-1, -14, -6, 5, 9, 1)
local level = beat(-9, 12, -3, 6, 4, 0.9)
Visits.Facilities = pool({
	{ glass, header },
	{ header, level, glass },
	{ level, trace },
	{ trace, gauge, level },
	{ gauge, tablet, gauge },
	{ tablet, glass, trace },
	{ glass, gauge, confirm },
	{ header, trace, tablet },
	{ trace, header, glass, level },
	{ level, tablet, header },
	{ gauge, trace, confirm },
	{ tablet, level, gauge, glass },
}, {
	{ header, gauge, shot },
	{ glass, shot, level },
	{ tablet, shot, trace },
	{ trace, glass, shot, confirm },
	{ level, header, shot, glass },
	{ gauge, shot, level, gauge },
})

Visits.Memory = 7
local GROUP = 3 -- two observations and one gesture, never consecutive gestures
type Draw = (number) -> number
function Visits.new(source: Pool): Deck
	return { pool = source, reads = {}, records = {}, seen = {}, count = 0, shotAt = 0, last = nil }
end

function Visits.draw(deck: Deck, draw: Draw): Card
	local index = deck.count % GROUP + 1
	if index == 1 then
		deck.shotAt = 1 + draw(GROUP - 1)
	end
	local record = index == deck.shotAt
	local cards: { Card } = if record then deck.records else deck.reads
	if #cards == 0 then
		cards = table.clone(if record then deck.pool.records else deck.pool.reads)
		if record then
			deck.records = cards
		else
			deck.reads = cards
		end
	end
	-- Draw without replacement. The last few visits of the previous
	-- rotation remain ineligible even when their pile has just refilled.
	local choices: { number } = {}
	local eligible = 0
	for i, card in cards do
		local last = deck.seen[card]
		if last == nil or deck.count - last >= Visits.Memory then
			eligible = i
			if card[1] ~= deck.last then
				table.insert(choices, i)
			end
		end
	end
	local pick = if #choices > 0 then choices[draw(#choices)] else eligible
	local card = table.remove(cards, pick) :: Card
	deck.count += 1
	deck.seen[card] = deck.count
	deck.last = card[#card]
	return card
end
return table.freeze(Visits)
