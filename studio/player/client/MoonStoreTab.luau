--!strict
-- The MOON panel's STORE tab (brief 61 item 15; README section 30): what MOONLIGHT sells for Robux, in three sections
-- (MoonStoreRules.sections): PASSES, MOON PACKS and MOMENTS. Every row is one line, Kit.MoonPanel's spacing: the name
-- at the left, its row action in the row actions' column (look.spendW at RobuxWidestPrice: every R$ price fits) and its
-- price once: on its BUY ("BUY R$ 499", a Robux spend), else as a price chip ("R$ 499") before the column (OWNED, or no
-- id yet); a row's blurb (its Line) sits under it in Secondary words on one line, cut short at its end. A pass shows
-- OWNED once held; a product with no id yet (Kit.Store's Id) is dimmed and has no action. A pack's second row is GIFT,
-- with the picker of the other players in this server below it while GIFT is lit (MoonRules.giftTo; the same picker as
-- SHOP's). MOMENTS shows the moment on show (NOW) and the ones waiting (NEXT) from State; BUY reads FULL while the
-- server's queue is full, and the confetti's BUY (and its FREE row, the VIP's daily one) is dimmed outside ECLIPSE (the
-- local player's InClubAttribute, the DANCE HUD's venue flag; the server checks).
--   MoonStoreTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- The requests are the profile server's actions (Kit.Profile.Actions), sent through draw.send: BuyRobux (kind, key,
-- recipient user id or nothing) and FreeMoment. The tab redraws when the player enters or leaves ECLIPSE (a connection
-- held for the tab box, look.connect).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStoreTab. Mirror of studio/player/client/MoonStoreTab.luau in the
-- project folder.
local Players = game:GetService("Players")

local Kit = require("../DalbitShared/Kit")

local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local MoonStoreRules = require("./MoonStoreRules")

type Draw = MoonLook.Draw
type Row = MoonStoreRules.Row

local MoonStoreTab = {}

local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local ROLE = HudText.Role
local ACT, LOOK = MoonRules.Act, MoonRules.Look
local REQUEST = Kit.Profile.Actions
local IN_ECLIPSE = Kit.ClubLife.Client.InClubAttribute

-- the blurb under a row: one line of Secondary words, cut short at its end
local function describe(sec: Frame, words: string, dim: boolean, draw: Draw)
	local look = draw.look
	local t = look.label(look.row(sec, look.labelH), LEFT, if dim then ROLE.Disabled else ROLE.Secondary, words)
	t.TextTruncate = Enum.TextTruncate.AtEnd
end

-- a row's one line: its name at the left, `chip` before the action column, `a` in the column (nil: none), tapped to `tap`
local function line(
	sec: Frame,
	name: string,
	chip: string?,
	dim: boolean,
	a: MoonRules.Action?,
	tap: (() -> ())?,
	draw: Draw
)
	local look = draw.look
	local f = look.row(sec, look.chipH)
	local colW = look.spendW(draw.V.RobuxWidestPrice)
	local room = colW + look.rowGap
	look.label(f, LEFT, if dim then ROLE.Disabled else ROLE.Primary, name, room)
	if chip ~= nil then
		look.label(f, RIGHT, if dim then ROLE.Disabled else ROLE.Secondary, chip, room)
	end
	if a ~= nil then
		look.action(f, a, tap, colW)
	end
end

local function buyTap(r: Row, draw: Draw): () -> ()
	return function()
		draw.send(REQUEST.BuyRobux, r.kind, r.key)
	end
end

-- a pack's GIFT row and, while it is lit, the picker of the other players: each with SEND, or NO ONE ELSE HERE
local function giftRows(sec: Frame, r: Row, a: MoonRules.Action, draw: Draw)
	local look, state = draw.look, draw.state
	local open = state.giftFor == r.key
	local shown = if open then MoonRules.action(a.act, a.text, LOOK.Lit) else a
	line(sec, draw.V.ForSomeoneHere, nil, false, shown, function()
		MoonHudState.toggleGift(state, r.key)
		draw.render()
	end, draw)
	if not open then
		return
	end
	local people = {}
	for _, p in Players:GetPlayers() do
		table.insert(people, { id = p.UserId, name = p.DisplayName })
	end
	local to = MoonRules.giftTo(MoonRules.giftTargets(people, Players.LocalPlayer.UserId), draw.V, r.chip)
	look.note(sec, ROLE.Secondary, to.heading)
	local colW = look.spendW(draw.V.RobuxWidestPrice)
	local room = colW + look.rowGap
	for _, l in to.lines do
		local f = look.row(sec, look.chipH)
		look.nameText(f, l.label, state.panelW - 2 * look.panelPad - room, look.nameKeep)
		local target = l.action.target
		look.action(f, l.action, function()
			draw.send(REQUEST.BuyRobux, r.kind, r.key, target)
			state.giftFor = nil
			draw.render()
		end, colW)
	end
	if to.empty ~= nil then
		look.note(sec, ROLE.Disabled, to.empty)
	end
end

local function drawRow(sec: Frame, r: Row, draw: Draw)
	local main = r.main
	-- the price shows once: on a Robux spend's button, else as the row's chip
	local chip = if main ~= nil and main.robux == true then nil else r.chip
	line(sec, r.name, chip, r.dim, main, if main ~= nil and main.act == ACT.Buy then buyTap(r, draw) else nil, draw)
	describe(sec, r.blurb, r.dim, draw)
	local free = r.free
	if free ~= nil then
		line(sec, draw.V.StoreFreeLine, nil, false, free, function()
			draw.send(REQUEST.FreeMoment)
		end, draw)
	end
	local gift = r.gift
	if gift ~= nil then
		giftRows(sec, r, gift, draw)
	end
end

local function section(nextSection: () -> Frame, heading: string, rows: { Row }, draw: Draw): Frame
	local sec = nextSection()
	draw.look.note(sec, ROLE.Primary, heading)
	for _, r in rows do
		drawRow(sec, r, draw)
	end
	return sec
end

function MoonStoreTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local view = state.view
	if view == nil then
		look.note(b, ROLE.Disabled, V.Unavailable)
		return
	end
	local player = Players.LocalPlayer
	look.connect(
		b,
		player:GetAttributeChangedSignal(IN_ECLIPSE):Connect(function()
			if draw.state.shown == MoonNames.Tab.Store then -- the box's rows stay until it is drawn anew
				draw.render()
			end
		end)
	)
	local order = MoonStoreRules.orderOf(Kit.Store)
	local s = MoonStoreRules.sections(view, Kit.Store, V, order, player:GetAttribute(IN_ECLIPSE) == true)
	local nextSection = look.sections(b)
	section(nextSection, V.StoreHeadingPasses, s.passes, draw)
	section(nextSection, V.StoreHeadingPacks, s.packs, draw)
	local moments = section(nextSection, V.StoreHeadingMoments, s.moments, draw)
	look.line(moments, V.StoreNow, ROLE.Secondary, s.now)
	if #s.next == 0 then
		look.line(moments, V.StoreNext, ROLE.Secondary, V.StoreNone)
	end
	for i, words in s.next do
		look.line(moments, if i == 1 then V.StoreNext else "", ROLE.Secondary, words)
	end
end

return table.freeze(MoonStoreTab)
