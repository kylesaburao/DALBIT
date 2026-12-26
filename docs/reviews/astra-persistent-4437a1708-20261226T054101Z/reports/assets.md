# Assets review

Started 2026-12-26 05:42:56 UTC. Minimum finish 2026-12-26 06:27:56 UTC (+2700 seconds).
Assignment covers animations, meshes and asset pipelines at 4437a1708 on main. Offline review only.

## Investigation log and findings

**05:43:51 UTC** — Verified main and 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78 with `git rev-parse HEAD`, `git branch --show-current` and `git --no-optional-locks status --short --branch --untracked-files=no`. No tracked changes. Counted 470 assigned paths (19,677,276 bytes) with awk over inventory.tsv. Reviewed the operating and reviewer contracts, asset upload rules, brief 83 and the mesh runtime descriptions in Workspace.README §34. The initial mandatory keyword lookup ran in the same command that read the independent review instructions. I set aside its matches and did not open previous audit files or rollouts. Evidence below is from this checkout. In idfill, the duplicate-ID check does protect a blank request that collides with a previously claimed ID in the exact phase. The read-back path and dates behave differently. Remaining slices include generation and runtime parity, Luau paging, animation and legacy assets.

### ASSETS-01 | Medium | Confirmed | Bug | Studio mesh IDs can fill missing texture rows

**Asset matching.** `tools/rs/idfill/src/fill.rs:215-246`, `studio_step`, only skips `if entry.kind == MODEL`. It then runs `exact(assets, &entry.name, MODEL)` and `state.assign(index, &id, How::Studio)` before trying filtered candidates. `tools/rs/idfill/src/studio.rs:36-44` reads only `MeshPart.MeshId`. `tools/rs/idfill/src/run.rs:91-104` passes when `outcome.problems.is_empty()`. The contract restricts this fallback to Mesh uploads (`tools/rs/README.md:721-729`).

**Trace.** An Image named Alpha lacks an exact Image row, but a prior same-name Model exists in the account export. Even a unique filtered Image row `#####` is passed over while the entry is waiting (`fill.rs:299-307`). A normal second run with `Alpha<TAB>5001` from the snippet fills the **Image** with mesh ID 5001 and, with this single request, reports PASS. A missing Image should be matched as an Image or stay unresolved. This sends a wrong asset class to a texture slot. The existing Mesh-only read-back examples at `tools/rs/idfill/tests/fill.rs:212-248` exercise a successful fallback. This is a source-level reproduction, with no claim of a current production collision.

**Direction and regression.** Restrict the Model fallback to Mesh entries and exercise Image plus same-name Model with and without a valid filtered Image and read-back. Small change confined to idfill's type routing. Preserve the positive Mesh case.

### ASSETS-02 | Low | Confirmed | Bug | A newer dated re-upload still fails as ambiguous

**Creator CSV matching.** Brief 83 item 6 explicitly calls for latest Date Modified (`docs/prompts/83-tools-over-agents.md:33-35`). `tools/rs/idfill/src/csv.rs:19-28,51,69-73` stores only `name`, `id` and `kind`. `tools/rs/idfill/src/fill.rs:104-115,185-191`, `exact` and `exact_step`, collect distinct IDs and take `Problem::Ambiguous` for more than one. Model lookup has the same behavior at lines 225-229,257-261.

**Trace.** Use the five-column header in `tools/rs/idfill/tests/fixtures/export.csv:1` and two BanchanBowl Mesh rows with distinct IDs and dates 1795155684942 and 1795155684943. Both dates disappear during parse, reducing this to the exact ambiguous input in `tools/rs/idfill/tests/fill.rs:167-182`. A routine same-name replacement needs manual intervention despite a unique most recent row. This is an unimplemented specification item in the CSV workflow. The current automatic upload path can receive IDs directly.

**Direction and regression.** Carry optional modification dates through exact matching and prefer a unique latest ID. Test reversed row order and same-name Mesh versus Model. Small parser and matching change, retaining conservative handling for undated three-column exports and ties.


### ASSETS-03 | Medium | Confirmed | Reliability | Neither documented cosmetics spec input works in this checkout

**Cosmetics generation.** `tools/meshes/README.md:7-17` describes the default Git ref and `--local`. `tools/meshes/dump_specs.py:23,30-40,66-73` defaults to `DEFAULT_REF = "mb1-parts"`, opens the catalogue copy and calls Git before dumping. `git show mb1-parts:studio/build/Catalogue.luau` returned `fatal: invalid object name 'mb1-parts'.` here. Local input removes that dependency but `tools/meshes/dump_specs.luau:122-140` registers only `modules.Plan` and resolves requires with `assert(modules[m], "no module " .. tostring(m))`. `studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau:63` unconditionally requires `"./ProfileMeshRules"`.

**Reproduced.** To avoid even temporary files I fed the existing `dump_specs.luau` body to Luau over stdin, with its four string arguments in `dump_specs.py:37-48` order. I used Plan, stdout of `python3 -B studio/gates/kit_source.py`, ProfileParts and Catalogue, stripping final newlines. Luau returned `[string "offline"]:127: no module ./ProfileMeshRules`, through ProfileParts:63 and dump:140. This blocks creation of a fresh specs.json for `tools/meshes/build.py:32,74-79`, even with all four source files present. A Git ref may exist in another clone. The local failure depends only on checked-in code.

**Direction and regression.** Bind the default dump to a reproducible source revision and provide the real ProfileParts dependencies through the existing offline bundling convention. Verify a clean-checkout local and default dump both include equipped and premium entries. Medium work given frozen Python and transitive Luau dependencies. Re-run the batch-input check separately below.

### ASSETS-04 | Low | Confirmed | Bug | Whole cosmetics export still requests five retired item IDs

**Batch inputs.** `tools/meshes/export_all.sh:37-42` still includes `jade_tongs` in premium and `tongs_copper,tongs_gilt,tongs_moonstone,tongs_titanium` in shop-tongs. `studio/build/Catalogue.luau:537-559,1974-1984` defines the successor chopsticks and places the five old IDs only under `Catalogue.Retired`. The dump iterates `Catalogue.Parts` at `tools/meshes/dump_specs.luau:222-228`. `tools/meshes/build.py:51-57` loads the module and `tools/meshes/lib/ctx.py:21-32` does `specs["items"][frame_from or item_id]`. None of those five model modules sets ITEM_ID or FRAME_FROM.

**Trace.** With a spec from the current catalogue, the premium run reaches jade_tongs and fails the dictionary lookup. The subsequent four tongs also lack inputs if resumed later. This is independent of the loader error in ASSETS-03. The old entries in CatalogueMeshes have no uploaded tongs IDs. No broken live equipment inferred. Checked with `rg` over Catalogue, batch and model modules.

**Direction and regression.** Align active batches with current catalogue keys and keep any archival re-export tied to its own spec. Verify every requested, non-aliased item exists before starting Blender. Small batch-list change, with the risk of silently reusing tongs geometry for the successor sticks if a name-only remap is used.

**05:45:51 UTC** — `jq` and an in-memory Perl JSON/source comparison over `tools/meshes/ids.json`, `table_ids.json`, CatalogueMeshes and FoodMeshes found 217 populated cosmetic IDs plus 28 nulls, and 910 populated food IDs. Every populated ID appears in its own generated page, with no unknown IDs. All 91 populated cosmetic and 1,271 food mesh references matched the JSON value under the emitted mesh name. A repeated reference is expected for shared meshes and stages. Across files 14 swatch names overlap, 12 with distinct IDs, which is insufficient evidence of a wrong asset. These checks cannot establish remote asset content. For the local dump, the Luau CLI declined /dev/stdin as a file and its console truncated a large single argument. Streaming the same chunk in bounded strings through the console yielded the trace above. Next checks cover runtime template identity, staged mesh state and generator overrides.


### ASSETS-05 | Medium | Strong evidence | Reliability | Parallel table exports can lose each other's ID changes

**Shared ID registry.** Brief 72 permits four family jobs with different output folders (`docs/prompts/72-table-meshes.md:134-136`). For jobs that include `--export`, `tools/meshes/build_table.py:28,44,145-150` defaults all of them to one `"table_ids.json"` and calls `export.write_batch(a.out, a.ids)`. `tools/meshes/lib/export.py:206-217` loads the whole file, updates that copy with `ids.setdefault(r[0], None)`, then opens the original with `"w"` and rewrites it. The Rust launcher at `tools/rs/tablemeshes/src/blender.rs:61-69` allocates machine slots, with no serialization of this file.

**Interleaving.** A and B in one checkout with independent output folders both read map D. A writes D plus its new uploads, then B writes D plus B's. A's new upload names are absent although both batches finished. A read during truncate can also fail JSON decoding. Render-only runs and independent `--ids` files do not share this race. Confirmed by walking the two file operations and CLI defaults, without running Blender or writing IDs. Existing IDs survive a normal non-overlapping merge.

**Direction and regression.** Give the shared registry a single merge owner and atomically commit the merged result. Verify overlapping disjoint exports retain both sets and existing populated IDs. Moderate coordination across export and orchestration, with no need to serialize rendering.

### ASSETS-06 | Low | Confirmed | Bug | Nonadjacent repeated length IDs evade manifest validation

**Held meat length families.** `tools/rs/tablemeshes/src/generate/manifest.rs:232-247` promises a duplicate ID error. `lengths` sorts by `a.share.total_cmp(&b.share)` first and checks only `lengths.windows(2)`. The test at lines 411-413,435-445 changes the short ID to the mid ID, leaving adjacent duplicates.

**Trace.** In that FAMILY example, give the short (0.1) entry the **long** ID while retaining the other shares. Sorted IDs are long, mid, long. Neither adjacent comparison matches. The duplicate survives `item_node` at `tools/rs/tablemeshes/src/generate/mod.rs:291-298` and `studio/services/ReplicatedStorage/DalbitFood/FoodMeshRules.luau:301-315` selects the long geometry for a 0.1 share. This requires malformed regeneration input, and is not evidenced in the current dump.

**Direction and regression.** Check ID uniqueness independently of share ordering and exercise nonadjacent duplicates. Small validation-only change, preserving share sort and runtime tie policy.


**05:48:19 UTC** — Ran `luau <path>` directly on foodmeshkeys (8), foodmeshrules (24), mesh_cache (14), mesh_rules (27), meshes (468), cosmetic_meshes and food_mesh_templates. All seven passed. The last reports 594 templates, 572 SurfaceAppearances, zero incomplete items or finishes. In-memory read-only Luau queries over real FoodMeshes and FoodMeshRules found 100 items, 408 stages, 1,262 staged mesh references and 763 distinct placements. Another nine mesh references belong to five finishes. All 499 repeated placement keys had identical underlying fields and no duplicate within one stage. The 32 empty `b0` stages belong to exhausted held bites, consistent with `tools/rs/tablemeshes/src/dump/validate.rs:81-90`. All 20 liquid-bearing entries retained one full-height liquid per stage. Current data clears these leads. Pending work includes cross-batch identity, emitted page syntax, stage dump wiring, animation output and legacy Blender library internals.

### ASSETS-07 | Medium | Strong evidence | Reliability | Cross-batch reuse trusts a shared upload name without checking the geometry

