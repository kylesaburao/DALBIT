-- 05b Build5o.settings(): Workspace.FallenPartsDestroyHeight from ContextPlan.FALL_Z, read back. Short, one call.
-- Run after both swaps. If it says "not written", report the value for the user to set in Workspace's Properties.
assert(_G.B5, "run 01 first")
return _G.B5.settings()
