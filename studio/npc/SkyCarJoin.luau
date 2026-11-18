--!strict
-- Every house NPC body in the sky cars' Characters collision group (brief 69 item 73), through the group's owner,
-- ServerScriptService.DalbitSkyCar.SkyCarBodies.join, once per body at its birth (LifeBodies.makeBody). Pure: the lookup
-- of join, the warning and the body's end are passed in, so no Roblox API is read here, and a place without the sky car
-- still spawns its NPCs.
--
--   SkyCarJoin.Name.Folder, .Module        -- where join lives: the folder in ServerScriptService and its module
--   SkyCarJoin.new(find, say) -> Joiner    -- find() gives join, or nil while the sky car is missing; say(text) warns
--   Joiner.attach(model, onEnd)            -- puts model's parts in the group (join's connection catches parts added
--                                          -- later) and has onEnd's callback disconnect that connection; onEnd(cb)
--                                          -- must run cb once when the body ends (its model destroyed). A miss warns
--                                          -- once (the next body looks again) and the body is left as it is
-- Mirror of studio/npc/SkyCarJoin.luau in the project folder.

export type Connection = { Disconnect: (Connection) -> () }
export type Join = (model: any) -> Connection
export type Joiner = {
	attach: (model: any, onEnd: (cb: () -> ()) -> ()) -> (),
}

local SkyCarJoin = {}

SkyCarJoin.Name = table.freeze({ Folder = "DalbitSkyCar", Module = "SkyCarBodies" })

local MISSING = string.format(
	"SkyCarJoin: no %s.%s; NPC bodies stay in the default collision group",
	SkyCarJoin.Name.Folder,
	SkyCarJoin.Name.Module
)

function SkyCarJoin.new(find: () -> Join?, say: (text: string) -> ()): Joiner
	local join: Join? = nil
	local warned = false
	local function attach(model: any, onEnd: (cb: () -> ()) -> ())
		if join == nil then
			join = find()
		end
		local current = join
		if current == nil then
			if not warned then
				warned = true
				say(MISSING)
			end
			return
		end
		local connection = current(model)
		onEnd(function()
			connection:Disconnect()
		end)
	end
	return { attach = attach }
end

return SkyCarJoin
