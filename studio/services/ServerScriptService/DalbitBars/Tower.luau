-- The CHAMPAGNE TOWER's life (phase 6b2, decisions 34, 73; Kit.Bars.Tower): delivered, it stands at its booth
-- with a POUR prompt for the guest who ordered it; the pour hands a coupe to everyone seated there and to the orderer
-- and starts their group toast (builder2's Toast.start, kind Kind); it goes once its seats have stood empty for Clear
-- seconds, or when another comes to the same booth. The logic runs on a world of functions, so the offline tests
-- drive it with stand-ins; Bars.server gives it the game's.
--
--   Tower.new(cfg, world) -> runner          cfg: Kit.Bars.Tower
--     world { now(), boothOf(seat) -> { id, at, seats } (the booth a seat is in: its id, where the tower stands, its
--             Seats), keyOf(seat) -> the seat's table key (Tables.ofSeat), build(at) -> tower, prompt(tower, owner,
--             onPress(player)), remove(tower), occupant(seat) -> character?, characterOf(player) -> character?,
--             give(character) -> boolean (a coupe into the hand), poured(tower, n) (n coupes off it, the prompt gone),
--             toast(origin, members, opts) -> handle? }
--   runner.deliver(seat, owner) -> id?       the tower at seat's booth for owner (a Player); nil where seat has none. While a
--                                            host is set (runner.host) a VIP booth's tower (booth.vip) is not stacked yet but
--                                            waits in runner.pending for the host, up to the wait given to runner.host
--   runner.pour(id, player, byHost?) -> boolean, why? the pour, only by the tower's owner (or, byHost, by the VIP host
--                                            for the owner) and once: the members (each seated occupant, then the
--                                            owner's character, each once) given a coupe; the toast started with those
--                                            who took one, from the owner's character
--   runner.host(wait?)                       a VIP host is on shift (wait seconds, a number) or not (nil: whatever waits is
--                                            stacked at once and later towers are stacked on delivery)
--   runner.open() -> { { id, at, stacked } } the VIP booths' towers a host may stack and pour: each pending order (not
--                                            stacked) and each stacked tower not yet poured; at is booth.at
--   runner.stack(id) -> boolean              the pending order's tower stacked (the steps deliver runs); false when none waits
--   runner.sweep()                           towers whose seats have all stood empty for cfg.Clear seconds go; a pending
--                                            order past the host's wait, or with no host, is stacked
--   runner.towers                            id -> { id, tower, owner, seats, key, poured, empty, vip, at }
--   runner.pending                           id -> { id, seat, owner, booth, since }
--   Tower.WHY                                the reasons pour returns
--   Tower.attach(runner), Tower.attached()   the place's runner (Bars.server sets it) for the VIP host's jobs to find
local Tower = {}

Tower.WHY = table.freeze({ NoTower = "noTower", Poured = "poured", NotOwner = "notOwner", Nobody = "nobody" })
local WHY = Tower.WHY

local slot: { runner: any } = { runner = nil }

function Tower.attach(runner: any)
	slot.runner = runner
end

function Tower.attached(): any
	return slot.runner
end

function Tower.new(cfg, world)
	local runner = { towers = {}, pending = {} }
	local hostWait: number? = nil

	local function drop(id: string)
		local rec = runner.towers[id]
		runner.towers[id] = nil
		runner.pending[id] = nil
		if rec then
			world.remove(rec.tower)
		end
	end

	-- the tower stood at the booth for its owner, its POUR prompt the owner's
	local function stand(booth, seat, owner): string?
		local tower = world.build(booth.at)
		if not tower then
			return nil
		end
		local rec = {
			id = booth.id,
			tower = tower,
			owner = owner,
			seats = booth.seats,
			key = world.keyOf(seat),
			poured = false,
			empty = nil,
			vip = booth.vip == true,
			at = booth.at,
		}
		runner.towers[booth.id] = rec
		world.prompt(tower, owner, function(player)
			runner.pour(booth.id, player)
		end)
		return booth.id
	end

	function runner.deliver(seat: any, owner: any): string?
		local booth = seat and world.boothOf(seat)
		if not booth then
			return nil
		end
		drop(booth.id)
		if booth.vip == true and hostWait ~= nil then
			runner.pending[booth.id] = { id = booth.id, seat = seat, owner = owner, booth = booth, since = world.now() }
			return booth.id
		end
		return stand(booth, seat, owner)
	end

	function runner.stack(id: string): boolean
		local order = runner.pending[id]
		if order == nil then
			return false
		end
		runner.pending[id] = nil
		return stand(order.booth, order.seat, order.owner) ~= nil
	end

	function runner.host(wait: number?)
		hostWait = wait
		if wait == nil then
			for id in table.clone(runner.pending) do
				runner.stack(id)
			end
		end
	end

	function runner.open(): { { id: string, at: any, stacked: boolean } }
		local out = {}
		for id, order in runner.pending do
			table.insert(out, { id = id, at = order.booth.at, stacked = false })
		end
		for id, rec in runner.towers do
			if rec.vip and not rec.poured then
				table.insert(out, { id = id, at = rec.at, stacked = true })
			end
		end
		return out
	end

	function runner.pour(id: string, player: any, byHost: boolean?): (boolean, string?)
		local rec = runner.towers[id]
		if not rec then
			return false, WHY.NoTower
		end
		if rec.poured then
			return false, WHY.Poured
		end
		if player ~= rec.owner and not (byHost == true and rec.vip) then
			return false, WHY.NotOwner
		end
		player = rec.owner
		local members: { any } = {}
		local seen: { [any]: boolean } = {}
		local function offer(character)
			if character and not seen[character] then
				seen[character] = true
				if world.give(character) then
					table.insert(members, character)
				end
			end
		end
		for _, seat in rec.seats do
			offer(world.occupant(seat))
		end
		local origin = world.characterOf(player)
		offer(origin)
		if #members == 0 then
			return false, WHY.Nobody
		end
		rec.poured = true
		world.poured(rec.tower, #members)
		world.toast(origin or members[1], members, { key = rec.key, kind = cfg.Kind })
		return true
	end

	function runner.sweep()
		local now = world.now()
		for id, order in table.clone(runner.pending) do
			if hostWait == nil or now - order.since >= hostWait then
				runner.stack(id)
			end
		end
		local gone = {}
		for id, rec in runner.towers do
			local any = false
			for _, seat in rec.seats do
				any = any or world.occupant(seat) ~= nil
			end
			if any then
				rec.empty = nil
			elseif rec.empty == nil then
				rec.empty = now
			elseif now - rec.empty >= cfg.Clear then
				table.insert(gone, id)
			end
		end
		for _, id in gone do
			drop(id)
		end
	end

	return runner
end

return Tower
