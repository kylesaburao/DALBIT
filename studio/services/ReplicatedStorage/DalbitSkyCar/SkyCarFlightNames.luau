--!strict
-- The player-flown sky car's flight names (brief 69): every name the flight's modules share, so none writes one as a
-- literal. Pure Luau, no Roblox API. The car's own names (its parts, Piloted) are SkyCarNames'.
--   SkyCarFlightNames.Attr.<a>    the attributes SkyCarLimits sets once at server start on the cars' folder
--                                 (Workspace[Kit.SkyCar.Names.CarFolder]) and the pilot's client reads:
--                                   Ceiling     the world height the car climbs to at most (item 28)
--                                   EdgeMinX, EdgeMaxX, EdgeMinZ, EdgeMaxZ   the built city's edge in world X and Z
--                                   Street      the street's world height (a rooftop landing stands RoofAbove over it)
--                                   Cruise      the player's cruise, studs/s (items 12 and 70: Kit CruiseShare times SkyCarFlight.cruise's fleet speed)
--   SkyCarFlightNames.Action.<a>  the ContextActionService actions the pilot's input binds
--   SkyCarFlightNames.Drive.<d>   the drive's instances on the car's Root, made on the pilot's client
--   SkyCarFlightNames.Button.<b>  the touch HUD's held buttons (SkyCarPilotState.press)
--   SkyCarFlightNames.Roblox.<r>  the instances the pilot's modules find by name: the pilot's Humanoid (SkyCarPilotInput)
--                                 and the street's cars (the district root's Traffic model, Traffic.build's)
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarFlightNames. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlightNames.luau.

export type Button = "Up" | "Down" | "Boost"

local SkyCarFlightNames = table.freeze({
	Attr = table.freeze({
		Ceiling = "FlightCeiling",
		EdgeMinX = "FlightEdgeMinX",
		EdgeMaxX = "FlightEdgeMaxX",
		EdgeMinZ = "FlightEdgeMinZ",
		EdgeMaxZ = "FlightEdgeMaxZ",
		Street = "FlightStreet",
		Cruise = "FlightCruise",
	}),
	Action = table.freeze({
		Up = "SkyCarPilotUp",
		Down = "SkyCarPilotDown",
		Boost = "SkyCarPilotBoost",
		Lock = "SkyCarPilotLock",
		Exit = "SkyCarPilotExit",
		Forward = "SkyCarPilotForward",
		Back = "SkyCarPilotBack",
		Left = "SkyCarPilotLeft",
		Right = "SkyCarPilotRight",
		Stick = "SkyCarPilotStick",
	}),
	Drive = table.freeze({
		Attachment = "PilotDrive",
		Velocity = "PilotVelocity",
		Align = "PilotAlign",
	}),
	Roblox = table.freeze({
		Humanoid = "Humanoid",
		Traffic = "Traffic",
	}),
	Button = table.freeze({
		Up = "Up" :: Button,
		Down = "Down" :: Button,
		Boost = "Boost" :: Button,
	}),
})

return SkyCarFlightNames