**Shared meshes.** `docs/detail-notes/72/mesh-contract.md:67-69` requires shared names to have identical geometry and UVs. `tools/meshes/lib/table_export.py:85-102` emits `"geometry_hash": ghash`. `tools/meshes/lib/export.py:155-169` compares hashes inside one output root. But `earlier_names` at lines 195-203 reads only the upload name and batch directory from earlier TSVs. `write_upload_folder` at lines 225-234 executes `if name in done` then `continue`. The multi-directory consumer `tools/rs/tablemeshes/src/generate/manifest.rs:1-4,82-113,340-363` discards hashes and refuses only duplicate **item** IDs. `tools/rs/tablemeshes/src/generate/mod.rs:253-266` accepts both distinct items, indexing mesh IDs by upload name.

**Trace.** Export plate to A, then a plated recipe after a HousePlate UV adjustment to B, with A in `--uploaded`. The two single-root assertions cannot compare the two hashes. B still lists the file as reused and both items receive A's mesh ID even if the new atlas needs the changed UVs. An offline Luau query over `FoodMeshRules.uploads` found 56 names used by multiple current items, including HousePlate in 16 and BanchanBowl in five. Their emitted sizes agree. The absent export directories make it impossible to establish a present UV mismatch. The risk is on mixed-version regeneration.

**Direction and regression.** Check shared-name identity across all manifest roots before treating a prior upload as reusable. Exercise two otherwise valid, differently keyed items with equal and unequal geometry hashes, allowing distinct maps on identical UVs. Moderate change, dependent on carrying provenance from prior batches.


### ASSETS-08 | Medium | Confirmed | Bug | Building an empty table glass restores the hidden liquid's opacity

**Food mesh and table-client integration.** `studio/services/ServerScriptService/DalbitFood/Setting.luau:829-833` adds each place's SojuGlass with `[E.FillAttribute] = 0`. In `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:20435-20441,20462-20478`, fill0 includes ShotGlassLiquid as Liquid with `transparency = 0`. This is a fill handle. It should be hidden by setFill at zero. `studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau:62-72` explicitly assigns `fill.Transparency = if fraction <= 0 then 1 else 0` and leaves a positive minimum height.

**Trace.** With the template present, `studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau:303-319` builds the glass through `dressed`. `studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau:379-380,467-471` saves its unfilled material's transparency as T0, restages, then calls setFill, correctly hiding the liquid. But `studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:149-165,220-223` runs `nextStage(rec, FoodMeshModels.restage(model :: Model, attrs))` on every meshed build. The second restage executes even though the glass has no timer. In FoodMeshModels lines 492-504 and 521-533, `p.Transparency = if on then shownOf(p) else HIDDEN` restores T0 = 0 on the active fill0 Liquid. Nothing calls setFill again. A newly created or rebuilt empty glass now retains an opaque thin liquid surface. An in-place update to empty stays correctly hidden because FoodRecipes lines 293-299 perform setFill last.

**Verification and direction.** Confirmed the selected stage and resolved transparency in the checked-in page via a Luau query. Visibility in a rendered scene is unverified. `studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.luau:864-869` exercises the update order only. Preserve fill as final owner of liquid visibility when deriving any next stage time. Regress build, rebuild and update at zero, plus a simmer timer. Small client integration change, with risk to timer scheduling if the call is simply removed.

**05:50:24 UTC** — Executed `tools/meshes/dump_table_specs.luau` against the actual mock prefix in `studio/gates/tests/build_mock_test.luau` and the module set from `tools/rs/tablemeshes/src/dump/bundle.rs`, streamed over Luau stdin to avoid writing the Rust wrapper's temporary files. Parsed its TABLEMESHES_JSON line with jq. The raw mock produced 100 items, 408 stages and 15,189 piece records across stages. Compared normalized stage names and amounts, lengths, nested model keys and all 132 selector records with a direct Luau read of FoodMeshes. All 232 grouped item and selector rows matched to the writer's six-decimal convention. This ran the dump body, not the Rust CLI or its validators. No data drift found for those fields. Checking constructor churn and generator edge cases next.


### ASSETS-09 | Medium | Confirmed | Performance | A ready meat platter still constructs hundreds of parts for immediate destruction

**Food generator and client integration.** `studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:136-155,208-223,401` checks `FoodMeshModels.ready`, selects `def.full` for a meshed entry at any distance and builds it on each client receiving the entry. `studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau:380-388` calls `FoodModels.meatPlate(..., T.PlatePieces, opts)` before `dressed`. `studio/services/ReplicatedStorage/DalbitFood/FoodDishes.luau:84-109` builds the stone and every piece's procedural meat. `studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau:416-437,453-472` walks and destroys all non-kept BaseParts, retaining tint metadata and pivots before cloning the placements.

**Cost evidence.** The actual dump body in `tools/meshes/dump_table_specs.luau:625-633` runs the same full constructor. Its seed-1 thick beef and pork fixtures each produced 210 visible part records at n4. The checked-in `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:5059,6071` read through FoodMeshRules gives empty keep lists and 21 distinct placements for each. The interim 210 instances per matching fixture are all discarded. Work scales with new and rebuilt plated entries times clients that build them. This is not every frame, and changes in distance alone do not rebuild meshed records. No measured time or FPS delta.

**Direction and measurement.** For ready meshes, obtain pivots, nested piece models and raw tints without allocating the discardable geometry. Count constructor and destruction calls and compare entry-build time for identical seeded platters, retaining full detail at distance and the procedural fallback for absent templates. Moderate complexity. Verify n4 to n0, recolouring, placement and selection against the existing constructors.


### ASSETS-10 | Low | Confirmed | Performance | FoodMeshes formatting rebuilds each nested subtree for every expanded parent

**Rust mesh generation.** `tools/rs/tablemeshes/src/generate/render.rs:93-105,111-124` runs `let line = flat(node)?` before deciding whether to expand a table. `flat` recursively formats every field, collects owned strings in a vector and joins them even when the result cannot fit. Expanded tables then call `render(v, ...)` independently for every child. `tools/rs/tablemeshes/src/generate/mod.rs:343-357,394-402` pays this before detecting an unchanged module.

**Cost evidence.** The 716,753-byte FoodMeshes page nests mesh IDs six levels deep in expanded tables (items, item, stages, stage, meshes, mesh). `awk` over the ITEMS span at `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:39-24020` found all 1,262 mesh-ID lines at that depth. The control flow therefore quotes these 1,262 values seven times apiece, 8,834 conversions per generation, even before counting their names, maps or numbers. Duplicate leaf conversions scale with references × expanded depth. This is an offline cost, without wall-clock measurements.

**Direction and measurement.** Bound the flat attempt by remaining width or reuse measured fragments, preserving the generator's deliberately different whitespace decisions. Compare emitted bytes, formatting call counts and generation-only time on unchanged production manifests. Low to moderate complexity with a byte-parity risk.

**05:52:12 UTC** — Checked tablemeshes generation, fixtures and CLI, and compared all pairs among the current dump's 132 selectors for compatible constraints with equal weights between different items. No such ties. The Rust dump and render paths have independent validation and ordering concerns. `tablemeshes/tests/blender.rs` exercises a fake that writes a header, so the default spec source and missing catalogue keys are outside that fixture. No Cargo run because it would write build trees and fixtures. Moving to Luau page packing and reader semantics, then the animation and Blender source families.


**05:54:15 UTC** — A host context compaction interrupted the audit between the first Luau page inventory and the source checks below. Resumed on the same clock and report. I checked the cosmetics generator against the documented multi-root command, the actual 57-entry page, its tests and the plan that clears an omitted folder. The current checked-in page is populated. This failure concerns a subsequent regeneration.

### ASSETS-11 | Medium | Confirmed | Reliability | A mistyped cosmetics batch path silently removes valid templates on the next build

**Cosmetics generator and Edit build.** `tools/meshes/README.md:44-48` specifies one repeated `--out` per batch. In `tools/meshes/gen_catalogue_meshes.py:161-168,187-193` the default `os.walk(out)` skips a missing or unreadable directory. The only aggregate guard is `assert items`. Supplying one good batch and one misspelled path still overwrites the entire catalogue. Supplying stale and fresh copies of a manifest also silently assigns the last one at `items[m["item"]] = m["meshes"]`.

**Evidence and impact.** `studio/services/ReplicatedStorage/DalbitProfile/tests/meshes.luau:66-81` checks only entries that remain. `studio/build/Build/CosmeticMeshPlan.luau:77-81` interprets omitted IDs as removals. `studio/build/Build/CosmeticMeshes.luau:140-145,182-197` then calls `clear` on those IDs and destroys the matching folders, forcing fallback parts. Static trace only. This requires a further authorized Edit build and would be visible in a reviewed source diff.

**Direction and verification.** Validate each requested input root and reject conflicting IDs with both source paths before opening the output. The table pipeline's `tools/rs/tablemeshes/src/generate/manifest.rs:339-368` already checks duplicates. Exercise good + absent, good + unreadable and two copies of the same item, asserting preservation of the old module on errors. Low complexity. Retain deliberate removals and multi-root batch ordering.


### ASSETS-12 | Low | Confirmed | Bug | Valid typed table keys can shadow a page helper or each other

**Luau pages.** `tools/rs/luaupage/src/pageset.rs:208-219,226-242,250-255` derives a local by lowercasing each typed key's first character. `tools/rs/luaupage/src/page.rs:128-157,162-178` writes the paging function and then these locals. `tools/rs/luaupage/src/layout.rs:262,282-291` emits the fixed call `join(...)` but only checks each name with `is_bare`. Distinct keys `Grid` and `grid` now both refer to the last local. A typed table called `Join` shadows the function when the module crosses the page cap. The reader at `tools/rs/luaupage/src/parse.rs:291` and `resolve.rs:118` still dispatches the builtin join by name and can accept output which fails in Luau.

**Evidence and scope.** Direct Luau stdin evaluation of the resulting local bindings gave 4 for Grid after assigning 3 then 4 to grid, and “attempt to call a table value” after binding a table to join. I checked the current context plan type declarations. None currently collides. The generator API accepts typed extras from `tools/rs/seoul-core/src/assemble/mod.rs:158-184`. Existing `tools/rs/luaupage/tests/paging.rs:90,167` uses only one typed key.

**Direction and verification.** Detect generated identifier collisions before rendering or allocate distinct locals deterministically. Cover both key pairs and a Join table with enough rows to force paging, comparing runtime results to the reader. Low complexity. Keep currently safe names byte-identical.


### ASSETS-13 | Medium | Confirmed | Performance | The Towers page join rebuilds the same element index hundreds of times

**Luau pages and Rust reader.** `tools/rs/luaupage/src/rejoin.rs:125-147,183-190` creates one record per element in `homes()` for every anchor and again for each page with links for a joined list. `studio/context/SeoulPlanTowers.luau:420-442,478-486,501-527,2512` contains the resulting code and calls. In Rust `tools/rs/luaupage/src/resolve.rs:119-127,155-159` re-parses the same shift spec per expression. `tools/rs/luaupage/src/rejoin.rs:370-381,428-438,460-483,524-534` re-collects the page views and builds the same sorted lookup per anchor. It does cache the lookup for linked pages within one rejoin call. The row lists are cloned by `tools/rs/luaupage/src/value.rs:217-219`.

**Frequency and measured scope.** A read-only Luau enumeration of all 26 Towers modules found 2,737 elements, 11,907 strings and 23 nonempty link lists, all Models. The entry has 224 anchor calls excluding the function declaration and 21 rejoin calls. One fresh entry load therefore visits and constructs 2,737 × (224 + 23) = 676,039 Luau home records. Rust resolves 2,737 × (224 + 1) = 615,825 element records. The repeated work scales with elements times references. A fresh Luau CLI require took 0.497 s including page compilation and loading. This single sample does not isolate lookup time or measure Studio. Paid per uncached module load or Rust read, outside gameplay frames.

