--!strict
-- Watch only while the diner is reading a checked table's receipt. A tablet
-- arriving after the Orders message can supply its public Summary at any time.
-- The private OwnMoon message belongs exclusively to TabletScreenClient.
local Http = game:GetService("HttpService")
local Kit = require("../DalbitShared/Kit")
local Names = require("./EatDepthNames")
local Summary = require("./MealSummaryRules")
local Tablets = require("./TabletsWatch")
local Receipt = {}
local A = Names.ATTR
local CODEC: Summary.Codec = {
	encode = function(value: any): string
		return Http:JSONEncode(value)
	end,
	decode = function(text: string): any
		return Http:JSONDecode(text)
	end,
}
function Receipt.watch(key: string, update: (Summary.Summary) -> ()): () -> ()
	local alive = true
	local stop = Tablets.watch(function(model)
		local function read()
			if not alive or model:GetAttribute(Kit.Grills.Key) ~= key then
				return
			end
			local text = model:GetAttribute(A.Summary)
			if type(text) == "string" and type(model:GetAttribute(A.SummaryAt)) == "number" then
				local summary = Summary.decode(text, CODEC)
				if summary ~= nil then
					update(summary)
				end
			end
		end
		local changes: { RBXScriptConnection } = {}
		for _, name in { A.Summary, A.SummaryAt, Kit.Grills.Key } do
			table.insert(changes, model:GetAttributeChangedSignal(name):Connect(read))
		end
		read()
		return function()
			for _, connection in changes do
				connection:Disconnect()
			end
		end
	end)
	return function()
		alive = false
		stop()
	end
end
return table.freeze(Receipt)
