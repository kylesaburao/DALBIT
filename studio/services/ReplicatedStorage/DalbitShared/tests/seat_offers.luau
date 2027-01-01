--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/seat_offers.luau studio/npc/client/SeatClient.client.luau
-- Drive both acquisition tags and server eligibility through the real input
-- binding. Simulate replication by firing the relevant property signal.
local clientSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Offers = require("../SeatOffers")
local Scope = require("../Scope")
local N = require("../Residence93Names")
local tag, apartment, choice = "ordinary", N.Tag.Offer, N.Tag.Choice

local function signal()
	local listeners: { [(any) -> ()]: boolean } = {}
	return {
		Connect = function(_, fn: (any) -> ())
			listeners[fn] = true
			return {
				Disconnect = function()
					listeners[fn] = nil
				end,
			}
		end,
		fire = function(value: any?)
			for fn in listeners do
				fn(value)
			end
		end,
		idle = function()
			return next(listeners) == nil
		end,
	}
end
local function prompt(): any
	local attrs: { [string]: boolean } = {}
	local changed = signal()
	local p = {
		Enabled = true,
		ClickablePrompt = true,
		changed = changed,
		IsA = function(_, class: string)
			return class == "ProximityPrompt"
		end,
		GetPropertyChangedSignal = function(_, key: string)
			assert(key == "Enabled", "observe server eligibility")
			return changed
		end,
		GetAttribute = function(_, key: string)
			return attrs[key]
		end,
		SetAttribute = function(_, key: string, value: boolean)
			attrs[key] = value
		end,
	}
	return p
end
local ordinary, rest, menu, sitUp = prompt(), prompt(), prompt(), prompt()
Offers.publish(ordinary, true)
Offers.publish(rest, true)
local list = { [tag] = { ordinary }, [apartment] = { rest }, [choice] = { sitUp }, menu = { menu } }
local added = { [tag] = signal(), [apartment] = signal() }
local removed = { [tag] = signal(), [apartment] = signal() }
local collection: any = {
	GetTagged = function(_, name: string)
		return list[name]
	end,
	GetInstanceAddedSignal = function(_, name: string)
		return added[name]
	end,
	GetInstanceRemovedSignal = function(_, name: string)
		return removed[name]
	end,
}
local changed: { [string]: typeof(signal()) } =
	{ TouchEnabled = signal(), KeyboardEnabled = signal(), MouseEnabled = signal(), VREnabled = signal() }
local input: any = {
	TouchEnabled = false,
	KeyboardEnabled = true,
	MouseEnabled = true,
	VREnabled = false,
	GetPropertyChangedSignal = function(_, name: string)
		return changed[name]
	end,
}
local function set(name: string, value: boolean)
	input[name] = value
	changed[name].fire()
end
local function walk(p: any)
	assert(not p.Enabled and not p.ClickablePrompt, "keyboard, gamepad and click acquisition disabled")
	assert(
		menu.Enabled and menu.ClickablePrompt and sitUp.Enabled and sitUp.ClickablePrompt,
		"preserve unrelated controls"
	)
end
local function touch(p: any, available: boolean)
	assert(p.Enabled == available and p.ClickablePrompt and p.changed.idle(), "restore the current offer")
end
local owner = Scope.new()
Offers.bind(owner, { tag, apartment }, collection, input, input)
walk(ordinary)
walk(rest)
set("TouchEnabled", true)
walk(rest) -- touchscreen laptop
Offers.publish(ordinary, false)
Offers.publish(ordinary, true)
ordinary.changed.fire()
walk(ordinary)
Offers.publish(rest, false) -- taken while hidden
local streamed = prompt()
Offers.publish(streamed, true)
table.insert(list[apartment], streamed)
added[apartment].fire(streamed)
walk(streamed)
table.remove(list[apartment])
removed[apartment].fire(streamed)
touch(streamed, true)
set("MouseEnabled", false) -- phone/tablet with just a keyboard
touch(ordinary, true)
touch(rest, false)
set("KeyboardEnabled", false)
Offers.publish(rest, true)
touch(rest, true)
set("VREnabled", true)
walk(rest)
set("VREnabled", false)
touch(rest, true)
set("MouseEnabled", true)
touch(ordinary, true)
set("TouchEnabled", false) -- gamepad / mouse without touch
walk(ordinary)
owner:clean()
touch(ordinary, true)
touch(rest, true)
for _, event in changed do
	assert(event.idle(), "capability listener leak")
end
for _, name in { tag, apartment } do
	assert(added[name].idle() and removed[name].idle(), "tag listener leak")
end

-- Tear down the actual SeatClient while seated. A child Scope is not
-- itself a disposable item, so this catches an uncollected SeatPart watch.
local seatChanged, stop = signal(), signal()
local human: any = {
	SeatPart = {},
	GetPropertyChangedSignal = function()
		return seatChanged
	end,
}
local body = {
	WaitForChild = function()
		return human
	end,
}
local player = { Character = body, CharacterAdded = signal(), CharacterRemoving = signal() }
local services = {
	Players = { LocalPlayer = player },
	CollectionService = collection,
	UserInputService = input,
	VRService = input,
	ReplicatedStorage = {
		DalbitShared = {
			Scope = "Scope",
			SeatOffers = "SeatOffers",
			Kit = "Kit",
			Residence93Names = "Residence93Names",
		},
	},
}
local init = [[
local services = require("./Services")
local script = {Destroying = require("./Stopping")}
local game = {GetService = function(_, key) return services[key] end}
]]
local reach = 9
ordinary.MaxActivationDistance = reach
Mock.load(init .. clientSrc, "SeatClient", {
	Services = services,
	Stopping = stop,
	Scope = Scope,
	SeatOffers = Offers,
	Kit = { Seats = { Name = tag } },
	Residence93Names = N,
	PartyNames = require("../../../../npc/client/PartyNames"),
})
walk(ordinary)
assert(ordinary.MaxActivationDistance == 0 and not seatChanged.idle(), "hide the next seat while seated")
set("TouchEnabled", true)
touch(ordinary, true)
assert(ordinary.MaxActivationDistance == 0, "hotplug does not reveal neighbours while seated")
human.SeatPart = nil
seatChanged.fire()
assert(ordinary.MaxActivationDistance == reach, "standing restores reach")
human.SeatPart = {}
seatChanged.fire()
stop.fire()
assert(
	seatChanged.idle() and player.CharacterAdded.idle() and player.CharacterRemoving.idle(),
	"all body watches released"
)
assert(ordinary.MaxActivationDistance == reach and stop.idle(), "release hidden offers and shutdown listener")
print(
	"SeatOffers: both tags, device and server changes, streaming, unrelated actions, seated reach and teardown passed"
)