**Direction and measurement.** Reuse the views, spec and home lookup within each immutable page set or resolution, retaining no global cache. Compare cold-load samples and allocation counts with the same complete Towers data and check exact link and anchor output parity. Moderate complexity. The emitted function text and parser's exact-source contract must change together.

**05:56:04 UTC** — Traced page byte packing, header inclusion, typed locals, joins and page readers through `tools/rs/luaupage/src/{pack,pageset,page,resolve,rejoin}.rs` and the grouped Seoul generator. A real Luau require confirmed the same aggregate 95,567 parts, 2,771 models, 2,737 elements and 11,907 strings as a per-page read. All 2,582 stored links have positive source rows within their own page list and index 1. `Assembly::new` validates foreign rows when encoding the full section and `seoul-facades/src/page/extras.rs:84-93` checks first-model existence for anchors. Checking malformed input handling separately from current data.


### ASSETS-14 | Low | Confirmed | Reliability | A malformed link can rewrite a previous page or point into the wrong element

**Grouped page reader.** `tools/rs/luaupage/src/rejoin.rs:8-10,443-456,484-509` describes 1-based positions. The link takes `usize::try_from` of its row, accepting zero, then indexes `first + row - 1` into *all* output. The first page can underflow with overflow checks enabled. Later pages instead overwrite the previous page's last row. Target lookup `base + first + index - 1` checks the home and first-column existence but never checks the index against that element's own range. The emitted join at `rejoin.rs:138-144,183-190` has the same cross-page arithmetic.

**Verification.** Trace the two-page input at `tools/rs/luaupage/tests/rejoin.rs:83-106`. Replacing the page-2 Models link with `{0, 2, 5, 2}` makes `first = 2`, targets zero-based row 1 and sets page 1's second model's parent to itself. Alternatively, `{1, 2, 5, 3}` resolves model 3 of a two-model element to page 2's first model. The missing-element test at lines 195-210 does not cover either case. This is an invalid-input path in independently read or stale pages. Whole-section encoding (`tools/rs/seoul-core/src/assemble/mod.rs:107-111`) ordinarily validates foreign references and the current Towers source rows were in range.

**Direction and verification.** Check source coordinates in the current page and bound target offsets by the named element's actual extent before applying them. Cover zero, empty target and spill into the next element in both reader and generated Luau. Moderate complexity. Preserve spans where empty elements share the next first index.


**05:56:54 UTC** — Coverage ledger begins. D follows a data path or behavior through this file, S samples a contract, fixture or selected functions and M applies a specified mechanical check only. The ledger records assigned paths once. Cross-boundary evidence is named in findings and progress. Confirmed the actual 224 anchor calls independently by counting assignment expressions. Pending Luau work includes remaining grammar, formatting, encoding and tests.

```
D tools/meshes/README.md
D tools/meshes/build.py
D tools/meshes/build_table.py
D tools/meshes/dump_specs.luau
D tools/meshes/dump_specs.py
D tools/meshes/dump_table_specs.luau
D tools/meshes/export_all.sh
D tools/meshes/gen_catalogue_meshes.py
D tools/meshes/ids.json
S tools/meshes/items/jade_tongs.py
S tools/meshes/items/tongs_copper.py
S tools/meshes/items/tongs_gilt.py
S tools/meshes/items/tongs_moonstone.py
S tools/meshes/items/tongs_titanium.py
D tools/meshes/lib/ctx.py
D tools/meshes/lib/export.py
D tools/meshes/lib/table_export.py
D tools/meshes/table_ids.json
D tools/rs/idfill/Cargo.toml
D tools/rs/idfill/src/cli.rs
D tools/rs/idfill/src/csv.rs
D tools/rs/idfill/src/error.rs
D tools/rs/idfill/src/fill.rs
D tools/rs/idfill/src/lib.rs
D tools/rs/idfill/src/list.rs
D tools/rs/idfill/src/main.rs
D tools/rs/idfill/src/run.rs
D tools/rs/idfill/src/studio.rs
D tools/rs/idfill/tests/fill.rs
D tools/rs/idfill/tests/fixtures/export.csv
D tools/rs/idfill/tests/fixtures/list.md
D tools/rs/idfill/tests/fixtures/list.tsv
S tools/rs/idfill/tests/wrapper_test.rs
D tools/rs/luaupage/src/lib.rs
D tools/rs/luaupage/src/pack.rs
D tools/rs/luaupage/src/page.rs
D tools/rs/luaupage/src/pageset.rs
D tools/rs/luaupage/src/rejoin.rs
D tools/rs/luaupage/src/resolve.rs
D tools/rs/luaupage/tests/rejoin.rs
D tools/rs/tablemeshes/Cargo.toml
D tools/rs/tablemeshes/src/blender.rs
D tools/rs/tablemeshes/src/cli.rs
D tools/rs/tablemeshes/src/dump/bundle.rs
D tools/rs/tablemeshes/src/dump/canon.rs
D tools/rs/tablemeshes/src/dump/mod.rs
D tools/rs/tablemeshes/src/dump/validate.rs
D tools/rs/tablemeshes/src/generate/ids.rs
D tools/rs/tablemeshes/src/generate/manifest.rs
D tools/rs/tablemeshes/src/generate/mod.rs
D tools/rs/tablemeshes/src/generate/render.rs
D tools/rs/tablemeshes/src/lib.rs
D tools/rs/tablemeshes/src/main.rs
S tools/rs/tablemeshes/tests/blender.rs
S tools/rs/tablemeshes/tests/dump.rs
S tools/rs/tablemeshes/tests/fixtures/chopsticks_manifest.json
S tools/rs/tablemeshes/tests/fixtures/complete.luau
S tools/rs/tablemeshes/tests/fixtures/glass_manifest.json
S tools/rs/tablemeshes/tests/generate.rs
```


**05:57:59 UTC** — Completed the remaining Luau page source walkthrough and sampled the standalone roundtrip, StyLua, width-sweep, paging and real-pages tests. Rejected the union writer lead because `types.rs:17-18` explicitly excludes union layout and `tests/roundtrip.rs:247-257` locks the error. Byte-exact join imports are also intentional. Inspected all ten reference-image headers with `file` for readable image signatures and dimensions only. Opened the animation orchestrator, output mapping and Kit inputs. It has direct output writes and an import-time temporary DJ bundle. Only pure read paths will run.

```
M reference-images/concrete-nook.jpg
M reference-images/enclosed-room.jpeg
M reference-images/kitchen-zone.jpg
M reference-images/nightclub-concentric-layout.png
M reference-images/open-lounge.jpg
M reference-images/pan-pacific-orchard-sky-garden.png
M reference-images/sky-garden-lit-ceiling-art.png
M reference-images/transfer-slab-tower-construction.png
M reference-images/umbra-dense-speakeasy.jpg
M reference-images/wall-lounge.jpeg
S tools/rs/luaupage/Cargo.toml
D tools/rs/luaupage/src/encode.rs
S tools/rs/luaupage/src/error.rs
D tools/rs/luaupage/src/header.rs
D tools/rs/luaupage/src/layout.rs
D tools/rs/luaupage/src/lex.rs
D tools/rs/luaupage/src/number.rs
D tools/rs/luaupage/src/parse.rs
D tools/rs/luaupage/src/parse_table.rs
S tools/rs/luaupage/src/parse_type.rs
D tools/rs/luaupage/src/text.rs
D tools/rs/luaupage/src/types.rs
D tools/rs/luaupage/src/value.rs
S tools/rs/luaupage/tests/common/mod.rs
S tools/rs/luaupage/tests/paging.rs
S tools/rs/luaupage/tests/real_pages.rs
S tools/rs/luaupage/tests/roundtrip.rs
S tools/rs/luaupage/tests/stylua.rs
```


### ASSETS-15 | Low | Confirmed | Quality | Two checked-in animations differ from their generator at the pinned Python version

**Animation authoring.** `studio/anim/build_anims.py:12-21` designates the builders as the source of generated XML. With Python 3.15.2 (`.python-version:1`), I invoked the existing builder functions and `studio/anim/anims/emit.py:38-40,81-117,120-134` in memory, comparing encoded bytes to the tracked files. Among 118 non-DJ animations, 116 matched. Two mismatches reproduced in isolation.

**Specific drift.** `studio/anim/anims/sets/portraits.py:70-72,105-106,127-149` solves a hand to the headphone cup. `studio/anim/out/portraits/PortraitHeadphoneHand.rbxmx:76,364` stores RightUpperArm R00 0.443193 while the builder returns 0.44726. Eighteen rotation entries differ, maximum absolute delta 0.004168. For `studio/anim/anims/sets/hardstyle.py:196` the single difference in `studio/anim/out/Hardstyle/Glowsticks.rbxmx:826` is 0.212672 versus 0.212673. Even an unrelated regeneration would touch these tracked upload inputs. The latter is one unit at serialization precision. I have no evidence of a visible fault, a specific platform cause or the state of uploaded clips.

**Direction and verification.** Establish the canonical environment or accepted tolerance for generated rotations and a read-only drift check. Compare two clean regenerations, separating rounded changes from contact or pose changes, and verify the headphone contact on both before accepting refreshed bytes. Moderate complexity around IK and numeric portability. No re-upload is implied.

**06:00:27 UTC** — All tracked XML files parsed via `xmllint --nonet --noout`. An independent XML::LibXML read found 150 distinct names matching filenames, one sequence per file, 1,114 strictly increasing keyframes within sequences starting at 0, 13,809 pose records with consistent parent names and no repeated referents within a file. Every one of the 79 loops closes exactly at emitted precision. Largest matrix orthogonality residual 0.000001554 and determinant residual 0.000001573 rounded upward. Only marker was OverarmThrow Release at 0.45 s. An initial optional XML::Twig lookup failed, XML::LibXML was available. The alternate 3.14 interpreter could not import the full rig without its dependencies. No installation attempted. Next verifying the 32 DJ animations, runtime IDs, coverage of fixtures and source metadata.


**06:00:45 UTC** — The animation ledger marks non-DJ XML with both structural analysis and direct comparison to the existing in-memory generator as S. The two differing clips received individual component-by-component traces. No XML, source, or test file was written.

