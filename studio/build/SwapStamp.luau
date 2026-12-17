--!strict
-- The swap stamp (brief 66 answer 21.24; docs/detail-notes/66/skymask-algorithm.md section 5): every code path that puts
-- built output into the Workspace writes a new unique token on the root it changed, as its last step, and a reader (the
-- sky mask's stale check) compares the tokens with the ones it recorded. A token is a GUID, never a counter: a whole-root
-- swap makes a new model with no count to add to, so a counter could repeat an old value and read as fresh. A root with
-- no stamp reads as stale. The stamp is not built output, so no fingerprint of a section reads it (SeoulFingerprint).
-- Owned by sky-rain; the swap code writes it (Build5o.swap, SeoulBuild.swap, SeoulGraft.apply and revert, and a hand swap
-- in docs/ops/build.md's recipes).
--   SwapStamp.Attr                              the attribute's name, its one home
--   SwapStamp.token(): string                   a new token: HttpService:GenerateGUID(false), which makes no HTTP
--                                               request and never repeats across sessions
--   SwapStamp.write(root: Instance): string     writes a new token on root and returns it
--   SwapStamp.writeToken(root, token): string   writes the given token on root and returns it (the pure half, for
--                                               offline tests and callers that pass their token source in)
--   SwapStamp.publish(root, name)     names a whole replacement and stamps it last, returning the verified token
--   SwapStamp.read(root: Instance): string?     the token on root, nil when it has none or a non-string value
-- HttpService is fetched inside token(), so requiring the module touches no service.
-- ModuleScript at ServerStorage.DalbitBuild.SwapStamp. Mirror of studio/build/SwapStamp.luau in the project folder.
-- Test: studio/build/tests/swap_stamp.luau.
local SwapStamp = {}

SwapStamp.Attr = "SwapStamp"

function SwapStamp.token(): string
	return game:GetService("HttpService"):GenerateGUID(false)
end

function SwapStamp.writeToken(root: Instance, token: string): string
	assert(token ~= "", "SwapStamp.writeToken: an empty token")
	root:SetAttribute(SwapStamp.Attr, token)
	return token
end

function SwapStamp.write(root: Instance): string
	return SwapStamp.writeToken(root, SwapStamp.token())
end

function SwapStamp.read(root: Instance): string?
	local value = root:GetAttribute(SwapStamp.Attr)
	return if type(value) == "string" then value else nil
end

function SwapStamp.publish(root: Instance, name: string): string
	root.Name = name
	local token = SwapStamp.write(root)
	assert(SwapStamp.read(root) == token, "SwapStamp.publish: replacement stamp did not stick")
	return token
end

return table.freeze(SwapStamp)
