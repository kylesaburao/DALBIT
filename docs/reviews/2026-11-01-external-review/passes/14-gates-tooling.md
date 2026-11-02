# Pass 14: Gates and tooling

Reviewed by scope(s): 14.
Findings: Medium 5, Low 11, Nit 1 (total 17).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F14-01 | Medium | Tests | Confirmed | The literal-access count misses the forms the code actually uses: GetAttribute wrappers, state/kind comparisons, long-bracket and backtick names |
| F14-02 | Medium | Tests | Confirmed | The any count sees only `:: any`; aliases of any, `: any` returns and `: any` locals pass, and they are the common form |
| F14-03 | Medium | Error handling and observability | Confirmed | A luau-lsp or selene run that fails or crashes counts as 0 diagnostics for every file it covered, and --rebaseline records the zeros as "lowered" |
| F14-04 | Medium | Design | Confirmed | The ratchet trusts the working tree's baseline: a raised entry, an --allow-raise or a key deleted from every entry passes every later run |
| F14-05 | Medium | Tests | Likely | In-file suppressions and the tools' config files can zero any count; the gate neither counts suppressions nor pins its configs |
| F14-06 | Low | Tests | Confirmed | screen_text_test misses chained property sets, two-argument and constant-class Instance.new, and every ReplicatedStorage module that isn't a .client script; one live miss |
| F14-07 | Low | Tests | Confirmed | prompt_text_test checks only keys named *ActionText/*ObjectText/*PromptText and `.ActionText = "literal"`; 8 of the 21 prompt-word assignments read other keys |
| F14-08 | Low | Tests | Confirmed | The code-quality gate's own self-test and the lock self-test never run in the suite run, so a counter regression passes as "counts went down" |
| F14-09 | Low | Tests | Confirmed | The gate's file list is git's index, .luau only: an untracked file and a .model.json script Source are outside it |
| F14-10 | Low | Correctness | Confirmed | joints.luau accepts a "one finish" coplanar overlap by Material and Color only; two glass faces of different transparency z-fight and pass |
| F14-11 | Low | Tests | Confirmed | The Studio gates give no machine verdict: clearances.luau never fails, and locks/joints print a PASS/FAIL per root with nothing overall |
| F14-12 | Low | Tests | Confirmed | run_suites drops a test whose header it can't parse without a word, passes an `--only` that matches nothing, and leaves a timed-out suite's children running |
| F14-13 | Low | Concurrency and yielding | Confirmed | machine_lock: a waiter leaves one blocked thread and fd on every other busy slot, and any process with MOONLIGHT_LOCK_HELD set skips the pool |
| F14-14 | Low | Brittleness | Confirmed | kit_source finds Kit's sibling only by the exact text `require(script.Parent.KitPalette)`; the string-require form the rules ask for would drop it silently |
| F14-15 | Low | Tests | Confirmed | joints_test.py skips its base-Kit guard with a printed note when git can't give a merge base, and the suite still passes |
| F14-16 | Low | Tests | Speculative | pathfinding.luau passes a target on horizontal distance only and swallows ComputeAsync errors |
| F14-17 | Nit | Design | Confirmed | run_suites.py's header says suites run "one after another"; they run in parallel |

## Findings

### F14-01  The literal-access count misses the forms the code actually uses: GetAttribute wrappers, state/kind comparisons, long-bracket and backtick names
- Severity: Medium
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/code_quality_test.py:151-157 (NAME_METHODS/TAG_METHODS), :287-312 (count_literals), :204-214 (tokens: a backtick string becomes one LONG token), :792 (the self-test fixes `[[A]]` at 0). Instances: studio/player/client/Mixer.client.luau:42-55, HudText.luau:61-63 and :153-172, ProfileState.luau:30-32 and :108-122, SettingsRules.luau:76-96, Settings.client.luau:58-63; studio/services/ReplicatedStorage/DalbitFood/MenuCard.luau:128-154, MenuChrome.luau, MenuPanel.client.luau:133; studio/npc/HouseRules.luau:729, Kitchen.luau:174, HostDesk.luau:903 and :919.
- Scenario: The count sees only `obj:Method("X")`, where Method is one of nine name methods or three tag methods, plus `.Name == "X"`.
  1. **Wrappers.** 17 getters of the shape `local function cfg(name: string): any return settings:GetAttribute(name) end` exist in 12 client files (cfg, kit and look; SettingsRules' `get` and the deps `look` used by MenuCard/MenuChrome work the same way). 44 calls pass a quoted attribute name, in 7 files: `cfg("Prefix")`, `cfg("MusicGroup")`, `kit("TextRoles")`, `look("RowGap")`, `get("Sliders")`. Mixer.client, HudText and Settings.client are recorded at `literals 0` (baseline lines 312, 310, 343).
  2. **State comparisons.** rules.md counts "string comparisons on states" as magic strings, but the gate counts only `.Name` comparisons. About 160 runtime comparisons pass, for example `party.state == "Stay"` (HouseRules, recorded 0), `stage == "held"` (Kitchen, 0) and `action == "release"`.
  3. **Other literal forms.** `x:GetAttribute([[HeldItem]])` counts 0, and the self-test asserts it. So does `` x:GetAttribute(`HeldItem`) ``, although a backtick string with no interpolation is a plain literal. A call inside an interpolation's `{}` is never seen.
  4. **Missing methods.** `FindFirstChildOfClass` counts, but `FindFirstChildWhichIsA` and the `FindFirstAncestor*` family don't, and dot lookups (`m.LedBacking`) never count.

  So a 0 is no proof that a file follows the rule. A "migration" can also lower a baseline just by moving a literal into a wrapper.
- Evidence:
  studio/gates/tests/code_quality_test.py:292 `        if kind == NAME and i >= 1 and toks[i - 1] == (OTHER, ":") and (text in NAME_METHODS or text in TAG_METHODS):`
  studio/player/client/Mixer.client.luau:42-43, 48
  ```
  local function cfg(name: string): any
  	return settings:GetAttribute(name)
  local PREFIX: string = cfg("Prefix")
  ```
  studio/gates/tests/code_quality_test.py:792 `    ('x:FindFirstChild([[A]])', 0),`
- Fix direction: Count a quoted first argument to any function that passes its parameter to a name method, or forbid such wrappers and give a typed shared reader one home. Count `==`/`~=` against a quoted word, with an allow-list for typeof results. Treat a long-bracket or interpolation-free backtick argument as a literal, and read the code inside `{...}`. Add the WhichIsA/Ancestor methods. Record the result as a new key: filled once, then ratcheted.
- Related: F14-02 (the same wrappers return `any`); Theme notes.
- Triage: Further instances: Setting.luau:224-235, 542, 552-554 (about 30 retyped names against a recorded 14).
- Triage: Also (triage, from 7b): IsA("…") and Instance.new("…") literals are not counted either: RaveRig.client.luau:340-341, 696-697; ClubBlasts.luau:51, 68, 91, 169 (all recorded at 0 literals).

### F14-02  The any count sees only `:: any`; aliases of any, `: any` returns and `: any` locals pass, and they are the common form
- Severity: Medium
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/code_quality_test.py:315-318 (count_any_casts), :813 (the self-test fixes `local v: any = x` at 0). Instances: studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:55, :179, :214, :264, :279, :287, :291, :319; studio/npc/LifeArrive.luau:48-51; the 17 `(name: string): any` getters of F14-01; studio/npc/HostDesk.luau:115 and studio/npc/LifeHost.luau:73 (`local x: any`).
- Scenario: rules.md says "`any` only where a value really is dynamic: no `:: any` on a require, a deps table or a returned module to quiet the checker". The gate counts only the token pair `::` `any`.
  - `type Inst = any` followed by `(ref :: Inst).Value = seat` quiets strict mode exactly as `:: any` does. TableItems.luau, a strict file, does this 7 times and is recorded at `any_casts 1`; the 1 is its literal `:: any` at line 85.
  - Uncounted in scope: 101 `type X = any` aliases, about 159 functions declared `): any` (in 69 strict files), and 38 `local x: any`.
  - So a new strict file can reach "0 any casts" with any amount of untyped code. `local M: any = require(...)` (the forbidden require case written as an annotation) would pass; no such line exists today.
  - The 154 `{ [string]: any }` tables are often the rule's allowed dynamic case and can't be told apart by syntax. That is why a ratchet, not a ban, is the right tool.
- Evidence:
  studio/gates/tests/code_quality_test.py:318 `    return sum(1 for i in range(len(toks) - 1) if toks[i] == (OTHER, CAST) and toks[i + 1] == (NAME, ANY_TYPE))`
  studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:55 `type Inst = any`
  studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:179 `	(ref :: Inst).Value = seat`
- Fix direction: Ratchet every `any` in type position (annotation, return type, alias right-hand side, cast, generic argument) as a second count. Treat `:: Alias` as a cast when the file defines `type Alias = any`. A new file starts at 0 on both counts.
- Related: F14-01. rules.md P5 notes the inline `require(...) :: typeof(require(...))` form is also invisible (known; 0 uses today). Handoff note on TableItems.
- Triage: Further instance: Tables.luau:107 (type Inst = any).

### F14-03  A luau-lsp or selene run that fails or crashes counts as 0 diagnostics for every file it covered, and --rebaseline records the zeros as "lowered"
- Severity: Medium
- Angle: Error handling and observability
- Confidence: Confirmed for the gate's logic (empty output equals 0; exit status ignored). Likely for which tool failures produce no output (an early exit on a definitions or config error).
- Where: studio/gates/tests/code_quality_test.py:366-375 (analyze_file ignores the exit status), :430-445 (a batch with missing sentinels falls back to single-file runs, which have no sentinel), :493-511 (selene: exit status and stderr ignored, non-JSON lines skipped), :641-643 (missing_tools only checks the executables exist), :597-603 and :752-762 (better/lowered).
- Scenario:
  - **luau-lsp.** It exits early: the pinned definitions file is missing or unreadable, a luau-lsp upgrade rejects the 1.70.1 definitions, or it crashes on one pathological file. In a batch the output then has no sentinels, so the gate prints a NOTE and re-runs each file alone. A lone run has no sentinel, so empty output reads as "0 diagnostics" and the file passes. With all 85 recorded diagnostics gone, a normal run prints ALL PASS, and `--rebaseline` prints "RATCHET DOWN ONLY ... lowered" and writes 0 for every file, erasing the analyze ratchet.
  - **selene.** A bad selene.toml or moonlight.yml, or a std load error, goes to stderr. stdout has no JSON, every file gets [0, 0], and the 1 error and 160 warnings leave the baseline at the next rebaseline.
  - **Tool version.** Only `shutil.which` is checked, never the version. A different luau-lsp on PATH changes the counts, and every drop gets recorded.
  - StyLua is the contrast: its non-JSON output becomes a FAIL.
- Evidence:
  studio/gates/tests/code_quality_test.py:375 `    return analyze_count((r.stdout + r.stderr).splitlines(), *target)`
  studio/gates/tests/code_quality_test.py:445 `    return {t[1]: analyze_file(t, sourcemap, slots, runner) for t in targets}`
  studio/gates/tests/code_quality_test.py:495-497
  ```
      r = subprocess.run([SELENE_TOOL, "--config", SELENE_CONFIG, "--display-style=Json2", "--no-summary", *paths],
                         capture_output=True, text=True, timeout=TOOL_TIMEOUT_S)
      out = {p: [0, 0] for p in paths}
  ```
- Fix direction: Give every luau-lsp run, single files included, a trailing sentinel, and fail a file whose output lacks it or whose process died on a signal. Fail selene on a nonzero exit with no diagnostics, or on any non-JSON stderr. Check `luau-lsp --version` against the pin. Refuse a rebaseline that lowers many entries of one key at once.
- Related: rules.md "Analyze in batches" (its file-by-file fallback).
- Verification: CONFIRMED by an independent re-read. analyze_file and selene never read returncode; missing_tools only calls shutil.which. Which tool failures produce empty output stays Likely.

### F14-04  The ratchet trusts the working tree's baseline: a raised entry, an --allow-raise or a key deleted from every entry passes every later run
- Severity: Medium
- Angle: Design
- Confidence: Confirmed
- Where: studio/gates/tests/code_quality_test.py:624-628 (load_baseline), :722-746 (each count is compared with that file only), :566-581 and :724-730 (a key absent from every in-scope entry is filled from the measured count, with no warning), :1115-1116 (`--allow-raise` warns only in the run that uses it).
- Scenario: The gate compares the tree with `studio/gates/code_quality_baseline.json` as it stands in the same tree. Three ways through:
  1. A commit that edits a count upward, or resolves a merge conflict by keeping the higher count, passes that run and every later one.
  2. `--rebaseline --allow-raise` prints the tamper warning once, in that run's log, and leaves no trace for the merge or the next run.
  3. Delete one key (say `literals`) from all 658 entries, add magic strings, run `--rebaseline`. Each entry is refilled from the measured count with FILLED lines, then "RATCHET DOWN ONLY: no count rose" prints. That is a raise of any size with no GATE TAMPERING WARNING.

  CLAUDE.md forbids all three, but the gate itself passes them; enforcement rests on someone reading the JSON diff.
- Evidence:
  studio/gates/tests/code_quality_test.py:625-628
  ```
      if not os.path.exists(BASELINE):
          return {}
      with open(BASELINE, encoding="utf-8") as f:
          return json.load(f)
  ```
  studio/gates/tests/code_quality_test.py:579 `    if absent_everywhere or measured == 0:`
- Fix direction: Also compare each entry with the baseline at `git merge-base HEAD origin/main` (as joints_test.py already does for Kit). Fail any count above it, and any entry or key that disappeared, unless the commit carries an explicit user-approval record. Allow the fill-from-measured path only for keys also absent from the merge-base baseline.
- Related: CLAUDE.md "Gate tampering is forbidden"; F14-03.
- Verification: CONFIRMED by an independent re-read. Path 3 is the real hole (a key missing from every entry is filled from the measured count, never compared, and 'RATCHET DOWN ONLY' prints), contradicting CLAUDE.md:73 and b6.md:63 ('fills a missing key only at 0'); paths 1 and 2 are inherent to an in-tree baseline and covered by policy.

### F14-05  In-file suppressions and the tools' config files can zero any count; the gate neither counts suppressions nor pins its configs
- Severity: Medium
- Angle: Tests
- Confidence: Likely. It depends on each tool honouring its standard directive, which is their documented behaviour. None are used in scope today.
- Where: studio/gates/tests/code_quality_test.py:542-563 (measure records the seven counts and nothing else), :321-324 (is_strict reads line 1 only). Configs outside the gate script: selene.toml, stylua.toml, moonlight.yml/roblox.yml, and any `.luaurc` (none exists).
- Scenario:
  - **The target.** The 95 non-strict files hold 76 of the 85 recorded analyze diagnostics, in 23 files.
  - **In-file directives.** Adding `--!nocheck` as line 1 of one of them turns off type checking. `--!nolint` turns off luau-lsp's lints, and is allowed after `--!strict` too. `-- selene: allow(<lint>)`, `--# selene: allow(...)`, `-- stylua: ignore` and `-- stylua: ignore start`/`end` do the same for selene and StyLua. Each one drops the count, the normal run passes, and `--rebaseline` records the drop as a fix.
  - **Config files.** Changing `column_width` in stylua.toml, setting a selene lint to "allow", or adding a `.luaurc` with `"languageMode": "nocheck"` or lint toggles does the same for every file at once. The tamper list names the gate script, its thresholds and its file list, but not these files, and the gate doesn't hash them.
  - **Today.** Grep finds no suppression in scope; only circulation_build_test.luau, a test, uses `--!nocheck`. So this is an open hole, not current debt.
- Evidence: studio/gates/tests/code_quality_test.py:554-558
  ```
          out[p] = {
              STRICT: is_strict(raw),
              LITERALS: count_literals(src),
              ANALYZE: analyzed[p],
              SELENE_ERRORS: linted[p][0],
  ```
- Fix direction: Count suppression directives per file (`--!nocheck`, `--!nolint`, `selene: allow`, `stylua: ignore`) as their own ratcheted key, with new files at 0. Record a hash of selene.toml, stylua.toml, the std files and any `.luaurc` in the baseline, so a config change fails until the user re-records it.
- Related: F14-04.

### F14-06  screen_text_test misses chained property sets, two-argument and constant-class Instance.new, and every ReplicatedStorage module that isn't a .client script; one live miss
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/screen_text_test.py:40 (TEXT_CLASS), :41-43 (PROPERTY), :55-71 (code_of), :149-151 (globs). Live miss: studio/npc/client/DeskPanel.client.luau:197.
- Scenario:
  - **Chained sets (live miss).** PROPERTY allows at most one `name.` before the property, behind a lookbehind that rejects a preceding `.` or word character. So `r.chip.label.TextTransparency = ...` in DeskPanel (a screen panel) never matches. That is a direct text-transparency set, which rules.md Screen UI forbids ("no client sets TextColor3, TextTransparency or a stroke directly"), and the gate passes it.
  - **Instance.new.** TEXT_CLASS needs `"TextLabel"` followed directly by `)`. These pass: `Instance.new("TextLabel", parent)`, single quotes, and `Instance.new(CLASS.TextLabel)` — the form the magic-string rule pushes toward; 12 `Instance.new(CLASS.X)`-style calls already exist.
  - **Other forms.** A `:Clone()` of a text template, `label["Text"] =`, and code after a `--` inside a backtick string all pass (code_of knows only `"` and `'`).
  - **File list.** The globs take `studio/*/client/*.luau`, `studio/first/*.luau` and services `*.client.luau` only. DalbitFood's MenuCard, MenuChrome and MenuShell, DalbitShared/HudLayout and the other ReplicatedStorage modules that build screen UI are never checked. My scan found them compliant today, but nothing guards them.
  - The test has no fixtures for its patterns.
- Evidence:
  studio/gates/tests/screen_text_test.py:41-43
  ```
  PROPERTY = re.compile(
      r"(?<![\w.])(?:[\w\]\)]+\.)?(Text|Font|FontFace|TextColor3|TextTransparency|TextSize|LineHeight|TextStrokeColor3|"
      r"TextStrokeTransparency|PlaceholderText|PlaceholderColor3)\s*=(?!=)")
  ```
  studio/npc/client/DeskPanel.client.luau:197 `			r.chip.label.TextTransparency = P.BookUnavailableTransparency`
- Fix direction: Match `.Prop =` after a chain of any length (or parse assignments). Accept a class constant or an extra argument in Instance.new. Glob every ReplicatedStorage-mapped .luau, with the in-world modules (FoodDevices, PlaceWorldText, CelebCardPaint) on an explicit list like SURFACE_FILES. Add fixture self-tests.
- Related: handoff note on DeskPanel.

### F14-07  prompt_text_test checks only keys named *ActionText/*ObjectText/*PromptText and `.ActionText = "literal"`; 8 of the 21 prompt-word assignments read other keys
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/prompt_text_test.py:30-31 and :62-85. Unchecked sites: studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau:40-41 (`a.text`, `cfg.Stars[starId].name`), studio/npc/HostDesk.luau:182 (`P.DeskAction`), studio/npc/client/PartyHud.client.luau:128 (`P.TableFormat`), studio/build/Build/Circulation.luau:1115 (`PD.FeaturedText`), studio/services/ServerScriptService/DalbitFood/ToolDrop.luau:161 (`T.TakeWord`), studio/lifts/LiftParts.luau:659 (`L.WayWords[way]`), studio/context/Shops.luau:1228 (`slot`).
- Scenario: Of the 21 ActionText/ObjectText assignments in scope, 8 read Kit keys or values the gate never looks at. I checked those values and they are upper case today, so nothing is broken now. But a mixed-case `name = "Han Seoah"` or `DeskAction = "Desk"` would ship with the gate green. Outside Kit, these also pass: a table constructor (`{ ActionText = "Sit" }`), a concatenation that starts with a variable, `string.format`, and backtick or single-quoted literals. COVERED only checks that DoorWords.server.luau exists, not that it sets Walls' prompts.
- Evidence:
  studio/gates/tests/prompt_text_test.py:30-31
  ```
  KIT_WORD = re.compile(r'\b(\w*(?:ActionText|ObjectText|PromptText))\s*=\s*"([^"]*)"')
  LITERAL = re.compile(r'\.(ActionText|ObjectText)\s*=\s*"([^"]*)"')
  ```
  studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau:40-41
  ```
  			prompt.ActionText = a.text
  			prompt.ObjectText = cfg.Stars[starId].name
  ```
- Fix direction: Gather prompt words from the keys the prompt sites actually read, or give prompt-word keys in Kit one naming convention and enforce it. Check every string literal assigned to, or keyed as, ActionText/ObjectText, in any quote form.

### F14-08  The code-quality gate's own self-test and the lock self-test never run in the suite run, so a counter regression passes as "counts went down"
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/code_quality_test.py:51-53 (the header's first command is the full gate); studio/gates/run_suites.py:76-91 (header_command returns the first matching line), :17 and :263 (`--self-test-lock` lives in run_suites.py, which is not under a tests directory).
- Scenario: run_suites runs each test by the first command in its header, so the suite for code_quality_test.py is the full gate. `--self-test` (counter fixtures, strict check, batch attribution, the live two-file batch) runs only when someone types it. A sanctioned gate change that breaks `count_literals` or `count_any_casts` so they count less makes the full gate pass, because lower is "better", and a rebaseline records the drop; nothing fails. The machine pool's `--self-test-lock` is not a suite either. screen_text_test and prompt_text_test have no fixtures at all.
- Evidence: studio/gates/tests/code_quality_test.py:51-53
  ```
      python3 studio/gates/tests/code_quality_test.py
      python3 studio/gates/tests/code_quality_test.py --rebaseline   [--allow-raise]
      python3 studio/gates/tests/code_quality_test.py --self-test
  ```
- Fix direction: Run the offline part of `--self-test` at the start of every gate run (it takes seconds), and add a suite for `--self-test-lock`.
- Related: F14-01, F14-02.

### F14-09  The gate's file list is git's index, .luau only: an untracked file and a .model.json script Source are outside it
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/code_quality_test.py:327-330; studio/first/Loading.model.json:4; default.project.json globIgnorePaths (`studio/*/tests`).
- Scenario:
  1. A new runtime file that isn't `git add`ed yet is served by Rojo but missing from "N files in scope". A gate run before staging passes it, however non-strict or indebted. It fails only on the first run after it is committed, in whichever worktree runs next.
  2. studio/first/Loading.model.json defines a LocalScript whose Source is a JSON string, `require(script.Parent:WaitForChild("LoadingScreen"))()`. That is runtime code with a literal name, no `--!strict` and no WaitForChild timeout, outside both the code-quality and the screen-text gates.
  3. The `tests` exclusion assumes Rojo ignores every tests folder, but Rojo's globs are one level deep (`studio/*/tests`). A future `studio/<sys>/client/tests/X.luau` would be served into ReplicatedStorage and never gated.
- Evidence:
  studio/gates/tests/code_quality_test.py:328-330
  ```
      out = subprocess.run(["git", "ls-files", "--", SCOPE_ROOT], capture_output=True, text=True, check=True).stdout
      return sorted(p for p in out.splitlines()
                    if p.endswith(SCOPE_EXT) and EXCLUDED_SEGMENT not in p.split("/")[:-1])
  ```
  studio/first/Loading.model.json:4 `    "Source": "-- The loading screen: runs ReplicatedFirst.LoadingScreen (studio/first/LoadingScreen.luau) from the client's first frame.\nrequire(script.Parent:WaitForChild(\"LoadingScreen\"))()\n"`
- Fix direction: Take the scope from `git ls-files --cached --others --exclude-standard`. Gate `.model.json` script Sources too, or forbid inline Source. Derive the exclusion from default.project.json's globIgnorePaths instead of any `tests` segment.
- Related: handoff note on Loading.model.json.

### F14-10  joints.luau accepts a "one finish" coplanar overlap by Material and Color only; two glass faces of different transparency z-fight and pass
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/gates/joints.luau:232 (the record's key), :314 (the acceptance); studio/build/Kit.luau, Joint.coplanar (`same = records[a].key ~= nil and records[a].key == records[b].key`).
- Scenario: DECISIONS 5j-42 accepts one-finish overlaps in an untextured material because "two faces of one colour in one plane render the same pixel whichever wins". That holds only if Transparency and Reflectance match too, but the key is `Material.Name .. " " .. Color:ToHex()`. Two coplanar Glass panes of one colour at Transparency 0.3 and 0.6, or a SmoothPlastic trim with Reflectance against a wall without, blend differently depending on draw order and shimmer. The gate still counts them under "accepted one finish, untextured" and passes.
- Evidence:
  studio/gates/joints.luau:232 `				key = p.Material.Name .. " " .. p.Color:ToHex(),`
  studio/gates/joints.luau:314 `		elseif o.same and UNTEXTURED[string.match(o.ka, "^(%S+)")] then`
- Fix direction: Add Transparency and Reflectance (rounded) to the record's key, so the one-finish rule needs them equal.

### F14-11  The Studio gates give no machine verdict: clearances.luau never fails, and locks/joints print a PASS/FAIL per root with nothing overall
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/clearances.luau:35, :45 (and every measure line), :970; studio/gates/locks.luau:12, :63, :65; studio/gates/joints.luau:36, :352, :354.
- Scenario:
  - **clearances.luau** prints about 100 "built / plan" lines and returns. It never compares them with each other or with the clearance standard (routes ≥ 12, aisles ≥ 6). A sibling build that narrows an aisle to 4 "passes" unless the reader spots that line among the off-plan ones gates.md lists by hand.
  - **locks and joints** append one PASS or FAIL per root. With `_G.gateRoots` set to several sibling folders, the last line can read PASS while an earlier root failed, and `_G.gateRoots = {}` returns empty text with no FAIL at all. An agent that checks the last line for PASS gets a false pass.
  - locks also can't see a structural piece built without `Kit.structural`: it counts as "not structural, unlocked".
- Evidence:
  studio/gates/clearances.luau:35 `	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s | %s]", label, a + b, tostring(plan), bn, an))`
  studio/gates/locks.luau:12 `local roots = _G.gateRoots or { workspace.Dalbit.Building, workspace.DalbitContext }`
  studio/gates/locks.luau:63 `	table.insert(out, (failed == 0 and structural > 0) and "PASS" or "FAIL")`
- Fix direction: Give clearances a tolerance per line (the plan value plus a documented offset list) and a final PASS/FAIL. End locks and joints with one overall verdict line, and fail on an empty root list.

### F14-12  run_suites drops a test whose header it can't parse without a word, passes an `--only` that matches nothing, and leaves a timed-out suite's children running
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/run_suites.py:99-123 (discover), :105-107, :129-135 (timeout), :269-279 (filter and exit).
- Scenario:
  - **Silent drops.** A tests/ file whose header matches none of the three patterns is silently not a suite: a `-- Run: luau ...` line, `python` instead of `python3`, or "Run from the repo root with <cmd>" without the colon (how DalbitBars/tests/rules.luau's header reads). Nothing lists test files that no suite reaches. Today every such file I found is run through a .sh or a driver, or is a Studio script.
  - **Empty filter.** `--only typo` prints "DONE 0 passed, 0 failed" and exits 0.
  - **Timeouts.** At SUITE_TIMEOUT_S, subprocess.run kills `sh -c` (or the python driver it execs) but not its luau child. The child keeps running after the slot is released, overcommitting the pool the slots exist to protect.
- Evidence:
  studio/gates/run_suites.py:105-107
  ```
      for path in sorted(files):
          cmd = header_command(path)
          if cmd is not None and not PLACEHOLDER.search(cmd):
  ```
  studio/gates/run_suites.py:129 `        r = subprocess.run(["sh", "-c", cmd], capture_output=True, text=True, timeout=SUITE_TIMEOUT_S, env=env)`
- Fix direction: Print, and fail on, test files that are neither a suite nor named by another suite's command or script. Exit nonzero when the filter selects no suite. Start each suite in its own process group and kill the group on timeout.

### F14-13  machine_lock: a waiter leaves one blocked thread and fd on every other busy slot, and any process with MOONLIGHT_LOCK_HELD set skips the pool
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Confirmed for the mechanism; Speculative for how many threads accumulate.
- Where: studio/gates/machine_lock.py:110-138 (_await_any), :58-62 (held_by_ancestor), :31 (FULL_RUN_LOCK).
- Scenario:
  - **Lingering waiters.** `_await_any` starts one daemon thread per busy slot and keeps the first that locks. The others stay blocked in flock until their slot is next freed, then lock it, unlock and close. Every later wait adds more. During a long hold (a 15-minute suite), each wait by the gate's 16 workers or run_suites' workers piles threads and fds onto that slot. When the slot frees, stale threads may take it before the real waiter (a thundering herd). Under heavy contention the fd count can approach macOS's default soft limit of 256, after which os.open raises and the run dies.
  - **Env trust.** held_by_ancestor accepts any digit string. A stray `MOONLIGHT_LOCK_HELD` in a shell (copied from a suite's environment) gives every gate run there one worker outside the pool.
  - **Path.** The lock path is /private/tmp, which exists only on macOS; anywhere else the first os.open fails and every gate and full suite run crashes.
- Evidence:
  studio/gates/machine_lock.py:118-119
  ```
      def wait_slot(fd):
          fcntl.flock(fd, fcntl.LOCK_EX)
  ```
  studio/gates/machine_lock.py:62 `    return value is not None and value.isdigit()`
- Fix direction: Wait with one polling loop over the busy slots (non-blocking tries with a short back-off) instead of a blocking thread per slot. Check that the LOCK_HELD pid is a live ancestor. Take the lock directory from tempfile or an environment override.

### F14-14  kit_source finds Kit's sibling only by the exact text `require(script.Parent.KitPalette)`; the string-require form the rules ask for would drop it silently
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/gates/kit_source.py:39, :80-88; studio/build/Kit.luau:47.
- Scenario: rules.md says siblings are required as `require("./X")`. If Kit.luau:47 moves to `require("./KitPalette")`, kit_files stops listing KitPalette, with no error. kit_text() — read by prompt_text_test and the generators that regex Kit — loses the Palette's text. kit_chunk() leaves a string require that the test shims don't serve, so the ~31 Kit-loading tests fail at load, or read Palette as nil far from the cause.
- Evidence:
  studio/gates/kit_source.py:39 `REQUIRE_FORM = "require(script.Parent.%s)"`
  studio/gates/kit_source.py:85-87
  ```
      for path in KIT_MODULES[1:]:
          if require_text(path) in entry_text:
              files.append((path, _read(path, repo, ref)))
  ```
- Fix direction: Match both require forms, or always include every KIT_MODULES file and fail when the entry module requires a sibling in neither form.

### F14-15  joints_test.py skips its base-Kit guard with a printed note when git can't give a merge base, and the suite still passes
- Severity: Low
- Angle: Tests
- Confidence: Confirmed
- Where: studio/gates/tests/joints_test.py:33-45, :50-52.
- Scenario: The guard checks that every Kit.Detail and Kit.Joint value of the base Kit is unchanged (the user's "Narrow it to joint values"). It runs only when `git merge-base HEAD origin/main` succeeds. In a worktree or clone without an origin/main ref, or outside git, the driver prints one line and drops the third argument, and joints_test.luau reports ALL PASS. run_suites shows PASS with no hint that the guard didn't run.
- Evidence: studio/gates/tests/joints_test.py:36-40
  ```
      fork = git("merge-base", "HEAD", BASE_REF)
      if fork.returncode != 0:
          print("joints_test.py: no base Kit (git merge-base HEAD %s failed: %s); the unchanged-values check is skipped"
                % (BASE_REF, fork.stderr.strip()))
          return None
  ```
- Fix direction: Make the skip visible in run_suites' summary (a SKIP outcome counted apart), or fail unless an explicit opt-out flag is passed.

### F14-16  pathfinding.luau passes a target on horizontal distance only and swallows ComputeAsync errors
- Severity: Low
- Angle: Tests
- Confidence: Speculative (depends on where PathfindingService ends a partial path)
- Where: studio/gates/pathfinding.luau:38-40, :44, :49.
- Scenario: The gate counts a target reached when the path's last waypoint is within 1 stud of it horizontally. gates.md notes ComputeAsync can report Success for a path that stops short. A path that ends on the floor directly above or below the goal (the main floor over a lower-floor target, the VIP ledge over the pit) has horizontal distance 0 and passes. A ComputeAsync error is dropped by the pcall with no warning, and the row then shows the path's default status as if it were a navmesh answer.
- Evidence:
  studio/gates/pathfinding.luau:38-40
  ```
  			pcall(function()
  				path:ComputeAsync(from, goal + lift)
  			end)
  ```
  studio/gates/pathfinding.luau:44 `				best = math.min(best, Vector2.new(e.X - goal.X, e.Z - goal.Z).Magnitude)`
- Fix direction: Also require the path to end within a step height of the goal vertically, and record the pcall's error text in the row.

### F14-17  run_suites.py's header says suites run "one after another"; they run in parallel
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: studio/gates/run_suites.py:2, :20.
- Scenario: The docstring's first line contradicts its own paragraph at line 20 (as does gates.md's "runs every offline suite in turn"). A reader debugging interference between suites is told there can't be any.
- Evidence:
  studio/gates/run_suites.py:2 `"""Runs every offline suite in the checkout, one after another from the repo root, by the command its own header gives.`
  studio/gates/run_suites.py:20 `Suites run in parallel, each suite process holding one slot of FULL_RUN_LOCK, the machine-wide pool of thread slots`
- Fix direction: Change line 2 to say the suites run in parallel on the machine pool.

## Coverage

### Scope 14


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/gates/clearances.luau | 970 | skimmed | Header, helpers (gap/span/above/floor), lines 1-80, 270-360 and the tail read in full; the per-zone probe blocks skimmed. It prints measures only; no verdict (F14-11). |
| studio/gates/joints.luau | 354 | full | EXEMPT/ACCEPT tables read; the geometry it calls (Kit.Joint.audit/coplanar, studio/build/Kit.luau 4860-4960) read for the `same` key (F14-10). |
| studio/gates/locks.luau | 65 | full | F14-11 |
| studio/gates/pathfinding.luau | 61 | full | F14-16 |
| studio/gates/kit_source.py | 123 | full | F14-14 |
| studio/gates/luau_bundle.py | 141 | full | No finding (long_string edge for text ending in `]=` noted, not reported). |
| studio/gates/machine_lock.py | 265 | full | F14-13 |
| studio/gates/mock_snapshot.py | 423 | full | No finding (digest skips script sources by design, documented). Known item: `--ref` uses the tree's mock list (b6.md). |
| studio/gates/run_suites.py | 283 | full | F14-08, F14-12, F14-17; discovery re-implemented in my own script over the export (no .git) to look for unreached test files: none found today. |
| studio/gates/tests/build_mock_test.py | 129 | full | No finding. |
| studio/gates/tests/circulation_build_test.py | 40 | full | No finding. |
| studio/gates/tests/code_quality_test.py | 1121 | full | F14-01..05, F14-08, F14-09 |
| studio/gates/tests/joints_mock_test.py | 26 | full | No finding (its .luau harness checks the report for FAIL). |
| studio/gates/tests/joints_test.py | 58 | full | F14-15 |
| studio/gates/tests/moon_test.py | 36 | full | No finding. |
| studio/gates/tests/prompt_text_test.py | 99 | full | F14-07 |
| studio/gates/tests/screen_text_test.py | 174 | full | F14-06 |
| studio/gates/tests/skyceiling_test.py | 48 | full | No finding. |
| studio/gates/code_quality_baseline.json | 660 | skimmed | Data: structure read (658 entries, 7 keys each, 563 strict, 0 too-complex), totals computed, a dozen entries checked against the files they record. |

##### Other files read for context
- studio/gates/tests/*.luau (13 files): header and ending of each (how they fail); joints_mock_test.luau in full; joints_test.luau base-Kit section.
- default.project.json (globIgnorePaths, mapped paths), selene.toml, stylua.toml, moonlight.yml (head), .gitignore.
- studio/build/Kit.luau: Joint.coplanar (4860-4960 and the `same` field), Kit.Lifts.WayWords, Kit prompt words (TableFormat, DeskAction, FeaturedText, TakeWord, Stars names), KitPalette require (line 47); studio/build/KitPalette.luau.
- Evidence sites for gate false negatives (other scopes, read only to prove what the gate misses): studio/player/client/{Mixer.client,HudText,ProfileState,Settings.client,HudChips}.luau, studio/services/ReplicatedStorage/DalbitFood/TableItems.luau, studio/npc/{LifeArrive,HostDesk,HouseRules,Kitchen}.luau, studio/npc/client/DeskPanel.client.luau, studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau, studio/context/Shops.luau (shopPrompt), studio/first/Loading.model.json, DalbitBars/tests/run.sh and the headers of the test files run_suites would not find by header.
- Repo-wide greps (in-scope .luau list of 658 files): suppression comments, `: any` forms, `type X = any`, wrapper getters, state comparisons, chained text-property sets, prompt word sites, `Instance.new(CLASS.X)`.

##### Known-items and spec docs read
- CLAUDE.md ("For everyone", "Gate tampering", luau-lsp, "Architecture map").
- docs/ops/rules.md (Values have one home, Code quality incl. "Analyze in batches" and "No working around the gate", Architecture patterns P1-P9, Screen UI).
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b6.md (all), docs/builders/b3.md (gate batching entry 305830c9), docs/reviews/machine-contention-2026-10-31.md (all), docs/ops/gates.md (all), docs/TOOLING.md (index only).
