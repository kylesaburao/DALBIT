--!strict
-- The PlayKit's source-size tool (brief 70 item 2, tool 8): the place side of `msizes` as a kit module, so an agent no
-- longer pastes the emitted snippet. Edit data model only (PlayKitGuard.assertStudio). It returns the same text the
-- `msizes snippet <disk.tsv> --digest` and `--folder` snippets return, raw (not PlayKitJson: the text is saved to a file
-- and read by `msizes compare`, which needs its tabs and line feeds as they are), so the rest of the flow is unchanged
-- (tools/rs/README.md "msizes"). The scan is PlayKitSizesScan.
-- In the Edit data model (the opts table is `msizes snippet <disk.tsv> --kit-opts`, one line to paste):
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSizes).digest(<opts>)
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSizes).folder("<folder full name>", <opts>)
-- then save the digest's output and run `msizes compare <disk.tsv> --digest <digest.txt>`; its `rows:` line names the
-- folders to pass to `folder` (one name, or a list of names in one call), whose saved output goes to
-- `msizes compare <disk.tsv> --folders <rows.tsv>`.
--   PlayKitSizes.digest(opts) -> string             one line per folder: folder, script count, hash
--   PlayKitSizes.folder(path, opts) -> string       `# <n> rows` and the rows of the scripts in the folder(s) path (a
--                                  full name, or a list of them: one call equals one `--folder a --folder b` snippet)
--   opts.roots: { string }  the disk TSV's roots (the snippet's ROOTS): the topmost mapped roots' full names, required
--                                  because the place holds scripts under no mapped root that would show as unmapped
--   PlayKitSizes.NAMES                              the text format's names (PlayKitSizesScan.NAMES)
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau (the scan and hash), and
-- tools/rs/msizes/tests/digest.rs (this scan's output against the snippets', byte for byte, on a mock tree); the guard
-- glue below is proved by a run. ModuleScript at ServerStorage.DalbitPlayKit.PlayKitSizes. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau.

local PlayKitGuard = require("./PlayKitGuard")
local Scan = require("./PlayKitSizesScan")

export type Options = { roots: { string } }

local PlayKitSizes = {}
PlayKitSizes.NAMES = Scan.NAMES

function PlayKitSizes.digest(opts: Options): string
	PlayKitGuard.assertStudio()
	return Scan.digest(game, opts.roots)
end

function PlayKitSizes.folder(path: string | { string }, opts: Options): string
	PlayKitGuard.assertStudio()
	local folders: { string } = if type(path) == "string" then { path } else path
	return Scan.folders(game, opts.roots, folders)
end

return table.freeze(PlayKitSizes)