```
S studio/anim/anims/__init__.py
D studio/anim/anims/emit.py
D studio/anim/anims/sources.py
S studio/anim/out/ArmSway.rbxmx
S studio/anim/out/Bounce.rbxmx
S studio/anim/out/Bow.rbxmx
S studio/anim/out/CarryTray.rbxmx
S studio/anim/out/Celeb/AutographSign.rbxmx
S studio/anim/out/Celeb/CartLadle.rbxmx
S studio/anim/out/Celeb/CartPour.rbxmx
S studio/anim/out/Celeb/CartWipe.rbxmx
S studio/anim/out/Celeb/FanCheer.rbxmx
S studio/anim/out/Celeb/GlassHold.rbxmx
S studio/anim/out/Celeb/GuardScan.rbxmx
S studio/anim/out/Celeb/PaparazziShoot.rbxmx
S studio/anim/out/Celeb/PhotoPose.rbxmx
S studio/anim/out/Celeb/StarWave.rbxmx
S studio/anim/out/Chat.rbxmx
S studio/anim/out/Cook.rbxmx
S studio/anim/out/Dining/ChaserRelief.rbxmx
S studio/anim/out/Dining/FeedTablemate.rbxmx
S studio/anim/out/Dining/HiccupHop.rbxmx
S studio/anim/out/Dining/SpoonStew.rbxmx
S studio/anim/out/Dining/Swig.rbxmx
S studio/anim/out/Dining/SwigL.rbxmx
S studio/anim/out/Dining/TipsySway.rbxmx
S studio/anim/out/Dining/ToastRaise.rbxmx
S studio/anim/out/Dining/ToastRaiseL.rbxmx
S studio/anim/out/Dining/WobblyWalk.rbxmx
S studio/anim/out/DjDecks.rbxmx
S studio/anim/out/DjHandsUp.rbxmx
S studio/anim/out/DjHeadphone.rbxmx
S studio/anim/out/DjPoint.rbxmx
S studio/anim/out/DjWave.rbxmx
S studio/anim/out/Drink.rbxmx
S studio/anim/out/Eat.rbxmx
S studio/anim/out/FistPump.rbxmx
S studio/anim/out/Food/BurnLaugh.rbxmx
S studio/anim/out/Food/CheckPresent.rbxmx
S studio/anim/out/Food/ChopsticksPick.rbxmx
S studio/anim/out/Food/FanSmoke.rbxmx
S studio/anim/out/Food/FirstBiteNod.rbxmx
S studio/anim/out/Food/GrateSwap.rbxmx
S studio/anim/out/Food/LiftLoad.rbxmx
S studio/anim/out/Food/LiftUnload.rbxmx
S studio/anim/out/Food/PlateClear.rbxmx
S studio/anim/out/Food/PourTwoHanded.rbxmx
S studio/anim/out/Food/ScissorsCut.rbxmx
S studio/anim/out/Food/SsamWrap.rbxmx
S studio/anim/out/Food/TongsFlip.rbxmx
S studio/anim/out/Food/TongsPlace.rbxmx
S studio/anim/out/Food/TraySetDown.rbxmx
S studio/anim/out/Grill.rbxmx
S studio/anim/out/HandsUpWave.rbxmx
S studio/anim/out/Hardstyle/BerlinSway.rbxmx
S studio/anim/out/Hardstyle/CuttingShapes.rbxmx
D studio/anim/out/Hardstyle/Glowsticks.rbxmx
S studio/anim/out/Hardstyle/Hakken.rbxmx
S studio/anim/out/Hardstyle/Jacking.rbxmx
S studio/anim/out/Hardstyle/Jumpstyle.rbxmx
S studio/anim/out/Hardstyle/JumpstyleMirror.rbxmx
S studio/anim/out/Hardstyle/RunningMan.rbxmx
S studio/anim/out/Hardstyle/Stomp.rbxmx
S studio/anim/out/Hardstyle/TStep.rbxmx
S studio/anim/out/Jump.rbxmx
S studio/anim/out/Laugh.rbxmx
S studio/anim/out/Pour.rbxmx
S studio/anim/out/Shop/CapFlick.rbxmx
S studio/anim/out/Shop/CheersToAll.rbxmx
S studio/anim/out/Shop/DeepBow.rbxmx
S studio/anim/out/Shop/FingerHeart.rbxmx
S studio/anim/out/Shop/HardstyleKick.rbxmx
S studio/anim/out/Shop/HeelTurn.rbxmx
S studio/anim/out/Shop/ShuffleKick.rbxmx
S studio/anim/out/Shop/SteelStomp.rbxmx
S studio/anim/out/Shop/Tutting.rbxmx
S studio/anim/out/Shop/Waacking.rbxmx
S studio/anim/out/Shuffle.rbxmx
S studio/anim/out/Spin.rbxmx
S studio/anim/out/Tablet.rbxmx
S studio/anim/out/Toast.rbxmx
S studio/anim/out/TwoStep.rbxmx
S studio/anim/out/eating/DoubleNod.rbxmx
S studio/anim/out/eating/GentleTap.rbxmx
S studio/anim/out/eating/GentleTapL.rbxmx
S studio/anim/out/eating/LeanIn.rbxmx
S studio/anim/out/eating/PourAssist.rbxmx
S studio/anim/out/eating/PourAssistL.rbxmx
S studio/anim/out/eating/SettleBack.rbxmx
S studio/anim/out/eating/SideShake.rbxmx
S studio/anim/out/eating/SideTilt.rbxmx
S studio/anim/out/eating/SlowNod.rbxmx
S studio/anim/out/eating/SlowSigh.rbxmx
S studio/anim/out/eating/TurnAside.rbxmx
S studio/anim/out/features34/GriddleFlip.rbxmx
S studio/anim/out/features34/GuitarStrum.rbxmx
S studio/anim/out/features34/HandOverHeadWalk.rbxmx
S studio/anim/out/features34/OverarmThrow.rbxmx
S studio/anim/out/features34/SeatArmOverBack.rbxmx
S studio/anim/out/features34/SeatChinRest.rbxmx
S studio/anim/out/features34/SeatCrossLegs.rbxmx
S studio/anim/out/features34/SeatLeanBack.rbxmx
S studio/anim/out/features34/UmbrellaWalk.rbxmx
S studio/anim/out/portraits/PortraitArmsCrossed.rbxmx
S studio/anim/out/portraits/PortraitCheekV.rbxmx
S studio/anim/out/portraits/PortraitChinRest.rbxmx
S studio/anim/out/portraits/PortraitFingerHeart.rbxmx
S studio/anim/out/portraits/PortraitHandOnHip.rbxmx
D studio/anim/out/portraits/PortraitHeadphoneHand.rbxmx
S studio/anim/out/portraits/PortraitHeadsetFist.rbxmx
S studio/anim/out/portraits/PortraitHeartOverhead.rbxmx
S studio/anim/out/portraits/PortraitHeldWave.rbxmx
S studio/anim/out/portraits/PortraitHelmetCarry.rbxmx
S studio/anim/out/portraits/PortraitLookBack.rbxmx
S studio/anim/out/premium/FireworkCheers.rbxmx
S studio/anim/out/premium/Float.rbxmx
S studio/anim/out/premium/SkyStep.rbxmx
S studio/anim/out/tools/HoldFoodChest.rbxmx
S studio/anim/out/tools/HoldFoodChestLeft.rbxmx
S studio/anim/out/work/WorkPoint.rbxmx
S studio/anim/out/work/WorkShake.rbxmx
S studio/anim/rojo-check.project.json
```


### ASSETS-16 | Low | Confirmed | Quality | The upload checklist sends owners toward populated IDs and omits unfilled work slots

**Animation handoff.** `studio/anim/README.md:481-485,503-506` says the five off-gear animations, Dining and eating IDs are zero, features34 and portraits await upload, and “every other file is uploaded, its id in Kit”. Yet `studio/build/Kit.luau:6877-6881,15502` has all five and a headphone portrait ID. `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:222-231,239-250` has positive IDs for all ten Dining and twelve eating clips. OverarmThrow has a positive ID and matching 0.45 s release at `studio/club/client/ClubThrowFlight.luau:25-30`. In the other direction `studio/services/ReplicatedStorage/DalbitWork/WorkGearConfig.luau:23,67,166,212,221,301` uses separate optional slots for WorkShake and WorkPoint, both empty. `docs/prompts/61-monetization.md:498` identifies them as upload-batch members.

**Impact and evidence.** An owner using this procedure to prepare the next upload can duplicate existing registrations while skipping two unpopulated slots. There is also a contradictory eating count of 16 in `studio/anim/build_anims.py:9-10` against 12 entries at `studio/anim/anims/sets/eating.py:155-168` and on disk. Positive IDs establish configured ownership only. Remote availability and intentional upload timing are outside this offline review.

**Direction and verification.** Route the checklist to each owning ID table and derive outstanding names from current entries with the FILE_NAMES exceptions. Compare the list with the checked-in clip inventory and distinguish intentionally pending IDs from missing code. Low complexity. Verify registration externally before any owner action.

**06:02:00 UTC** — Verified the pinned Python 3.15.2 and NumPy 2.5.4 versions. Streamed the existing `luau_bundle.bundle_text` output for `studio/anim/gear_points.luau` under Luau, then supplied that JSON from stdin in place of the import-time subprocess in an in-memory copy of dj.py. All 32 DJ builder results (2,304,045 bytes) and both DanceBeats and DjGearTimes match the tracked files. Existing check_gear reported no errors. Worst calculated contact miss 0.048453 studs for 0.05 tolerance, largest stretch 0.943762 arm lengths rounded up. GearOnce, HardCycle and BounceSkip matched the loop metadata. No temporary bundle, generation command, Studio or uploads.


**06:02:16 UTC** — DJ XML coverage includes gear-data loading, structural queries, direct emission parity and the existing gear/contact checks. Reviewed the eating and portrait ownership tables against Kit and the mapped output names.

```
D studio/anim/anims/sets/dances.py
D studio/anim/anims/sets/dj.py
D studio/anim/anims/sets/eating.py
D studio/anim/anims/sets/portraits.py
D studio/anim/gear_points.luau
S studio/anim/out/DJ/DjgCueA.rbxmx
S studio/anim/out/DJ/DjgCueB.rbxmx
S studio/anim/out/DJ/DjgDropBass.rbxmx
S studio/anim/out/DJ/DjgDropFilter.rbxmx
S studio/anim/out/DJ/DjgDropSlamA.rbxmx
S studio/anim/out/DJ/DjgDropSlamB.rbxmx
S studio/anim/out/DJ/DjgEqSwapA.rbxmx
S studio/anim/out/DJ/DjgEqSwapB.rbxmx
S studio/anim/out/DJ/DjgFaderA.rbxmx
S studio/anim/out/DJ/DjgFaderB.rbxmx
S studio/anim/out/DJ/DjgFilter.rbxmx
S studio/anim/out/DJ/DjgGroove.rbxmx
S studio/anim/out/DJ/DjgHandsUp.rbxmx
S studio/anim/out/DJ/DjgJogFindA.rbxmx
S studio/anim/out/DJ/DjgJogFindB.rbxmx
S studio/anim/out/DJ/DjgLoad.rbxmx
S studio/anim/out/DJ/DjgMixCueA.rbxmx
S studio/anim/out/DJ/DjgMixCueB.rbxmx
S studio/anim/out/DJ/DjgNudgeA.rbxmx
S studio/anim/out/DJ/DjgNudgeB.rbxmx
S studio/anim/out/DJ/DjgPhonesUp.rbxmx
S studio/anim/out/DJ/DjgPlayA.rbxmx
S studio/anim/out/DJ/DjgPlayB.rbxmx
S studio/anim/out/DJ/DjgPoint.rbxmx
S studio/anim/out/DJ/DjgPrepJogA.rbxmx
S studio/anim/out/DJ/DjgPrepJogB.rbxmx
S studio/anim/out/DJ/DjgPrepLaptop.rbxmx
S studio/anim/out/DJ/DjgPrepPhonesN.rbxmx
S studio/anim/out/DJ/DjgPrepPhonesS.rbxmx
S studio/anim/out/DJ/DjgRide.rbxmx
S studio/anim/out/DJ/DjgSway.rbxmx
S studio/anim/out/DJ/DjgWave.rbxmx
```


### ASSETS-17 | Low | Confirmed | Bug | Named contact sheets fail for 46 generated animations

**Animation review tooling.** `studio/anim/render_sheets.py:4-9,133-152,197-200` promises a sheet for “any named animation”. The direct dispatch handles dances, shop emotes, premium, DJ and Celeb, then blindly indexes `B.RESTAURANT_ANIMATIONS[name]`. `studio/anim/build_anims.py:61,99-113` constructs that final map from only NPC and food. For example `--out <folder> HiccupHop` reaches a KeyError before rendering even though `studio/anim/anims/sets/dining.py:269-280` registers it.

