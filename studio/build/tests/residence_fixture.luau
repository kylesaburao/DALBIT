--!strict
-- Offline kit and upper-grid constructors shared by the residence tests.
-- Run via the bundle command in residence.luau. Each test gets a fresh Kit.
local Mock = require("../../context/tests/seoul_mock")
local Frame = require("../BuildingFrame")
local Tower = require("../Build/DataCentreLayout")
local Layout = require("../Build/ResidenceLayout")

type Kit = typeof(require("../Kit"))
type Native = typeof(require("../Build/ResidenceNative"))

local function load(
	kitSrc: string,
	facadeSrc: string,
	commonSrc: string,
	upperSrc: string,
	nativeSrc: string
): (Kit, Native)
	local kit = Mock.kit(kitSrc)
	local facade = Mock.load(facadeSrc, "Facade", { Kit = kit })
	local common = Mock.load(commonSrc, "Common", { ["../Kit"] = kit, Facade = facade })
	local upper = Mock.load(upperSrc, "DataCentreNative", {
		["../Kit"] = kit,
		["../BuildingFrame"] = Frame,
		Common = common,
		DataCentreLayout = Tower,
	})
	local native = Mock.load(nativeSrc, "ResidenceNative", { DataCentreNative = upper, ResidenceLayout = Layout })
	return kit, native
end

return table.freeze({ load = load })
