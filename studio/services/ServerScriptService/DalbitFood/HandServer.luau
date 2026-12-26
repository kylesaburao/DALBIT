--!strict
-- The hand's remotes on the server (phase 6b3-B2, brief 31; contract C2 in docs/detail-notes/6b/interfaces.md "6b3"):
-- the runtime glue between the hand client (ReplicatedStorage.DalbitFood.HandClient) and Eat's acts. Remote names are
-- Hand.REMOTE's, their classes Hand.REMOTE_CLASS's; nothing here trusts a client value.
--   Remotes.Hand (seq, act, ...): seq a whole number, act one of Eat.HAND's rows (Hand.ACT); the arguments decoded by
--     the row's shapes (key, string, string?, number, vector?, target, entry, diner: types and lengths checked, a target
--     or diner within Kit.Food.Eat.Reach of the player; an entry is a TableItems entry by key and id, never
--     Hand.TARGET.Held's diner, else refused Gone (HandServer.entryArg)); the act's rate (Kit.Food.Hand.Gaps, every act's
--     above 0, through DalbitShared.Limiter per player, only once the act is a row); for a table act
--     (HandRules.TABLE_ACTS) the table's access (HandRules.access over Tables.classOf, isMember and inReach, or this
--     module's stand-ins until B4's land: Setting.assigned or seated there, and seated there), except a Pick:
--     HandRules.mayPick over the item's table key, its class and Tables.isMember (anything but another table group's;
--     EatHand.handPick holds it to Kit.Food.Eat.Reach); on foot (seated nowhere), a Place or a PourBegin: HandRules.mayUse
--     (an Open table, or your group's), a Place's spot within Kit.Food.Eat.Reach of the root (else Reach; a pour's glass is
--     held to it by Interact.check); then the api's call. Every act answers on Remotes.HandResult (seq, ok, reason?), a refused one with a Hand.REASON or the act's
--     own reason (EatNames.WHY); a refusal FoodNotice.forHand names (an empty glass or bottle) also shows the player
--     its toast through m.notice (FoodNotice's, which keeps one reason quiet for Kit.Food.Menu.NoticeGap).
--   Remotes.HandAim (target, lean), unreliable: dropped unless the character's HandOn is set, the target is a finite
--     Vector3 within Kit.Food.Hand.ArmReach of the root, lean a finite number, and at most SendRate a second; then sent
--     on to every other player within ShowRadius as (character, target, lean, serverTime).
--   Remotes.Tablet (key): a string key at most Gaps.Tablet apart per player (the same Limiter), handed to onTablet's
--     functions (B4's). A leaving player's limiter record goes.
--   HandOn and HandKey (Hand.ATTR) on each player's character, every Kit.Food.Hand.PresenceTick, by HandRules.presence:
--     on, with the table's key, while seated at any table (a grill's or a tablet place's, spots or none: the hand is the
--     one way to pick what is served there); on foot, on with no key while an item you may pick (pickAccess) lies within
--     Kit.Food.Eat.Reach (HandPresence.count, stopping at the first; once on, out to Kit.Food.Hand.StandOffMargin more,
--     HandRules.standingReach, so it doesn't flicker at the edge) or while you hold something of the hand's own
--     (HandRules.holdsFood over Hand.ATTR.HeldKind: not a photocard), else off. A timer, not seat events: what lies in reach is sampled.
--
--   HandServer.connect(remotes, api, m) -> Server   remotes: ReplicatedStorage.DalbitFood.Remotes (the four made here
--       when missing); api: Eat's live api (its calls by name); m: { Kit, Tables, Setting, TableItems, Hand, HandRules,
--       Spots, Limiter and SayOnce (DalbitShared's), rows (Eat.HAND), seatKey (EatWorld's), notice (FoodNotice.Notice?:
--       without it a refusal that has a toast is warned once and not shown) }
--   server.onTablet(fn)   fn(player, key) for each Tablet request that passes its checks
--   server.mayAct(player, char, act, key, args) -> ok, why?   a table act's access as Remotes.Hand judges it (a Pick's
--       HandRules.mayPick, an on-foot Place or PourBegin's HandRules.mayUse and reach, else HandRules.access), for the
--       tools' acts on a table (ToolServer: a put back as a Place, a fold as a Wrap)
--   server.target(char, v, id) -> (target?, key?)   a pour target decoded as Remotes.Hand decodes one: an entry by its
--       table key and id, or (v Hand.TARGET.Held) a diner within reach by name, with the key of their seat
--   server.mayMixHeld(char, diner) -> ok, why?   whether char may mix a shot into the glass diner holds out: HandRules.mayMixHeld
--       over char being diner and the two seats' keys (seatKey), for the tools' Mix into a held glass (ToolServer)
--   HandServer.entryArg(key, id, Hand, find) -> (entry?, reason?)   the pure decode of an entry argument: find is
--       TableItems.find; Hand.TARGET.Held, a bad name or an entry not there gives nil and Hand.REASON.Gone
-- Connections: the remotes', Players' and each player's last as long as the server (this module is wired once).
-- Values: Kit.Food.Hand (Gaps, SendRate, ArmReach, ShowRadius, PresenceTick, StandOffMargin, SpotsFolder), Kit.Food.Eat (Reach,
-- WorkspaceFolder, TablesFolder), Kit.Food.Table.SettingsFolder, Kit.Food.Detail.Attr (Pivot, Held).
-- ModuleScript at ServerScriptService.DalbitFood.HandServer. Mirror of
-- studio/services/ServerScriptService/DalbitFood/HandServer.luau.

local EatNames = require("./EatNames")
local FoodNotice = require("./FoodNotice")
local HandPresence = require("./HandPresence")

local ARG, RIG = EatNames.ARG, EatNames.RIG

type Inst = any
type LimiterT = typeof(require(game.ReplicatedStorage.DalbitShared.Limiter))
type SayOnceT = typeof(require(game.ReplicatedStorage.DalbitShared.SayOnce))

export type Row = { call: string, args: { string } }
export type Server = {
	onTablet: (fn: (player: Inst, key: string) -> ()) -> (),
	mayAct: (player: Inst, char: Inst, act: string, key: string, args: { any }) -> (boolean, string?),
	target: (char: Inst, v: any, id: any) -> (Inst?, string?),
	mayMixHeld: (char: Inst, diner: Inst) -> (boolean, string?),
}

local HandServer = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

-- the longest key, id or name a client may send (a table key, an entry id, a character's name)
local MAX_NAME = 64

local function validName(v: any): boolean
	return type(v) == "string" and #v > 0 and #v <= MAX_NAME
end

-- an entry argument (EatNames.ARG.Entry): the TableItems entry at a table key and id. A diner's held glass
-- (Hand.TARGET.Held) is no entry, so it is refused with a reason, as are a bad name and an entry not there
function HandServer.entryArg(key: any, id: any, Hand: any, find: (key: string, id: string) -> any?): (any?, string?)
	if not validName(key) or not validName(id) or key == Hand.TARGET.Held then
		return nil, Hand.REASON.Gone
	end
	local entry = find(key, id)
	if entry == nil then
		return nil, Hand.REASON.Gone
	end
	return entry, nil
end

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- calls an optional API function (B4's Tables C8 calls) after its nil check, without the analyzer's refinement of it
local function callOptional(fn: any, ...: any): any
	return fn(...)
end

local function isType(v: any, name: string): boolean
	return typeof(v) == name
end

function HandServer.connect(remotes: Inst, api: any, m: any): Server
	local Players = game:GetService("Players")
	local Kit, Tables, Setting, TableItems = m.Kit, m.Tables, m.Setting, m.TableItems
	local Hand, HandRules, Spots = m.Hand, m.HandRules, m.Spots
	local H, E = Kit.Food.Hand, Kit.Food.Eat
	local R, ATTR = Hand.REASON, Hand.ATTR
	local rows: { [string]: Row } = m.rows
	for act in rows do
		assert(Hand.ACT[act] ~= nil, "HandServer: Eat.HAND's " .. act .. " is not a Hand.ACT")
	end

	local function remote(name: string): Inst
		local r = remotes:FindFirstChild(name)
		if r == nil then
			r = Instance.new(Hand.REMOTE_CLASS[name])
			r.Name = name
			r.Parent = remotes
		end
		return r
	end
	local handRemote, result = remote(Hand.REMOTE.Hand), remote(Hand.REMOTE.HandResult)
	local aimRemote, tabletRemote = remote(Hand.REMOTE.HandAim), remote(Hand.REMOTE.Tablet)
	-- one per act per player at most every H.Gaps[act]; an act reaches it only once it is a row (or the Tablet), so no
	-- client string is ever warned of as an unknown act
	local Limiter: LimiterT, SayOnce: SayOnceT = m.Limiter, m.SayOnce
	local limiter = Limiter.new(H.Gaps, SayOnce.new(warn))

	-- ------------------------------------------------------------ access (C8; B4's Tables API, or stand-ins)
	local warned: { [string]: boolean } = {}
	local function once(what: string)
		if warned[what] ~= true then
			warned[what] = true
			warn("HandServer: Tables." .. what .. " is not there yet (B4's C8); using the seated stand-in")
		end
	end
	local function access(player: Inst, char: Inst, key: string): (boolean, string?)
		local seatedHere = m.seatKey(char) == key
		local class, member, reach
		local classOf: any, isMember: any, inReach: any = Tables.classOf, Tables.isMember, Tables.inReach
		if classOf ~= nil then
			class = callOptional(classOf, key)
		else
			once("classOf")
			class = Spots.CLASS.Assigned
		end
		if isMember ~= nil then
			member = callOptional(isMember, player, key)
		else
			once("isMember")
			member = Setting.assigned(player, key) or seatedHere
		end
		if inReach ~= nil then
			reach = callOptional(inReach, char, key)
		else
			once("inReach")
			reach = seatedHere
		end
		return HandRules.access(class, member, seatedHere, reach)
	end
	-- a Pick's access: HandRules.mayPick over the item's table key (its group), the table's class and Tables.isMember
	-- (the stand-ins as access's); EatHand.handPick then holds it to Kit.Food.Eat.Reach
	local function pickAccess(player: Inst, char: Inst, key: string): (boolean, string?)
		local classOf: any, isMember: any = Tables.classOf, Tables.isMember
		local class = Spots.CLASS.Assigned
		if classOf ~= nil then
			class = callOptional(classOf, key)
		else
			once("classOf")
		end
		local member
		if isMember ~= nil then
			member = callOptional(isMember, player, key)
		else
			once("isMember")
			member = Setting.assigned(player, key) or m.seatKey(char) == key
		end
		return HandRules.mayPick(key, class, member == true)
	end

	-- on foot (seated nowhere): a Place or a PourBegin at a table you may use (HandRules.mayUse: Open, or your group's),
	-- a Place's spot within Kit.Food.Eat.Reach of the root; seated, access as ever
	local STANDING_ACTS =
		table.freeze({ [Hand.ACT.Place] = true, [Hand.ACT.PourBegin] = true } :: { [string]: boolean })
	local function standAccess(player: Inst, char: Inst, act: string, key: string, args: { any }): (boolean, string?)
		local classOf: any, isMember: any = Tables.classOf, Tables.isMember
		local class = Spots.CLASS.Assigned
		if classOf ~= nil then
			class = callOptional(classOf, key)
		else
			once("classOf")
		end
		local member
		if isMember ~= nil then
			member = callOptional(isMember, player, key)
		else
			once("isMember")
			member = Setting.assigned(player, key)
		end
		local ok, why = HandRules.mayUse(class, member == true)
		if not ok or act ~= Hand.ACT.Place then
			return ok, why
		end
		local spot = TableItems.spotsOf(key)[args[2]]
		local root = char.PrimaryPart
		local d = if spot ~= nil and root ~= nil then (spot.pivot.Position - root.Position).Magnitude else nil
		if not HandRules.reaches(d, E.Reach) then
			return false, R.Reach
		end
		return true, nil
	end

	-- a table act's access: a Pick's, an on-foot Place or PourBegin's, else the seated access
	local function mayAct(player: Inst, char: Inst, act: string, key: string, args: { any }): (boolean, string?)
		if Tables.classOf(key) == Spots.CLASS.Open then
			-- Entry remotes use the TABLE key. Spot remotes already name the physical surface.
			local target = if act == Hand.ACT.Pick
				then TableItems.find(key, args[2])
				elseif act == Hand.ACT.Wrap or act == Hand.ACT.PourBegin then args[1]
				else nil
			local id = if target ~= nil and target:IsA("Configuration") then Tables.entrySurface(key, target) else key
			if id == nil or not Tables.inReach(char, id) then
				return false, R.Reach
			end
			key = id
		end
		if act == Hand.ACT.Pick then
			return pickAccess(player, char, key)
		elseif STANDING_ACTS[act] == true and m.seatKey(char) == nil then
			return standAccess(player, char, act, key, args)
		end
		return access(player, char, key)
	end

	-- ------------------------------------------------------------ decoding a row's arguments
	local function rootOf(char: Inst?): Inst?
		return if char ~= nil then char.PrimaryPart else nil
	end
	local function near(char: Inst, other: Inst): boolean
		local a, b = rootOf(char), rootOf(other)
		return a ~= nil and b ~= nil and (a.Position - b.Position).Magnitude <= E.Reach
	end
	local name = validName
	-- a diner's character by its name, within reach: a player's, else a model of that name beside the player
	local function dinerNamed(char: Inst, who: string): Inst?
		local p = Players:FindFirstChild(who)
		local c = if p ~= nil and p:IsA("Player") then p.Character else nil
		return if c ~= nil and near(char, c) then c else nil
	end
	-- a pour target: a diner's held glass by the diner's name (the key their seat's), else an entry at its table
	local function pourTarget(char: Inst, v: any, id: any): (Inst?, string?)
		if not name(v) or not name(id) then
			return nil, nil
		elseif v == Hand.TARGET.Held then
			local diner = dinerNamed(char, id)
			return diner, if diner ~= nil then m.seatKey(diner) else nil
		end
		return TableItems.find(v, id), v
	end

	-- a mix into a diner's held glass: the diner's own, or a tablemate's (seated at the same key)
	local function mayMixHeld(char: Inst, diner: Inst): (boolean, string?)
		return HandRules.mayMixHeld(char == diner, m.seatKey(char), m.seatKey(diner))
	end

	-- decodes values by shapes: the decoded arguments, the table key the act is at (or nil), and nil, or a refused
	-- value's Hand.REASON
	local function decode(char: Inst, shapes: { string }, values: { any }): ({ any }, string?, string?)
		local out, key, i = {}, nil, 1
		for n, shape in shapes do
			local v = values[i]
			i += 1
			if shape == ARG.Key or shape == ARG.Name then
				if not name(v) then
					return out, key, R.Gone
				end
				key = if shape == ARG.Key then v else key
			elseif shape == ARG.OptName then
				if v ~= nil and not name(v) then
					return out, key, R.Gone
				end
			elseif shape == ARG.Number then
				if not finite(v) then
					return out, key, R.Gone
				end
			elseif shape == ARG.OptVector then
				if v ~= nil and not (isType(v, "Vector3") and finite(v.X) and finite(v.Y) and finite(v.Z)) then
					return out, key, R.Gone
				end
			elseif shape == ARG.Target then
				local id = values[i]
				i += 1
				if not name(v) or not name(id) then
					return out, key, R.Gone
				end
				v, key = pourTarget(char, v, id)
			elseif shape == ARG.Entry then
				local id = values[i]
				i += 1
				local entry, why = HandServer.entryArg(v, id, Hand, TableItems.find)
				if entry == nil then
					return out, key, why
				end
				key, v = v, entry
			elseif shape == ARG.Diner then
				if not isType(v, "Instance") or not v:IsA("Model") or v:FindFirstChildOfClass(RIG.Humanoid) == nil then
					return out, key, R.Gone
				end
				if not near(char, v) then
					return out, key, R.Gone
				end
				key = m.seatKey(v)
			end
			out[n] = v
		end
		return out, key, nil
	end

	-- ------------------------------------------------------------ Remotes.Hand
	local notice: FoodNotice.Notice? = m.notice
	local function answer(player: Inst, seq: number, ok: boolean, why: string?)
		result:FireClient(player, seq, ok, why)
		local told = if not ok and why ~= nil then FoodNotice.forHand(why) else nil
		if told == nil then
			return
		end
		if notice == nil then
			if warned[told] ~= true then
				warned[told] = true
				warn("HandServer: no notice wired: the " .. told .. " toast is not shown")
			end
			return
		end
		notice.tell(player, told)
	end
	local function onHand(player: Inst, seq: any, act: any, ...: any)
		if type(seq) ~= "number" or seq ~= math.floor(seq) or not finite(seq) then
			return
		end
		local char = player.Character
		local row = if type(act) == "string" then rows[act] else nil
		if char == nil or row == nil then
			answer(player, seq, false, R.Gone)
			return
		end
		if not limiter.allow(player, act, os.clock()) then
			answer(player, seq, false, R.Rate)
			return
		end
		local args, key, refused = decode(char, row.args, { ... })
		if refused ~= nil then
			answer(player, seq, false, refused)
			return
		end
		if HandRules.TABLE_ACTS[act] == true then
			if key == nil then
				answer(player, seq, false, R.Reach)
				return
			end
			local allowed, why = mayAct(player, char, act, key, args)
			if not allowed then
				answer(player, seq, false, why)
				return
			end
		end
		local call = api[row.call]
		if call == nil then
			if warned[row.call] ~= true then
				warned[row.call] = true
				warn("HandServer: no Eat api " .. row.call .. " for the act " .. act .. " yet")
			end
			answer(player, seq, false, R.Gone)
			return
		end
		local ran, done, why = pcall(call, char, table.unpack(args, 1, #row.args))
		if not ran then
			warn("HandServer: " .. act .. " by " .. player.Name .. ": " .. tostring(done))
			answer(player, seq, false, R.Gone)
			return
		end
		answer(player, seq, done == true, if done == true then nil else why)
	end
	handRemote.OnServerEvent:Connect(onHand)

	-- ------------------------------------------------------------ Remotes.HandAim
	local lastAim: { [Inst]: number } = {}
	setmetatable(lastAim, WEAK) -- weak-keyed, so a gone player drops out
	local aimGap = 1 / H.SendRate
	aimRemote.OnServerEvent:Connect(function(player: Inst, target: any, lean: any)
		local char = player.Character
		local root = rootOf(char)
		if root == nil or char:GetAttribute(ATTR.HandOn) ~= true or not finite(lean) then
			return
		end
		if not (isType(target, "Vector3") and finite(target.X) and finite(target.Y) and finite(target.Z)) then
			return
		end
		local t = os.clock()
		if t - (lastAim[player] or -math.huge) < aimGap or (target - root.Position).Magnitude > H.ArmReach then
			return
		end
		lastAim[player] = t
		local at = workspace:GetServerTimeNow()
		for _, other in Players:GetPlayers() do
			local r = if other ~= player then rootOf(other.Character) else nil
			if r ~= nil and (r.Position - root.Position).Magnitude <= H.ShowRadius then
				aimRemote:FireClient(other, char, target, lean, at)
			end
		end
	end)

	-- ------------------------------------------------------------ Remotes.Tablet
	local tabletFns: { (player: Inst, key: string) -> () } = {}
	tabletRemote.OnServerEvent:Connect(function(player: Inst, key: any)
		if not name(key) or not limiter.allow(player, Hand.REMOTE.Tablet, os.clock()) then
			return
		end
		if #tabletFns == 0 and warned.tablet ~= true then
			warned.tablet = true
			warn("HandServer: a Tablet request came before anything handles it (B4's onTablet)")
		end
		for _, fn in tabletFns do
			task.spawn(fn, player, key)
		end
	end)

	-- ------------------------------------------------------------ HandOn and HandKey
	-- on foot: whether the hand holds something of its own (HandRules.holdsFood: a hand item, not a photocard)
	local function holding(char: Inst): boolean
		local kind = char:GetAttribute(ATTR.HeldKind)
		return HandRules.holdsFood(if type(kind) == "string" then kind else nil)
	end
	local D = Kit.Food.Detail.Attr
	local presenceCfg: HandPresence.Cfg = {
		WorkspaceFolder = E.WorkspaceFolder,
		Roots = { E.TablesFolder, Kit.Food.Table.SettingsFolder },
		SpotsFolder = H.SpotsFolder,
		PivotAttr = D.Pivot,
		HeldAttr = D.Held,
		Reach = E.Reach,
	}
	local presenceRules: HandPresence.Rules = { HandRules = HandRules, Spots = Spots }
	-- the items on foot within reach that you may pick (HandPresence.count; one is enough), none while holding
	local function itemsInReach(player: Inst, char: Inst, held: boolean): number
		local root = rootOf(char)
		if held or root == nil then
			return 0
		end
		local function mayPick(key: string): boolean
			return (pickAccess(player, char, key))
		end
		local reach = HandRules.standingReach(char:GetAttribute(ATTR.HandOn) == true, E.Reach, H.StandOffMargin)
		return HandPresence.count(root.Position, mayPick, 1, presenceCfg, presenceRules, reach)
	end
	local function presence(player: Inst, char: Inst)
		local seated = m.seatKey(char)
		if seated ~= nil and Tables.classOf(seated) == Spots.CLASS.Open then
			local humanoid = char:FindFirstChildOfClass(RIG.Humanoid)
			local d = if humanoid ~= nil and humanoid.SeatPart ~= nil
				then Tables.destinationFor(seated, humanoid.SeatPart)
				else nil
			if d ~= nil then
				seated = d.surface
			end
		end
		local held = seated == nil and holding(char)
		local n = if seated == nil then itemsInReach(player, char, held) else 0
		local on, key = HandRules.presence(seated, n, held)
		if char:GetAttribute(ATTR.HandKey) ~= key then
			char:SetAttribute(ATTR.HandKey, key)
		end
		if char:GetAttribute(ATTR.HandOn) ~= on then
			char:SetAttribute(ATTR.HandOn, on)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Inst)
		limiter.forget(player)
	end)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local char = player.Character
				if char ~= nil then
					local ok: boolean, err: unknown = pcall(presence, player, char)
					if not ok then
						warn("HandServer: HandOn for " .. player.Name .. ": " .. tostring(err))
					end
				end
			end
			task.wait(H.PresenceTick)
		end
	end)

	return {
		onTablet = function(fn: (player: Inst, key: string) -> ())
			table.insert(tabletFns, fn)
		end,
		mayAct = mayAct,
		target = pourTarget,
		mayMixHeld = mayMixHeld,
	}
end

return table.freeze(HandServer)