**Verification.** Compared the actual builder registries with the names in those dispatch branches. The 32 DJ clips are handled. Among the remaining 118, exactly 46 are excluded (Dining 10, eating 12, features34 9, portraits 11, tools 2, work 2). This blocks those sheets and aborts later named clips in the same run. I inspected the lookup without running the PNG writer.

**Direction and regression.** Source sheet lookup from shared registry entries with the actual keyed limbs and body type, including tools' standing and seated builders. Check name resolution for every logical name and a useful unknown-name error. Moderate complexity. Preserve DJ hit and contact metadata, existing explicit-name behavior and FILE_NAMES aliases.


### ASSETS-18 | Low | Strong evidence | Reliability | The clearance checker assumes easing only retimes poses even when the root and legs differ

**Animation fit.** `studio/anim/anims/rig.py:419-420,474-479,492-493` samples one common parameter for every joint (“easing only retimes it”). In `studio/anim/anims/sets/eclipse.py:117-121`, Spin's root moves down 0.25 studs between t=1 and 1.25 with Linear root easing and Cubic limbs. `studio/anim/anims/emit.py:62,102-107` writes the different curves, confirmed by style tokens 0 and 3 at `studio/anim/out/Spin.rbxmx:611-626,703-706,730-733`. Relative root and joint progress changes the pose itself. HeelTurn has a similar mixed interval at `studio/anim/anims/sets/shop.py:151-157`.

**Verification and impact.** The existing `rig.check` on Spin passes. At its own sample u=0.25, `rig.interpolate`, `fk` and `sole` give floor clearance −0.010493 studs. Treating the legs as ordinary cubic in-out (4u³ here) and root as linear gives −0.050186. At 5/15 of this 15-frame interval it gives −0.053397, past the 0.05 slack at `rig.py:71`. This is a sensitivity calculation. Roblox's exact legacy cubic interpolation and any visually noticeable penetration remain unverified. The checker never evaluates the differing rates.

**Direction and regression.** Sample each joint with its own emitted easing or require uniform easing in intervals where root translation and leg pose both change. Verify a mixed Spin interval against measured motion and retain a same-ease control. Moderate complexity around Roblox easing semantics and six-decimal serialization.


### ASSETS-19 | Medium | Confirmed | Reliability | Animation validation failures still replace the mapped clips and timing modules

**Build outputs.** If a dance moves off its beat or a DJ misses a contact, `studio/anim/anims/sets/dances.py:123-135` and `studio/anim/anims/sets/dj.py:767-790` set `failed |= bool(errs)` and still call `write_animation`. `studio/anim/anims/emit.py:131-134` opens the final path in write mode. The DJ worker also replaces DjGearTimes. `studio/anim/build_anims.py:144-155` runs all workers even when set checks failed, writes DanceBeats whenever the beat keys exist and exits nonzero *after* the writes. `anims/npc.py:261-275` and `anims/sets/features34.py:295-315` have the same behavior.

**Impact and verification.** A changed validly named keyframe that fails a clearance check leaves the failed XML at the path mapped by `default.project.json:29-30`. The timing data travels separately via line 92. A thrown exception in another process can also leave a partial batch with stale timing metadata. This is a failed authoring-run path, with no claim that Studio published anything. Verified by control flow, without starting the writer.

**Direction and regression.** Collect outputs, validate the full batch and only then replace changed destinations. Check that an invalid pose and a worker exception preserve all previous bytes, while a successful rerun emits the same data. Moderate complexity with memory and interprocess transfer costs. Preserve set order and Rojo-owned paths.

**06:04:27 UTC** — In memory, ran the rig's self_test and portrait star checks plus the applicable existing whole-body, NPC, celeb, stride, beat and seated-tool check functions over the 118 non-DJ outputs. All returned zero errors. The seated and standing food-tool solves emit byte-identical keyed limbs. The 50 NPC animation keys match the relevant registries and their 37 Once flags match non-looping clips. Premium's exclusion from the live lists is specified by `docs/prompts/61-monetization.md:150-154`, so I rejected that lead. I did not execute the authoring entry point or image writer.


### ASSETS-20 | Low | Confirmed | Performance | Four animation inputs and a portrait check reopen every Kit file separately

**Generator input cost.** `studio/anim/anims/npc.py:26-30` and `studio/anim/anims/sets/dining.py:25-30` request constants one at a time. `studio/anim/anims/sources.py:25-47` reads the whole plan per plan constant and invokes `kit_text()` for each Kit value. `anims/sets/portraits.py:156-161` then reads Kit again. `studio/gates/kit_source.py:60-63,81-89,104-106` opens, decodes and combines 26 files per call.

**Measurement.** A read-only cProfile of importing dining and portraits and calling star_checks recorded 130 Kit source reads, five kit_text calls taking 0.031 seconds cumulatively, and ten repo_text calls taking 0.002 seconds. Kit text is 1,315,561 bytes and the plan 303,403. That is 7,992,871 redundant bytes read and decoded versus one source snapshot per input. This measures those functions in one process, without the independent gear bundle. Cost recurs per authoring invocation and scales with input size times constant count. Timing is modest and filesystem cache affects it.

**Direction and verification.** Reuse immutable input text within one generator invocation, preserving fresh reads for subsequent runs and retaining exact-one-match checks. Compare profile counts and output bytes on the same input. Low complexity with a small memory cost. Avoid global stale caches in a process reused for other revisions.


**06:05:34 UTC** — Ran the remaining existing rig and beat checks for all 32 DJ builders with the same gear stream. All returned zero errors. Captured the input call profile, traced the shared arm cache, sampled NumPy clearance and the NPC furniture assumptions, and reviewed the emission and sheet paths. Completion of animation coverage here includes offline data and source behavior only. Unverified are uploads, avatar proportions, live easing, visual quality and assigned permissions. Proceeding to Blender libraries and the family-specific scripts.

```
S studio/anim/README.md
S studio/anim/anims/clearance.py
D studio/anim/anims/npc.py
D studio/anim/anims/rig.py
S studio/anim/anims/sets/__init__.py
D studio/anim/anims/sets/celeb.py
D studio/anim/anims/sets/dining.py
D studio/anim/anims/sets/eclipse.py
D studio/anim/anims/sets/features34.py
S studio/anim/anims/sets/food.py
D studio/anim/anims/sets/hardstyle.py
D studio/anim/anims/sets/premium.py
S studio/anim/anims/sets/restaurant.py
D studio/anim/anims/sets/shop.py
D studio/anim/anims/sets/tools.py
D studio/anim/anims/sets/work.py
D studio/anim/build_anims.py
D studio/anim/render_sheets.py
```


### ASSETS-21 | Medium | Confirmed | Performance | Table texture baking runs Cycles for maps nobody requests on those meshes

**Atlas export.** `tools/meshes/lib/atlas.py:189-219` computes the union of requested map kinds, then calls `_bake_into(o, kind, size, ...)` on every mesh for every kind. This invokes `bpy.ops.object.bake` at lines 145-149. `tools/meshes/lib/table_export.py:57-67` only assigns the individual object's requested maps, so whole passes are spent filling unreferenced islands.

**Cost evidence.** `tools/meshes/table/plated_pine_cloud_tea_set.py:196-228` asks for normal maps on five cookies only, with colour alone on the cup, sprig, seven tea stages and six leavings. The checked-in entry at `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:16496` and `tools/meshes/table_ids.json` yield 20 distinct consumers of PineTeaSetColor and five of PineTeaSetNormal. This results in 15 unused normal bakes out of 40 colour/normal bakes at each export. Across the current item/atlas groups, counting each mesh name once per item and excluding swatches, I count 124 unused mesh/map combinations of 1,552 implied by the per-set union. That is a projection from the generated mappings, excluding coverage and alpha passes. No Blender runtime measurement.

**Direction and measurement.** Bake only meshes requesting that map, retaining corresponding masks and margin precedence. Compare Cycles invocation counts, process time and final sampling at island borders and mips on mixed-map atlases. Moderate complexity. Unreferenced pixels may still affect edge filtering, so check that explicitly.

### ASSETS-22 | Medium | Confirmed | Performance | One atlas holds a full float image per mesh until the final composite

**Atlas memory.** `tools/meshes/lib/atlas.py:63-67,200-217` retains `layers.append(px)` with RGBA float32 data for every mesh plus two Boolean masks per mesh. It keeps the entire set to apply rims first and cores second. `tools/meshes/build_table.py:27,94-106` defaults to a 1,024-square map, with item overrides. Even the universally requested colour map in the 20-mesh tea example at `tools/meshes/table/plated_pine_cloud_tea_set.py:196-228` needs 20 × 16 MiB of layers, 16 MiB of output and 40 MiB for both sets of masks. That is 376 MiB of live array payload before Blender, transient copies or the scene. The footprint scales with mesh count times the square of the side, per parallel Blender process. Calculated bytes, no measured peak RSS.

**Direction and measurement.** Keep a union of occupied core pixels and composite one layer at a time, allowing rim writes only outside the union and preserving overlapping-island order. Compare pixel output and peak resident memory on tea, glass alpha and custom UV cases. Moderate complexity. An extra mask pass or a compact per-island store trades time for memory.


**06:07:45 UTC** — AST metadata inspection covered every cosmetic and food Python module. All 157 production entry points have a build callable accepting ctx, and the 100 table and 57 cosmetic IDs exactly match their respective generated data. That compares against CatalogueMeshes, with the separate current-spec issue for tongs recorded above. The 41 underscored helpers and samples are included in the AST pass. I cross-linked the table mesh map IDs to upload names and checked the tea set's map requests against the atlas logic. Rejected a swatch name collision lead because bake.py quantizes both the name and pixel value to the same percentage. Ledger here closes the completed library, tea and structurally reviewed piece/morsel wrappers. Further tracing of high-traffic family helpers, the fixture, preview and FBX behavior follows.

```
D tools/meshes/lib/atlas.py
D tools/meshes/lib/bake.py
D tools/meshes/lib/table_ctx.py
M tools/meshes/table/morsel_black_sesame_moon.py
M tools/meshes/table/morsel_blackout_chocolate.py
M tools/meshes/table/morsel_cloudline_bingsu.py
M tools/meshes/table/morsel_cube.py
M tools/meshes/table/morsel_default.py
M tools/meshes/table/morsel_doenjang_jjigae.py
M tools/meshes/table/morsel_garlic.py
M tools/meshes/table/morsel_gyeran_jjim.py
M tools/meshes/table/morsel_haemul_pajeon.py
M tools/meshes/table/morsel_heap.py
M tools/meshes/table/morsel_hotteok.py
M tools/meshes/table/morsel_japchae.py
M tools/meshes/table/morsel_kimchi_fried_rice.py
M tools/meshes/table/morsel_kimchi_jjigae.py
M tools/meshes/table/morsel_leaf.py
M tools/meshes/table/morsel_midnight_naengmyeon.py
M tools/meshes/table/morsel_pine_cloud_tea_set.py
M tools/meshes/table/morsel_sprout.py
M tools/meshes/table/morsel_stage_corn_dogs.py
M tools/meshes/table/morsel_steamed_rice.py
M tools/meshes/table/piece_thick_beef_long.py
M tools/meshes/table/piece_thick_beef_mid.py
M tools/meshes/table/piece_thick_beef_short.py
M tools/meshes/table/piece_thick_pork_long.py
M tools/meshes/table/piece_thick_pork_mid.py
M tools/meshes/table/piece_thick_pork_short.py
M tools/meshes/table/piece_thin_beef_long.py
M tools/meshes/table/piece_thin_beef_mid.py
M tools/meshes/table/piece_thin_beef_short.py
D tools/meshes/table/plated_pine_cloud_tea_set.py
```


