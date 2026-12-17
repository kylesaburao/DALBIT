--!strict
-- LatestReply: one client request stream. Only a matching reply can consume the most recent
-- selection. Clearing never reuses a sequence. Servers validate before echoing the optional ID
-- after the original payload, so clients that send no ID still receive their original reply.
-- Offline test: tests/latest_reply.luau
local LatestReply = {}
export type Stream<T> = { serial: number, value: T? }
function LatestReply.new<T>(): Stream<T>
	return { serial = 0, value = nil }
end
function LatestReply.send<T>(stream: Stream<T>, value: T): number
	stream.serial += 1
	stream.value = value
	return stream.serial
end
function LatestReply.clear<T>(stream: Stream<T>)
	stream.value = nil
end
function LatestReply.take<T>(stream: Stream<T>, id: unknown): T?
	if id ~= stream.serial then
		return nil
	end
	local value = stream.value
	stream.value = nil
	return value
end
function LatestReply.valid(id: unknown): boolean
	-- Numeric IDs must round-trip as positive exact integers in a double.
	return id == nil or (type(id) == "number" and id > 0 and id < 2 ^ 53 and id % 1 == 0)
end
return table.freeze(LatestReply)
