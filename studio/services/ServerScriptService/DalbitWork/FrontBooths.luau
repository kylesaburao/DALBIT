--!strict
-- FrontBooths: the ECLIPSE VIP booths as the VIP host's SEAT VIP sees them (brief 61 item 44): each chunk Model named
-- Kit.VipBooths.ChunkPrefix .. x, its Seats found by their sit prompts (the CollectionService tag Kit.Seats.Name, as
-- VipBooths finds them), and which booth takes a party now (FrontRules.boothPick). It only reads: no seat is claimed, held
-- or moved. ModuleScript at ServerScriptService.DalbitWork.FrontBooths.
--
--   FrontBooths.new(ctx) -> Booths   ctx: { Kit, claimed (a seat is claimed by someone) }
--   booths.free(size) -> Found?      the first booth that takes a party of size (FrontRules.boothFits): its chunk's name and
--                                    the middle of its seats; nil when none does
-- Types: Booths, Found, Ctx.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local FrontRules = require(ReplicatedStorage.DalbitWork.FrontRules)

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))

export type Found = { key: string, at: Vector3 }
export type Booths = { free: (size: number) -> Found? }
export type Ctx = {
	Kit: KitT,
	claimed: (seat: Seat) -> boolean,
}

local FrontBooths = {}

function FrontBooths.new(ctx: Ctx): Booths
	local V = ctx.Kit.VipBooths

	local function chunkOf(seat: Instance): Instance?
		local node = seat.Parent
		while node ~= nil and node ~= workspace do
			if string.sub(node.Name, 1, #V.ChunkPrefix) == V.ChunkPrefix then
				return node
			end
			node = node.Parent
		end
		return nil
	end

	local function seatOfPrompt(prompt: Instance): Seat?
		local seat = if prompt.Parent ~= nil then prompt.Parent.Parent else nil
		return if seat ~= nil and seat:IsA("Seat") then seat else nil
	end

	local function view(seat: Seat): FrontRules.SeatView
		return {
			occupied = seat.Occupant ~= nil,
			disabled = seat.Disabled,
			claimed = ctx.claimed(seat),
			held = seat:GetAttribute(V.HeldAttribute) == true,
		}
	end

	local function free(size: number): Found?
		local seatsOf: { [Instance]: { Seat } } = {}
		for _, prompt in CollectionService:GetTagged(ctx.Kit.Seats.Name) do
			local seat = seatOfPrompt(prompt)
			local chunk = if seat ~= nil then chunkOf(seat) else nil
			if seat ~= nil and chunk ~= nil then
				local list = seatsOf[chunk] or {}
				table.insert(list, seat)
				seatsOf[chunk] = list
			end
		end
		local booths: { FrontRules.Booth } = {}
		local at: { [string]: Vector3 } = {}
		for chunk, seats in seatsOf do
			local views: { FrontRules.SeatView } = {}
			local sum = Vector3.zero
			for _, seat in seats do
				table.insert(views, view(seat))
				sum += seat.Position
			end
			table.insert(booths, { key = chunk.Name, seats = views })
			at[chunk.Name] = sum / #seats
		end
		local key = FrontRules.boothPick(booths, size)
		return if key ~= nil then { key = key, at = at[key] } else nil
	end

	return { free = free }
end

return FrontBooths