### ASSETS-23 | Medium | Confirmed | Reliability | Failed FBX read-back still reaches upload lists, IDs and table generation

**Mesh export acceptance.** `tools/meshes/lib/table_export.py:94-102,152-154` computes `reimport_ok` by comparing the FBX box error with `tools/meshes/lib/export.py:22` (0.001 studs). `tools/meshes/build_table.py:107-110,149-154` prints false and still calls write_batch, populates the upload folder and prints DONE. `tools/rs/tablemeshes/src/blender.rs:66-72` forwards the process status. The Rust `MeshEntry` at `tools/rs/tablemeshes/src/generate/manifest.rs:82-113` ignores the diagnostic. No later rejection of a false read-back appears in the table path.

**Guard and impact.** In cosmetics the direct writer also persists the result at `tools/meshes/build.py:96-106` before `tools/meshes/export_all.sh:24-31` stops on a matching log line. That wrapper protects subsequent groups in this invocation. Starting at a later batch, however, treats the failed folder as earlier input at lines 17-22. A materially mis-scaled FBX with valid names can therefore be listed, uploaded and reused. `tools/rs/tablemeshes/tests/blender.rs:123-163` verifies only wrapper termination in one cosmetics run.

**Direction and verification.** Reject a failed read-back before committing batch metadata or marking files uploadable, including when reading a stale manifest with a recorded false value. Check a mismatched box, a successful box and a later resume, preserving earlier valid outputs. Moderate complexity. Preserve diagnostic exports for inspection and account for older manifests without the optional fields.

### ASSETS-24 | Low | Confirmed | Reliability | Reusing an upload directory leaves files that the new list excludes

**Flat upload handoff.** `tools/meshes/README.md:32-33,132-134` and `tools/meshes/lib/export.py:221-239` specify a folder containing exactly the current files. `os.makedirs(upload_dir, exist_ok=True)` keeps existing contents and only copies or skips. `tools/meshes/export_all.sh:9-10,20-22` reuses a stable upload path even with a fresh export root. After an initial run that includes a swatch, rerun with `--uploaded` pointing to a batch already supplying that swatch. The second list moves it to “earlier” and the old PNG is still in the directory. Similarly, a renamed mesh leaves an old FBX.

**Impact and direction.** Selecting the folder contents can submit omitted or duplicate files. This is visible by tracing the skip before copy and the overwrite of the two list files alone. Reject a nonempty destination with conflicting managed contents or stage and validate a clean snapshot, protecting unrelated user files. Verify the directory/file-list set on two sequential runs with additions, removals and newly inherited uploads. Low to moderate complexity. Preserve owner-filled IDs and avoid destructive blanket cleanup.


### ASSETS-25 | Low | Confirmed | Bug | The baked tablet preview drops its screen and three rows

**Blender preview fidelity.** `tools/meshes/table/tablet.py:96-100` keeps Screen and ScreenRow visible and the Tablet slab hidden. Raw rendering calls the builder first. `tools/meshes/build_table.py:116-125` instead creates a fresh TableCtx in baked mode and reads the manifest without restoring its keep list before `stage_refs(ctx)`. The list starts empty at `tools/meshes/lib/table_ctx.py:69`. `tools/meshes/lib/table_render.py:108-129,210-224` therefore marks none of the references as visible in the top mesh row.

**Verification and impact.** The real table dump contains one Screen and three ScreenRow pieces in tablet/full. `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:21907-21909` and `FoodMeshModels.luau:422-429` preserve all four in the game. The baked sheet used for judging at `tools/meshes/README.md:135-136` lacks all four in its mesh view, potentially prompting an unnecessary geometry change. Confirmed by input and control flow. No Blender image was generated.

**Direction and regression.** Feed the manifest's keep data into baked stage references. Compare raw, baked and runtime selections by part name and path, including repeated rows and the hidden slab. Low complexity. Preserve hidden datums such as tray boards and stew attachment parts.


### ASSETS-26 | Low | Confirmed | Bug | The burnt cooking strip understates sear darkening

The meat preview in `tools/meshes/lib/table_render.py:241-251,292-302,320-331` (`tone_looks`) uses `_lerp(tone, sear["rgb"], sear["Mix"])` for the staged sear tint. Both raw and baked sheet paths in `tools/meshes/build_table.py:88-91,126-129` use this preview. At stage boundaries the reference should match the runtime tint input. The consumer `studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau:308-315` paints via `FoodTone.part`. Its sibling `FoodTone.luau:68-74,90-91` adds `(1 - s.Mix) * charred` to the base mix.

Using the current class and sear values exported by `tools/meshes/dump_table_specs.luau:1144-1150`, burnt starts at position 3 with To 2 and four stages. The runtime mix is 0.65 against the sheet's 0.30. For burnt beef this gives RGB inputs 32.30/28.15/26.10 in play versus 38.60/31.30/28.20 on the sheet. The same calculation for pork yields 35.80/30.25/27.15 versus 45.60/35.50/30.30. The dump has 42 sear meshes across 12 items. This is a difference in tint inputs that can mislead art review, with no claim about the final appearance in either renderer. Export the boundary tints through the existing tone logic or mirror the charred term and compare all stage inputs, including burnt, for both classes. Small change with a dependency on position indexing and a risk of changing opacity if conflated with the sear fade.


**06:11:49 UTC** — Host context compaction briefly interrupted the cooking-sheet comparison. Recovered that check from the exported values, cross-checked the client call sites and recorded the burnt-stage discrepancy. I also checked read-back failures through to upload preparation, stale files, and tablet raw versus baked presentation. The earlier stage base mix still matches where charred is zero. Remaining work includes shared geometry, high-use family constructors, and the sample fixture.

```
D tools/meshes/lib/fit.py
D tools/meshes/lib/frames.py
D tools/meshes/lib/materials.py
D tools/meshes/lib/reference.py
D tools/meshes/lib/render.py
D tools/meshes/lib/table_render.py
D tools/meshes/table/tablet.py
```


**Timestamp correction** — The 06:11:49 entry above was flushed at 06:11:45 UTC per the shell clock. No other changes to that entry.

### ASSETS-27 | Low | Strong evidence | Bug | The inside of a mushroom bite gets no area on its texture map

`tools/meshes/table/_held.py:285-300,411-418` builds the four corners of a bitten rim at `[b, a, n + a, n + b]`, then gives them UVs `[tuple(pb), tuple(pa), tuple(pa), tuple(pb)]` in the cut-material slot. Both triangles have zero UV area, even with nonzero slice thickness. `tools/meshes/table/_mushroom.py:163-187` explicitly supplies the separate procedural `"Inside"` colour and relief. In the current dump the b1 stage of mushroom_slice is 1/2 left. `tools/meshes/table/mushroom_slice.py:15-26` gives it the shared atlas, and `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:10427` names the result KingOysterSliceB1. The same cut layout feeds `tools/meshes/table/_lettuce.py:201-209,350-370`.

The sheet has a UV layer already, so `tools/meshes/lib/bake.py:60-63` returns and `tools/meshes/lib/atlas.py:48-60` only scales and packs the islands. Those operations preserve collapse to a line. Deliberately reusing the skin's edge for uncut rims is documented at the top of _held.py. The dedicated inside should have texels of its own instead of sampling that edge. The degeneracy is provable from the repeated coordinates. The exact appearance on a Roblox mesh remains unverified. Allocate a strip for the cut while preserving the paint attribute. Compare UV area for each non-flat cut face, following `tools/meshes/table/_morsel.py:590-607` (`complete_uv`), then inspect the baked cut with a distinct inside material. Small to medium because reallocation can move other islands or change geometry hashes. Keep the shared unbitten upload stable.


**06:14:05 UTC** — The fixture’s stages and piece keys match its sample modules, which README designates as throwaway proofs. Rejected a shared mushroom transform mismatch because mushroom_plate._lay fixes the first yaw at zero. An apparent duplicate-material undo issue is also unsubstantiated for these pieces because _held.to_object appends only slots actually used. Current table dump comparison found no deltas between named finishes and resolved colours, and no two different unnamed finishes sharing a rounded key in the same item. Checked the cut-face branch and followed it through UV packing. Next tracing other shared dishes, kit and cosmetics.

```
M tools/meshes/lib/__init__.py
D tools/meshes/lib/geometry.py
M tools/meshes/table/__init__.py
D tools/meshes/table/_bite.py
S tools/meshes/table/_fixture.json
D tools/meshes/table/_held.py
S tools/meshes/table/_lettuce.py
S tools/meshes/table/_morsel.py
D tools/meshes/table/_mushroom.py
S tools/meshes/table/_sample_bowl.py
S tools/meshes/table/_sample_glass.py
S tools/meshes/table/_sample_meat.py
S tools/meshes/table/_stew.py
D tools/meshes/table/lettuce_leaf.py
D tools/meshes/table/lettuce_wrap.py
D tools/meshes/table/mushroom_plate.py
D tools/meshes/table/mushroom_slice.py
```


### ASSETS-28 | Low | Confirmed | Performance | Meat export computes the entire surface's normals for each separate label

In `tools/meshes/table/_meat.py:919-929`, `meshes` constructs one stage with `md = build_stage(...)`, then calls `to_object(prefix + lname, md, label)` for each present label. `to_object` at lines 832-850 creates a temporary BMesh from **all** positions and faces, calls `bm.normal_update()`, copies all normals into NumPy and frees the BMesh before filtering by label. The complete surface is needed for consistent shading at the partition, but the input geometry is unchanged across those calls. The output at lines 860-870 uses only the subset of normals for that label.

To bound the repeated work, I grouped the current FoodMeshes rows for meat_* and piece_* by item and mesh prefix before TopLean, TopFat, BottomLean or BottomFat. All 24 groups across 15 items have four labels. That means 96 full surface normal calculations for 24 distinct item-stage inputs per pass, excluding separate sear and juice surfaces. Both render and export rebuild those inputs (`tools/meshes/build_table.py:74-75,94-96,143-146`). Extra cost scales with each stage's vertices and face corners times the extra labels. These are call counts, with no timing or game performance claim.

Compute one full normal array per stage and reuse it for its label subsets. Small change, retaining that array for the duration of each group. Keep the separately offset sear input independent. Count whole-surface BMesh builds and time a representative strip, plated and held export, comparing custom vertex normals as well as shape and UV output.


### ASSETS-29 | Low | Confirmed | Quality | Paired cosmetics duplicate the geometry algorithms that have to stay in sync

Both glasses build paths call `parts += _sides(ctx, pieces)` in `tools/meshes/items/face_round_tinted.py:132-133` and `tools/meshes/items/starlight_shades.py:130-131`. Comparing parsed Python function bodies without location fields or docstrings shows identical `rounded_rect`, `tube`, `_bridge` and `_sides` routines at lines 186-308 and 150-272 respectively. The repeated tube alone spans 50 lines. For example, its vertical-direction fallback in the main ring construction (round tinted lines 208-211) differs from its unguarded tip calculation (223-225), and both copies independently build tapered temples at 301 and 265. Changes to that geometry must reach each copy. A similar pair in `tools/meshes/items/hand_brass_fan.py:68-132,168-196` and `tools/meshes/items/neon_fan.py:67-131,169-215` repeats the bodies of `_to_object`, `_outline`, `_slat` and `_rivet` including slat construction for the ribs.

