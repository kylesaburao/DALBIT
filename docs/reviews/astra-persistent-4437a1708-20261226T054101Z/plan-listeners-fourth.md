# VP-05 | DJ listener role checks | DALBIT 8a3d76775

Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

Planning only. Read docs/prompts/90-audit.md and VP-05 in docs/reviews/astra-persistent-4437a1708-20261226T054101Z/reports/verify_play.md. Use the director's isolated b90d-listeners worktree at 8a3d76775, verify HEAD and status before edits. Distinct Astra 6.3 Medium validation, implementation and diff review. Preserve unrelated work. No Computer Use, Studio, production data, activation, gate changes or push. S below is studio/services/ServerScriptService.

## Evidence

S/DalbitMix/MixLine.panelOf calls hooks.may for each personal view. MixVenue rechecks presence after DeckHooks.may can yield on Work attachment. S/DalbitWork/Work.server supplies access.mayRole through DeckSeats. Each ordinary listener with the DJ lock configured causes a full S/DalbitProfile/ProfileApiRuntime.read, even without a queue. The idle model of 20 such ready listeners per publication implies 20 merges, 1,800 catalogue visits and 460 title checks. These are source counts. This root command returned 90 and 23 at the pinned revision.

    printf '%s\n' 'do local c=require("./studio/build/Catalogue") local n=0 for _,i in c.List do if i.slot==c.Title then n+=1 end end print("catalogue",#c.List,"titles",n) end' | luau

ProfileApiRuntime.workRead and read use the same state lookup, live staff check and workFields. ProfileRoles.usable takes live passes, confirmed unlocks and shifts on backed servers, and the current projection in session-only mode. The narrow call skips merging only with a loaded ledger, stored profile and zero pending entries. Equips cannot change those role fields. Other ready states still project through viewOf. Both return nil for absent state or unbound backend.

## Change

1. In S/DalbitWork/WorkAccess.luau require workRead: (Player) -> WorkRead? alongside read on Api. In mayRole only use ctx.api.workRead(player) once after the existing free-role and STAFF checks. Preserve nil warning and denial, role membership and access.may delegation. Do not fall back to a second read or gate role eligibility on acceptingWork. Keep access.read and canBook on full read, uniforms, payout checks, booking authorization, pending unlock safeguards and player-presence rechecks intact. Update WorkAccess's contract and the S/DalbitProfile/ProfileApi.workRead header to identify current role eligibility shared with read. No runtime change to ProfileApi, ProfileRoles or Mix. No caching, batching, new remotes, queue edits or skipped rechecks. VP-05's repeated queue searches remain separate.
2. Work.server and DalbitMix/tests/mix_vote_profile pass the real API. DalbitProfile/tests/profile_api passes its bound backend. Supply the new required port in both DalbitWork/tests/workaccess and workview. Count full and narrow calls separately. Use independent counters for WorkView publication and mayRole. Keep the existing failure and callback mutation controls.

## Checks

* In workaccess exercise free and STAFF with zero profile calls, missing locked player with one narrow call and warning, nil to allowed to revoked, and leaving with role still eligible but booking denied. Verify canBook still uses read. In workview reuse real ProfileApiRuntime and roles with fake players implementing the Kit staff attribute. For 20 ordinary listeners compare WorkNames.Role.Dj decisions against separately sampled full reads. Reset counters before the measured pass. Check both short and saturated histories, repeated idle and mixed pending states, pass change and staff toggle. Expect no full reads, one workRead per ordinary locked listener and merges only for fallback states. Report the actual counts, without timing claims.
* Exercise profile_api's confirmed and refused unlock, staff, saved shift, pass, failed read, unloaded and pending-equips cases. Run mix_vote_profile, mix_line_panel_server and deckseats for guest, renewal and admission parity. Use the named tests' header commands from worktree root if missed by tools/rs/bin/which_suites --files <changed paths>. Run the nonempty selection via tools/rs/bin/run_suites --cache with repeated --only per reader. Follow AGENTS.md per-file Rojo sourcemap, luau-lsp, selene, stylua and docs/BUILDER.md background and mwait procedure for long runs, including tools/rs/bin/code_quality --check-new once on final Luau. Respect director holds. Report checks, last three gate lines, revision, files and remaining limitations.
