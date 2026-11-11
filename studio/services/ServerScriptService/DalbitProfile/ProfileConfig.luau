--!strict
-- ProfileConfig: what the profile server publishes under ReplicatedStorage.DalbitProfile (Kit.Profile.Client) before
-- any player joins: the Configuration (every Client value as an attribute, a list joined with commas, then the
-- catalogue, the stats and the star roster as JSON attributes) and the three remotes (Request, State, Toast), each made
-- fresh so a restarted script never leaves a stale one.
--
--   ProfileConfig.publish(d) -> Remotes   d: { folder, Client (Kit.Profile.Client), Kit, Catalogue, stars, encode }
--       `encode` is HttpService's JSONEncode as a function, so no service is held here. The catalogue JSON's items carry
--       { id, name, slot, price, earned, sale }: `sale` is Catalogue.Sale's word for an item sold for Robux or held by a
--       pass (nil for the others), so the MOON panel can tell an item MOON can't buy from one it can.
-- Remotes: { request, state, toast }, the RemoteEvents. Types: Deps, Remotes.
-- Owner: the profile server. Values: Kit.Profile.Client (Config, Request, State, Toast, CatalogueAttribute,
-- StatsAttribute, StarsAttribute), Kit.Profile.StatGroups and Stats. Offline test: none (Instances only).
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileConfig. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileConfig.luau.
local ProfileConfig = {}

export type Deps = {
	folder: Instance,
	Client: any,
	Kit: any,
	Catalogue: any,
	stars: { [string]: any }?,
	encode: (value: any) -> string,
}
export type Remotes = { request: RemoteEvent, state: RemoteEvent, toast: RemoteEvent }

local function fresh(folder: Instance, className: string, name: string): Instance
	local old = folder:FindFirstChild(name)
	if old ~= nil then
		old:Destroy()
	end
	local x = Instance.new(className)
	x.Name = name
	return x
end

local function publishConfig(d: Deps)
	local C, Catalogue = d.Client, d.Catalogue
	local config = fresh(d.folder, "Configuration", C.Config)
	-- every Client value, a list joined with commas (as the settings publish theirs)
	for name, v in C do
		config:SetAttribute(name, if type(v) == "table" then table.concat(v, ",") else v)
	end
	local items = {}
	for _, item in Catalogue.List do
		table.insert(items, {
			id = item.id,
			name = item.name,
			slot = item.slot,
			price = item.price,
			earned = item.earn ~= nil,
			sale = item.sale,
		})
	end
	local played = {}
	for _, slot in Catalogue.Slots do
		if Catalogue.Played[slot] then
			table.insert(played, slot)
		end
	end
	config:SetAttribute(
		C.CatalogueAttribute,
		d.encode({ slots = Catalogue.Slots, title = Catalogue.Title, played = played, items = items })
	)
	config:SetAttribute(C.StatsAttribute, d.encode({ groups = d.Kit.Profile.StatGroups, stats = d.Kit.Profile.Stats }))
	local roster = {}
	local stars = d.stars
	if stars ~= nil then
		for id, star in stars do
			table.insert(roster, { id = id, name = star.name, group = star.group })
		end
	end
	table.sort(roster, function(a, b)
		return a.id < b.id
	end)
	config:SetAttribute(C.StarsAttribute, d.encode(roster))
	config.Parent = d.folder
end

function ProfileConfig.publish(d: Deps): Remotes
	publishConfig(d)
	local request = fresh(d.folder, "RemoteEvent", d.Client.Request) :: RemoteEvent
	request.Parent = d.folder
	local state = fresh(d.folder, "RemoteEvent", d.Client.State) :: RemoteEvent
	state.Parent = d.folder
	local toast = fresh(d.folder, "RemoteEvent", d.Client.Toast) :: RemoteEvent
	toast.Parent = d.folder
	return { request = request, state = state, toast = toast }
end

return table.freeze(ProfileConfig)
