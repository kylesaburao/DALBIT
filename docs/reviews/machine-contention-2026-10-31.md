# Machine contention, 2026-10-31 evening

Read-only analysis. Machine: macOS, 18 cores, 48 GiB RAM, 8 GiB swap. Measured at 23:15 to 23:17 PDT.

## 1. State at 23:15

- uptime 4 days 23:58; load average 17 / 60 / 108 (1 / 5 / 15 min) at 23:15, 32 / 52 / 99 at 23:17. The 15-minute average of 108 matches the reported peak of about 160 near 23:06.
- Processes: luau-lsp 1 (81% CPU), luau 2 (191%), rojo 6 (0%), python 13 (idle), RobloxStudio 6 (154% summed), claude 3 (30%). No selene or stylua running. 7 `code_quality_test.py` and one `run_suites.py` (pid 89577, worktree `k-bbq-roblox-31-b1-anims34`, lock held since 23:12:49) were alive: one holder, the rest queued.
- Memory: 59% "free" by `memory_pressure -Q`, but only 15,234 free 16 KiB pages (about 240 MB) and `vm.swapusage` used 7135 MB of 8192 MB (87%, 1057 MB left). Compressor holds 1.5 M pages. Cumulative swapouts 1.6 M, swapins 0.82 M. RobloxStudio RSS is 11.6 GB over 6 processes (largest 3.7 GB), claude 1.7 GB. The swap is nearly full, so memory was a second pressure source next to CPU. Per-process luau-lsp memory at the peak can't be recovered.

## 2. Gate and suite durations

Source: file birth time to mtime of the logs in `/private/tmp/claude-501/*.log`. Only logs written once by one run are reliable; a reused log (for example `b4-wave2-rebase.log`) is not.

Same gate, same file count, different load:

| Run | Start | Duration | Files | Note |
|---|---|---|---|---|
| `b4-dancehud-gate.log` | 22:17:09 | 55 s | 300 | quiet |
| `b6-screens-gate1.log` | 22:43:37 | 36 s | 296 | quiet moment, ALL PASS |
| `b6-screens-gate2.log` | 23:01:17 | 373 s | 296 | peak, identical totals (147 analyze diagnostics), ALL PASS |
| `b4-server-gate.log` | 22:41:16 | 85 s | | |
| `b4-34-lights-gate1/2/3` | 22:53 to 23:00 | 364 / 368 / 388 s | | peak |
| `b4-34-blasts-gate.log` | 23:01:22 | 400 s | 333 | peak |
| `b6-land-gate2.log` | 23:03:39 | 319 s | | peak |
| `b4-clublife-gate.log` | 22:21:40 | 602 s | | early overlap with suites |

Slowdown for the identical gate input (296 files, identical result): 373 s / 36 s = about 10x. Against the 55 s quiet gate: 6.8x to 7.3x for the 320 to 400 s runs. This agrees with load about 160 on 18 cores (about 9x oversubscribed). Quiet-baseline figure is a single sample; treat 7x to 10x as the range.

Full suites: `b4-server-suites` 959 s, `b6-anycast-suite` 931 s, `b6-land-suite` 1229 s, `b5-ts5-full` 1327 s, `b4-clublife-suites` 619 s, `b6-kitsrc-suite` 768 s, all started 22:20 to 22:45 and overlapping. No clean uncontended full-suite baseline exists in the logs (`b6-c2-suites` 131 s and `b6-screens-suites` 157 s are probably partial or `--only` runs), so no suite slowdown factor can be given.

Gate-related commit times (`git log`): full-run lock in run_suites 22:32 (bb5697a9, landed on b6-land 22:35); analyze-step lock `a9af51db` at 23:11. So between 22:35 and 23:11 only whole `run_suites.py` runs queued; the 18-worker analyze step, run by the standalone gate, still did not. Most of the peak lies in that window.

## 3. Lock effectiveness

- It works. `waiting for lock /private/tmp/moonlight-full-suite.lock (held by pid 89577 in .../k-bbq-roblox-31-b1-anims34 since 2026-10-31T23:12:49-07:00)` appears in `b4-wave2-rebase.log`, `b4-34-throw-rebase2.log`, `b6-next-gate.log`, `b4-34-lights-gate4.log`, `b5-street34-2.log`, `b5-ts5-fix.log`. Load fell from 160 to 17 in about 10 minutes and only 1 luau-lsp existed at 23:15.
- Worktrees: of 274 listed, 251 do not contain `346580da` and 23 do (checked with `git merge-base --is-ancestor 346580da HEAD` in each). Most of the 251 are old (30 Oct or earlier). The ones with activity after 22:00 that still lack it and could run an unqueued gate or `rave.sh`: `b6-screens`, `b6-land`, `b6-c5`, `b6-cq-genstrict`, `b4-34-blasts`, `b4-34-throw`, `b5-34-drones`, `b3-34`, `b3-s4-music`, `b3-34-throw`, `b2-z1` to `b2-z5`, `b2-bug1`, `b2-bug5`, `31-b1-crowd`, `31-b1-npcposes`, `31-b1-land`, `b4-cq-clublife`, `b4-cq-server`, `b5-cq-sky`, `testplace`, `testplace3`. Full list: every `N` row with a day-31 date at 21:00 or later from `git worktree list`. A worktree gets the lock after it merges main.
- Unlocked paths remain: `run_suites.py --only` (`lock_fd = None if args.only`), `studio/club/tests/rave.sh` (no `take_lock` reference), the gate's selene and stylua steps (not under the lock), and offline `luau` runs.
- Cost of the queue: a 36 s gate can now wait behind a 15 to 20 minute full suite. That is throughput-neutral for the machine but latency-bad for the waiting agent.

