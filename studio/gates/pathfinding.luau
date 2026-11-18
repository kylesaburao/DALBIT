--!strict
-- Walkability gate (run with execute_luau, datamodel "Server", in Play mode): paths from each floor's arrival point to
-- every exported target at the NPCs' own walk radius, then the negative controls (docs/ops/gates.md "Walkability gate in
-- Play mode"). The sweep is the kit's, PlayKitWalk (its header is the contract: the detached run, the rows kept in the
-- run folder, the swing doors held open and recorded for undo, the reads and the resume). A sweep takes about 40 minutes,
-- so this paste starts it detached and returns at once; poll it with PlayKitWalk.read() and end it with PlayKitWalk.stop()
-- or PlayKit.close().
local PlayKitWalk = require(game.ServerStorage.DalbitPlayKit.PlayKitWalk)

return PlayKitWalk.start()
