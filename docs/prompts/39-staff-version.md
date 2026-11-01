# Brief 39: the build version in the staff menu

Status: answered, this session (2026-11-01). Area: lifts and sky (`studio/sky`, the STAFF panel), held this session
by b4. The version file and its writer are the director's (the Rojo serves and the auto-pull loop).

## The request (the user, 2026-11-01)

"in the staff menu, the commit ID appears in subtle text in the header", then: "maybe not commit ID because you would
have to commit first, but at least some game version number".

## The user's answers (2026-11-01)

1. **Text: build number and short ID**, like `BUILD 2847  49b8dc37`: the number of commits on main (only goes up)
   and the first 8 characters of the commit, in small dim text at the right end of the STAFF panel's header row.
2. **Source: Rojo syncs it.** Nothing is committed for it: the director's auto-pull loop writes the checkout's current
   commit into an untracked, gitignored text file that Rojo syncs into the place, so MOONLIGHT and each publish carry
   the commit they were synced at. Test places show the commit the director last moved them to.
3. **Capitals are fine** (the user, 2026-11-01): HUD text draws in capitals, so the header reads `BUILD 3429  D8945700`; no keep-case option.

## Items

1. **The file (director):** `studio/sky/client/BuildVersion.txt`, gitignored, one line `<count> <sha8>` (for example
   `2847 49b8dc37`), from `git rev-list --count HEAD` and `git rev-parse --short=8 HEAD`. Rojo maps it to a StringValue
   `ReplicatedStorage.DalbitSky.BuildVersion`. The auto-pull loop rewrites it only when HEAD changes; the director
   writes it in each test checkout on every move. Worktrees don't have it.
2. **The header (b4):** a pure rule that parses the value into the header text (`BUILD <count>  <sha8>`), and returns
   nothing for a missing, empty or malformed value, with offline tests; the panel shows the text only when the rule
   returns one, and follows the value's Changed so a sync updates an open panel.
3. Values in Kit (the dim text's size and transparency from Kit.Display's existing dim or caption style, the `BUILD`
   word in the panel's names table); one row, margins and padding from Kit.Display; no literals.
4. One Play check in a test place after the director writes its file: the header reads the expected text, and the
   panel looks right without the file.

Standing rules: never change `HttpEnabled`, never load code over HTTP; no gate tampering; no `:: any`; the name is
always MOONLIGHT; no middle dot; no new symlinks, deletes or renames under mapped paths; write only in your own
worktree or the scratchpad.