These are distinct assets with their own measurements and finishes, but a change to how a hinge is placed or a rib is capped has multiple owners and can diverge silently on the other export. No current invalid temple direction is alleged. Keep one implementation of the common geometry per family with design values passed explicitly when the frozen tooling is next ported or otherwise authorized to change. Small to medium complexity. Verify equal vertex positions, normals, UVs and name-to-finish assignments against both family members before and after, since shared code that captures one member's globals would alter the other.


**06:16:30 UTC** — Traced strip versus plate stage selection, first-plate transforms, normal partitioning and sear maps. Rejected a discarded-stage cost for strips because each current strip sets BITTEN to false. The banchan scripts use their generated noise draws and preserve the same pieces’ UVs as the pile shrinks. Current stew variants call the shared builder. Verified soju’s single liquid upload against FoodRecipes’ flair substitution. Inspected AST-equivalent geometry routines and actual call sites for the two glasses and fans. Remaining sampling covers other vessels, plated and setting scripts and cosmetic families.

```
S tools/meshes/items/face_round_tinted.py
S tools/meshes/items/hand_brass_fan.py
S tools/meshes/items/neon_fan.py
S tools/meshes/items/starlight_shades.py
S tools/meshes/table/_banchan.py
S tools/meshes/table/_banchan_kinds.py
S tools/meshes/table/_banchan_look.py
S tools/meshes/table/_field.py
S tools/meshes/table/_kit.py
D tools/meshes/table/_meat.py
S tools/meshes/table/_meat_look.py
S tools/meshes/table/_stone.py
S tools/meshes/table/banchan_cube.py
S tools/meshes/table/banchan_heap.py
S tools/meshes/table/banchan_leaf.py
S tools/meshes/table/banchan_sprout.py
D tools/meshes/table/meat_plate_thick_beef.py
D tools/meshes/table/meat_plate_thick_pork.py
D tools/meshes/table/meat_plate_thin_beef.py
D tools/meshes/table/meat_thick_beef.py
D tools/meshes/table/meat_thick_pork.py
D tools/meshes/table/meat_thin_beef.py
D tools/meshes/table/soju_glass.py
S tools/meshes/table/stew_doenjang_jjigae.py
S tools/meshes/table/stew_gyeran_jjim.py
S tools/meshes/table/stew_kimchi_jjigae.py
```


### ASSETS-30 | Low | Confirmed | Quality | Hand-authored plate stages have no check for an additional portion

The plate count belongs to `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1304-1306`, currently six. `tools/meshes/dump_table_specs.luau:485-500,687` emits p<count> through p0. The current data fits, but the generator only checks one direction of that contract. `tools/meshes/table/plated_default.py:49-56,99-109,152` emits food via `for stage, s in STAGES.items()` for p6 to p1 and an explicit p0. See also `tools/meshes/table/plated_steamed_rice.py:30,53-56,97`, `plated_japchae.py:78,168`, `plated_kimchi_fried_rice.py:87,250` and `plated_midnight_naengmyeon.py:76,175` in the same directory. `tools/meshes/lib/table_ctx.py:181-183` verifies the stages supplied by a builder exist, with no check for a stage the food builder forgot.

Trace an individual plated_default export with an added p7. All its named stages would still exist, but only the plate from `tools/meshes/table/_plated.py:201-214` would be tagged for p7. `tools/meshes/lib/table_export.py:119-132` emits that vessel alone and `tools/rs/tablemeshes/src/generate/manifest.rs:214-229` checks references, all valid here. A full dish could therefore appear empty before the first portion is taken. This is a maintenance hazard when changing Kit, with no missing portion in the current dump. A full batch including the tea set has a separate length check at `tools/meshes/table/plated_pine_cloud_tea_set.py:198-201`.

Require authored plate stages including p0 to match the dump’s stages for each affected builder. Verify both a missing row and an extra row fail before baking. Small and local if restricted to these plates. A general requirement that every stage contain food would reject deliberately empty held stages.


**06:19:02 UTC** — Compared 73 statically resolvable piece, path or stage references across 17 table modules with the current Luau dump. No missing exact names among those checks. Rechecked staged drink height and the empty-stage handle against the runtime setFill order. Verified the lit soda’s variant uses its own SlimGlass uploads and the glass and rocks drink film variants separate their shared and unique names. Current plated stages agree with Kit. Documented an unguarded future portion increase. This closes the remaining table ledger. Mechanical coverage includes AST and call summaries, without full interior modelling review. Next focusing on remaining cosmetics and consistency checks.

```
S tools/meshes/table/_bottles.py
S tools/meshes/table/_glass_look.py
S tools/meshes/table/_glassware.py
S tools/meshes/table/_plated.py
S tools/meshes/table/_plated_food.py
S tools/meshes/table/_plated_parts.py
S tools/meshes/table/_setting.py
S tools/meshes/table/_shade.py
S tools/meshes/table/_solids.py
S tools/meshes/table/_stew_plated.py
S tools/meshes/table/_vessels.py
S tools/meshes/table/beer_glass.py
S tools/meshes/table/beer_glass_somaek.py
S tools/meshes/table/brass_bowl.py
S tools/meshes/table/brass_kettle.py
S tools/meshes/table/brown_bottle.py
S tools/meshes/table/coupe.py
S tools/meshes/table/coupe_gramophone.py
S tools/meshes/table/garlic_dish.py
S tools/meshes/table/gift_card.py
S tools/meshes/table/held_chopsticks.py
S tools/meshes/table/held_scissors.py
S tools/meshes/table/highball_glass.py
S tools/meshes/table/highball_glass_blue_hour.py
S tools/meshes/table/plate.py
M tools/meshes/table/plated_black_sesame_moon.py
S tools/meshes/table/plated_blackout_chocolate.py
M tools/meshes/table/plated_cloudline_bingsu.py
S tools/meshes/table/plated_default.py
S tools/meshes/table/plated_doenjang_jjigae.py
S tools/meshes/table/plated_gyeran_jjim.py
M tools/meshes/table/plated_haemul_pajeon.py
M tools/meshes/table/plated_hotteok.py
S tools/meshes/table/plated_japchae.py
S tools/meshes/table/plated_kimchi_fried_rice.py
S tools/meshes/table/plated_kimchi_jjigae.py
S tools/meshes/table/plated_midnight_naengmyeon.py
M tools/meshes/table/plated_stage_corn_dogs.py
S tools/meshes/table/plated_steamed_rice.py
S tools/meshes/table/prop_bottle_brown.py
S tools/meshes/table/prop_bottle_soju.py
S tools/meshes/table/prop_chopstick_rest.py
S tools/meshes/table/prop_chopsticks.py
S tools/meshes/table/prop_tumbler.py
S tools/meshes/table/prop_utensil_box.py
S tools/meshes/table/rocks_glass.py
S tools/meshes/table/rocks_glass_oxblood_negroni.py
S tools/meshes/table/rocks_glass_walnut_smoke.py
S tools/meshes/table/scrap_dish.py
S tools/meshes/table/setting_basket.py
S tools/meshes/table/setting_dish.py
S tools/meshes/table/setting_tools.py
S tools/meshes/table/setting_utensils.py
S tools/meshes/table/soju_bottle.py
S tools/meshes/table/spill.py
S tools/meshes/table/stem_glass.py
S tools/meshes/table/tall_glass.py
S tools/meshes/table/tall_glass_lightstick_soda.py
S tools/meshes/table/tea_cup.py
S tools/meshes/table/teapot.py
S tools/meshes/table/tray.py
S tools/meshes/table/water_bottle.py
```


### ASSETS-31 | Low | Confirmed | Reliability | An empty cosmetic export counts as a ready template and suppresses its parts

`tools/meshes/build.py:60-66,88-97` accepts an empty builder result in an export-only run. `tools/meshes/lib/export.py:103-109,145-150` also skips every parts-only object and writes the resulting `meshes` array. `tools/meshes/gen_catalogue_meshes.py:161-178,187-192` tests `assert items`, allowing an item with zero meshes. Its footer at lines 72-84 returns that list from `completeList`. This should leave the ordinary parts visible, consistent with `studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau:2-9`.

Instead, `studio/build/Build/CosmeticMeshes.luau:99-115,119-136,198-207` accepts zero children for zero meshes, stamps the empty folder and can replace an existing one with it. In `studio/services/ReplicatedStorage/DalbitProfile/`, `ProfileMeshes.luau:44-50,59-78` and `ProfileMeshCache.luau:46-59` accept empty lists. `ProfileParts.luau:523-536,550-557,582-605` uses an empty placed list instead of falling back to the item's ordinary pieces, producing no wearable parts.

I called the existing `CatalogueMeshes.luau:1295-1308` helper with an empty table and passed the result to `ProfileMeshRules.luau:91-101` with unit 1. Both returned non-nil lists of length zero, with no placement error. I found no such empty entry in the checked-in active data. Reject empty per-item lists before replacing generated output and treat them as incomplete on read. Add the empty-list case beside the missing-ID cases in `tests/meshes.luau:47-59` in the profile folder and check the parts fallback. Small change, keeping omitted and deliberately incomplete entries on their existing fallback path.


### ASSETS-32 | Medium | Confirmed | Bug | A poured cosmetic coupe shows the house shot's liquid down around its stem

A player equipping `cup_gold_rim_coupe` gets the place Cup’s FlairId via `studio/services/ServerScriptService/DalbitFood/Setting.luau:829-833,840-866`. The cup’s own liquid is meant to follow the pour (`studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:265-266,290`). `tools/meshes/items/cup_gold_rim_coupe.py:41-43,66-67` shapes that fill to its bowl, and `studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau:246-254` supplies GoldRimCoupeFill. The same profile folder's `ProfileParts.luau:624-640` sets its name and FullH/RelCF and starts it hidden.

The table recipe instead preserves the direct house fill via `p.Name ~= FoodModels.PART.Liquid` and nests the cup under the house model, in `studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau:303-324`. Its `fills` at 293-299 calls `FoodDrinks.luau:62-80` on the parent. `model:FindFirstChild(PART.Liquid)` and the direct-child rider loop both miss the nested cup fill. The house liquid becomes visible and the cup-specific one stays hidden. Retaining the drink as described in `docs/detail-notes/72/mesh-contract.md:46-47` currently also retains the wrong shape.

The full house liquid in `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:20523-20539` has vertical centre 0.08388 and height 0.09775, so spans approximately 0.035–0.133 studs. The coupe liquid in `studio/build/Catalogue.luau:476-500` starts at 0.79 and is 0.18 tall in units of `studio/services/ReplicatedStorage/DalbitShared/Kit.luau:4761` (0.15 studs), spanning 0.1185–0.1455. Even the base of the coupe bowl sits at 0.65 × 0.15 = 0.0975. The house liquid spans most of the stem. Geometry and selection were checked offline, with no screenshot claim. This occurs at positive fill independently of ASSETS-08.

Use the worn cup’s fill geometry and pose when present, keeping a single active pour target and the current drink's look. Medium complexity because restaging expects a direct child and flair changes can rebuild a partly filled glass. Extend `studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau:885-909` beyond empty flair construction to exercise the table recipe, assert the correct fill position at full and hidden at zero, and cover parts fallback and a cup change.


**06:22:18 UTC** — Compared catalogue item IDs, current effect finishes and liquid flags with CatalogueMeshes using Luau. Each active part effect had a corresponding mesh finish. The five retired tongs are absent from active specs and their successors currently have no template, so fallback remains important. For the four FRAME_FROM modules the current same-slot anchors and units still agree with the chosen sibling. A direct Luau check reproduced empty-list acceptance. Traced all seven custom cup declarations, including the coupe, through the actual model and pour calls. Correction to the previous update, the soda variant’s distinct prefix is TallSlimGlass and the base is SlimGlass. Remaining work is cosmetics kit, dependency and final evidence checks.