## 4. Agent sluggishness

Source: 146 subagent transcripts in `~/.claude/projects/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/a59847ae-f5cf-40eb-9bc8-80ec822e6743/subagents/*.jsonl` (8,973 matched tool_use/tool_result pairs), timestamps local, half-hour buckets.

Short local commands only (Bash `git status/log/rev-parse/show/branch`, `ls`, `cat`, `head`, `wc`, `grep`; excludes gate and suite runs):

| Bucket | n | median | p90 | max |
|---|---|---|---|---|
| 20:30 | 47 | 0.71 s | 1.39 s | 1.9 s |
| 21:00 | 53 | 1.08 s | 5.19 s | 7.5 s |
| 21:30 | 33 | 1.40 s | 6.56 s | 14.1 s |
| 22:00 | 90 | 0.77 s | 1.61 s | 2.5 s |
| 22:30 | 47 | 1.74 s | 13.07 s | 22.7 s |
| 23:00 | 34 | 2.94 s | 20.22 s | 35.8 s |

Read/Grep/Glob/Edit show the same pattern (p90 0.17 s at 20:30, 8.9 s at 22:30, 4.5 s at 23:00).

Model latency (time from a tool result to the next assistant record), all agents: median 2.5 / 2.9 / 3.3 / 2.6 / 3.3 / 3.1 s and p90 7.5 / 9.3 / 9.2 / 8.1 / 10.0 / 8.2 s across the same buckets. Flat.

Reading: local tool calls (a `git status`) went from about 0.7 s to 3 s median and from 1.4 s to 20 s at p90 (up to 36 s), about 4x at the median and 15x at the tail, tracking the load. Model round trips did not change, as expected for a remote service. So the sluggishness the agents showed is local: slow shell and git calls, plus slow gate and suite waits (section 2). The 22:00 bucket is quiet and fast, which shows the effect follows load rather than time of day. Caveats: swap pressure (section 1) may add to tool latency, and the Claude client's own UI work (terminal rendering) on a loaded machine isn't in the transcripts. Long Bash calls in the transcripts (up to 203 s) are mostly gate/suite waits and can't be separated from contention.

## 5. Rojo and Studio

- Six rojo serves (ports 34872 to 34877), started 22:40:14 to 22:40:15, up 36 minutes at 23:16, 0% CPU, 10 to 17 MB each. `/private/tmp/claude-501/rojo/*.log` hold only the 181-byte "Rojo server listening" banner; `autopull.log` is empty. No error or disconnect lines, but the logs don't record connections, so a plugin-side drop (the transient `WebSocket error: 400`) wouldn't show. No sign of a serve crash.
- Studio: six RobloxStudio processes, one at 242% CPU and 3.7 GB, 11.6 GB in total. Studio and a gate both compete for the same 18 cores, and Studio was likely among the user's lag. No Studio crash reports since 27 Oct (`DiagnosticReports`). Nothing in the logs measures Studio frame time and the project forbids performance checks, so none were made.

## 6. Recommendation on ANALYZE_WORKERS (recommendation only)

Under the lock only one analyze step runs, so 18 workers no longer oversubscribe the CPU by themselves. But a single 18-worker run still takes every core while it runs, and Studio (about 240% CPU), 6 rojo serves, Claude clients and the unlocked paths (`--only` runs, `rave.sh`, offline luau at 191%) need cores at the same time. Suggest leaving headroom: `max(1, os.cpu_count() - 4)`, which is 14 here. The expected cost is at most about 1.3x on the analyze step (18/14 if purely CPU-bound), small next to the 7x to 10x seen. If more is wanted, also run the workers at lower priority (`nice`, or `taskpolicy -b` on macOS) so interactive processes win; that costs nothing when the machine is idle. Separately, two gaps matter more than the worker count: (a) the 251 worktrees without `346580da`, which still run 18 workers unqueued until they merge main, and (b) `rave.sh` and `--only` runs being outside the lock. Memory: with swap 87% used, the number of simultaneous luau-lsp, Studio and Claude processes is also a factor the lock helps with.

## Not measurable

- No load or CPU history exists before 23:15, so the peak (about 160, 110 luau-lsp) rests on the report given in the brief, not on a recording.
- No uncontended baseline for full suites; one quiet sample for the gate.
- Per-process memory at the peak, and swap use at the peak (only the current 7.1 GB).
- Rojo plugin connection state and Studio frame behaviour.
- The main session's and builders' transcripts outside the 146 subagent files were not analysed.
