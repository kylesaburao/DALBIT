-- The DALBIT CHAMPAGNE TOWER's life (phase 6b2, decisions 34, 73; Kit.Bars.Tower): delivered, it stands at its booth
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
--   runner.deliver(seat, owner) -> id?       the tower at seat's booth for owner (a Player); nil where seat has none
--   runner.pour(id, player) -> boolean, why? the pour, only by the tower's owner and once: the members (each seated
--                                            occupant, then the owner's character, each once) given a coupe; the toast
--                                            started with those who took one, from the owner's character
--   runner.sweep()                           towers whose seats have all stood empty for cfg.Clear seconds go
--   runner.towers                            id -> { id, tower, owner, seats, key, poured, empty }
local Tower = {}

function Tower.new(cfg, world)
	local runner = { towers = {} }

	local function drop(id)
		local rec = runner.towers[id]
		runner.towers[id] = nil
		if rec then
			world.remove(rec.tower)
		end
	end

	function runner.deliver(seat, owner): string?
		local booth = seat and world.boothOf(seat)
		if not booth then
			return nil
		end
		drop(booth.id)
		local tower = world.build(booth.at)
		if not tower then
			return nil
		end
		local rec = { id = booth.id, tower = tower, owner = owner, seats = booth.seats, key = world.keyOf(seat),
			poured = false, empty = nil }
		runner.towers[booth.id] = rec
		world.prompt(tower, owner, function(player)
			runner.pour(booth.id, player)
		end)
		return booth.id
	end

	function runner.pour(id, player): (boolean, string?)
		local rec = runner.towers[id]
		if not rec then
			return false, "noTower"
		end
		if rec.poured then
			return false, "poured"
		end
		if player ~= rec.owner then
			return false, "notOwner"
		end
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
			return false, "nobody"
		end
		rec.poured = true
		world.poured(rec.tower, #members)
		world.toast(origin or members[1], members, { key = rec.key, kind = cfg.Kind })
		return true
	end

	function runner.sweep()
		local now = world.now()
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
