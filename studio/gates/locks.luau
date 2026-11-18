--!strict
-- Structural-lock gate (run with execute_luau, datamodel "Edit" or "Server"; read-only): every BasePart under the live
-- Building and the context must be Locked and Anchored when structural, and not Locked otherwise. The check is the
-- kit's, PlayKitLocks (its header is the contract: what a structural part is, the counts, the reply { verdict, roots });
-- the judging is PlayKitLocksRules (studio/services/ServerStorage/DalbitPlayKit/tests/playkit_locks_rules.luau). This paste
-- calls it.
-- To gate other builds (sibling rebuilds), pass their folders: PlayKitLocks.locks({ <folder>, ... }).
local PlayKitLocks = require(game.ServerStorage.DalbitPlayKit.PlayKitLocks)

return PlayKitLocks.locks()
