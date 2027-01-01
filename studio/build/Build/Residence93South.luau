--!strict
-- Edit construction in upper GUST metres, before the enclosing Build.onFrame.
-- The architecture owns the doors, screens, floor finishes and service walls.
local Kit = require("./ResidenceNative").Kit
local R = require("./Residence93")
local Bar = require("./Residence93SouthBar")
local Listening = require("./Residence93SouthListening")
local West = require("./Residence93SouthWest")
local Salon = require("./Residence93SouthSalon")

local function build(parent: Instance)
	local function room(name: string, fit: (Instance) -> ())
		local m, flush = Kit.chunk(name)
		fit(m)
		flush(parent)
	end
	room(R.Room.Bar, Bar.build)
	room(R.Room.Listening, Listening.build)
	room(R.Room.Cinema, West.cinema)
	room(R.Room.Karaoke, West.karaoke)
	room(R.Room.Records, West.records)
	room(R.Room.WC3, West.powder)
	room(R.Room.Piano, Salon.piano)
	room(R.Room.Wagashi, Salon.sweets)
	room(R.Room.Alcove, function(m: Instance)
		Salon.windows(m)
		Salon.alcove(m)
	end)
end

return table.freeze({ build = build })