```
S tools/meshes/items/_cup_kit.py
S tools/meshes/items/chopsticks_najeon.py
S tools/meshes/items/cup_brass_soju.py
S tools/meshes/items/cup_celadon_makgeolli.py
S tools/meshes/items/cup_crystal_tumbler.py
D tools/meshes/items/cup_gold_rim_coupe.py
S tools/meshes/items/cup_onggi_shot.py
S tools/meshes/items/cup_smoke_glass_soju.py
S tools/meshes/items/gold_moon_cup.py
S tools/meshes/items/hand_mugunghwa_bouquet.py
S tools/meshes/items/head_gat_2100.py
S tools/meshes/items/pocket_norigae_charm.py
```


**ASSETS-32 follow-through** — The player’s pour updates `world.setFill(r.glass, s.glassFill)` at `studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:398-414`. The same directory’s `EatHeldModel.luau:167-192,288-297` writes the table entry, builds held copies using the same full recipe and looks up only a direct Liquid. `studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:190-205` delegates changed Fill to the recipe. `studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau:19-27` registers ProfileParts without a fill adapter. A Luau query of all seven CUP specs found all seven full liquid spans differ from the house. The coupe is the clearest case.

### ASSETS-33 | Low | Confirmed | Reliability | Prefilled rows bypass the guarantee that one asset ID is never reused

`tools/rs/README.md:725-735` says an ID already in the list is “kept and never used twice”. `tools/rs/idfill/src/list.rs:111-123` accepts every nonempty ID verbatim. `tools/rs/idfill/src/fill.rs:151-156,185-208` reserves each using `state.claimed.insert(id.clone(), index)`, discards any previous claimant, and matches only blank entries against the raw string. `tools/rs/idfill/src/run.rs:92-99` derives success solely from outstanding problems.

Consider resuming a two-row list with Old holding `rbxassetid://123` and New blank. A matching CSV Mesh row named New with ID 123 does not collide with the stored string, so it is assigned even though the same asset is now used twice. The prefix is familiar from `tools/rs/idfill/src/studio.rs:54-67`, which strips it, and `tools/rs/tablemeshes/src/generate/ids.rs:28-34`, which accepts it. Even two prefilled rows both spelling the same bare digits overwrite each other in the claim map and are both skipped by matching. This is a direct branch trace, without running the writing CLI. It can mask a bad partially hand-filled list as a successful match. Validate and canonicalize reservations before matching and report prior duplicates while preserving the supplied cells. Small, with compatibility risk for arbitrary existing notes in the ID column. Cover duplicate bare IDs and mixed-prefix reservations beside the existing cases in `tools/rs/idfill/tests/fill.rs`.


### ASSETS-34 | Low | Confirmed | Quality | The two mesh generators disagree on what constitutes a usable ID

`tools/rs/tablemeshes/src/generate/ids.rs:14-34,44-54` accepts numeric or textual IDs, recognizes the asset prefix and treats an empty string as missing. The equivalent `asset` function in `tools/meshes/gen_catalogue_meshes.py:114-116,137-149` uses `ASSET_PREFIX + str(v)` for every value except null. Running that function directly with Python bytecode disabled returned `rbxassetid://rbxassetid://123` for the same prefixed spelling that the table generator's test accepts, and just `rbxassetid://` for the empty string. Both sides also accept arbitrary nonempty text like “pending”. Their generated readiness checks in `tools/meshes/gen_catalogue_meshes.py:72-84` and `tools/rs/tablemeshes/src/generate/mod.rs:126-136` only check for nil.

The same manual ID edit can leave an item pending in one pipeline and mark an invalid reference as ready in the other. The current registries contain only numeric and null JSON values. No current ID corruption or upload failure inferred. Define one conversion contract at the generation boundary, matching the supported bare and prefixed forms and rejecting malformed values before output. Compare number, digit string, prefixed digits, blank, null and malformed inputs for both tools, including a map reference. Small validation change with a migration dependency on the frozen generator. Check compatibility with existing pending entries.


**06:24:46 UTC** — I checked the seven CUP spans against actual Kit units, and confirmed the player and held-copy pour routes. I followed occupied and prefilled IDs through the two generation paths and checked the checked-in JSON value types. For remaining cosmetics I sampled each production build call and its tags or finish, the family helper's source of measurements, and the glow declarations. The five silk scarves intentionally share one mesh but have distinct colour IDs via map_prefix. I also compared the sample pin with the production pin. The staged entry can collide by item ID if mixed into production roots, the same overwrite path as ASSETS-11. The complete assigned path ledger follows the depth definitions above. Final cross-checks cover accuracy, contradictory guards, findings and exact inventory reconciliation.

```
M tools/meshes/items/__init__.py
S tools/meshes/items/_batch3_common.py
S tools/meshes/items/_batch4_forms.py
S tools/meshes/items/_chop_kit.py
S tools/meshes/items/_face_kit.py
S tools/meshes/items/_hand_kit.py
S tools/meshes/items/_hat_kit.py
S tools/meshes/items/_neck_kit.py
S tools/meshes/items/_pin_kit.py
S tools/meshes/items/_plate_kit.py
D tools/meshes/items/_sample.py
D tools/meshes/items/_silk_scarf.py
S tools/meshes/items/aurora_scarf.py
S tools/meshes/items/chopsticks_bangjja_brass.py
S tools/meshes/items/chopsticks_lacquer.py
S tools/meshes/items/chopsticks_red_lacquer.py
S tools/meshes/items/chopsticks_titanium_2100.py
S tools/meshes/items/face_hexa_mask.py
S tools/meshes/items/face_shield_shades_2100.py
S tools/meshes/items/gold_leaf_plate.py
S tools/meshes/items/gold_moon_chopsticks.py
S tools/meshes/items/hand_terrace_umbrella.py
S tools/meshes/items/hand_unbroken_lightstick.py
S tools/meshes/items/head_black_cap.py
S tools/meshes/items/head_charcoal_beret.py
S tools/meshes/items/head_chefs_toque.py
S tools/meshes/items/head_club_visor.py
S tools/meshes/items/head_dj_headset.py
S tools/meshes/items/holo_lightstick.py
S tools/meshes/items/lantern_umbrella.py
S tools/meshes/items/midnight_velvet_scarf.py
S tools/meshes/items/moon_halo.py
S tools/meshes/items/neck_black_chain.py
S tools/meshes/items/neck_pearl_strand.py
D tools/meshes/items/neck_scarf_ivory.py
D tools/meshes/items/neck_scarf_oxblood.py
D tools/meshes/items/neck_scarf_royal_blue.py
D tools/meshes/items/neck_scarf_signal_red.py
D tools/meshes/items/neck_scarf_teal.py
S tools/meshes/items/obsidian_chopsticks.py
S tools/meshes/items/pin_brass_moon.py
S tools/meshes/items/pin_crescent_enamel.py
S tools/meshes/items/pin_hexa.py
S tools/meshes/items/pin_unbroken.py
S tools/meshes/items/plate_bangjja_brass.py
S tools/meshes/items/plate_black_stoneware.py
S tools/meshes/items/plate_celadon.py
S tools/meshes/items/pocket_umbra_square.py
S tools/meshes/items/vip_crescent_pin.py
```


### ASSETS-35 | Low | Confirmed | Reliability | The Studio snippet can overwrite the upload list or the fill result

`tools/rs/idfill/src/cli.rs:71-99` accepts independent output paths, checking only that a particular flag is not repeated. `tools/rs/idfill/src/run.rs:31-47,59-61,81-89` checks `out.exists()` before reading, writes the filled list, then calls `write(&snippet_path, &studio::snippet(&models))` using ordinary `fs::write` if a Model read is required. No path comparison protects the input or the newly written result.

The existing export/list pair in `tools/rs/idfill/tests/fill.rs:358-382` has two such pending Models. With a fresh normal output and the input list mistakenly supplied as `--snippet`, that path receives Luau in place of the original TSV even without force. If both output flags name the same new file, the snippet instead replaces the just-written partial result that `tools/rs/README.md:731-744` says will be available for review. Verified by tracing the two writes and fixture conditions, with no destructive CLI invocation. Reject overlaps before either write and reserve the normal no-force destination exclusively to avoid concurrent truncation. Small change with a dependency on relative versus canonical path handling. Regress both collisions, distinct outputs and refresh of a dedicated snippet on a supported rerun. The existing force test at `tools/rs/idfill/tests/fill.rs:418-444` only protects an already existing list destination.


**06:27:07 UTC** — Ran two additional existing offline suites without their file-writing drivers. `studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau` reported 21 passed and zero failed. I streamed `luau_bundle.bundle_text` over stdin with the documented Plan, Kit and profile sources, using the four actual required modules from the test directory. The first probe resolved arguments relative to the wrong root and the next hit the loadstring require limitation. Passing repo-relative fixture paths and binding the four preloaded modules to the existing test resolved both. `studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.luau` returned ALL PASS using its driver’s existing `chunk(entries(REPO) + extra(REPO))` over stdin. The latter checks the house glass and the Plate flair separately at lines 226 and 969-986. Neither suite exercises the combination of a poured SojuGlass and a worn coupe, so these positives do not contradict ASSETS-32. A path and line-range audit found no absent or out-of-range references among 184 explicit citations rooted at studio, tools or docs.

## Ownership, shared state and scope limits

The current Kit, Catalogue and recipe constructors own dimensions and stage meanings. The Blender family modules own per-item shape, baked maps and stage declarations. Build scripts own their manifests. Each ID registry spans multiple batch roots, making cross-job writes and shared names the important boundaries. The Rust table generator and the cosmetic generator produce different runtime databases. Edit-time build modules own the templates. Session caches own their clones. A runtime dress or flair makes another instance for its model. Fill and visibility changes can interact after dressing even with a complete and correct export.

Animation builders own the XML and associated timing outputs. The published IDs have a separate owner and are not determined by local XML parity. The shared Luau page writer, emitted join and reader must agree on row positions, generated names and link semantics. No new ownership of an instance tree or remote is requested here.

The ledger covers this assignment only. It contains 114 deep traces, 309 sampled paths and 47 mechanical checks. Mechanical coverage includes the reference images, empty package initializers and selected dish and length modules. No visual approval, Blender or Studio render, remote asset availability, live gameplay, publisher state or measured frame-time improvement is implied. Rust fixture review was source-based. The offline tests and the in-memory comparisons above apply only to their stated paths. I did not run a write-producing suite, modify source or change a gate.


**06:27:39 UTC** — Final reconciliation against the assigned inventory found no missing, duplicate or extra ledger paths. All ASSETS-01 through ASSETS-35 headings have the required fields. I checked remaining short citations against the source tree. For clarity ASSETS-01’s short fill.rs means `tools/rs/idfill/src/fill.rs:299-307`, ASSETS-12’s resolve.rs means `tools/rs/luaupage/src/resolve.rs:118`, and ASSETS-14’s emitted join is `tools/rs/luaupage/src/rejoin.rs:138-144,183-190`. Git HEAD is still `4437a1708c81b31b9b2e2796e6b7eaf9553bcc78`, with no tracked changes. Only this report was written for this assignment.


Ended 2026-12-26 06:27:59 UTC. Final readback confirmed the inventory ledger, citation clarifications and report structure. The two host compactions are recorded in the log.
