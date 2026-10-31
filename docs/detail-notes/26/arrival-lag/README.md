# Arrival-lag harness (brief 26 items 12 and 13)

Kept for phase 7 (brief 26 item 13: the residual arrival hitches are left until then). It measures, in one TestPlace3 Play
run, what each client script creates and costs in the 2 s after a lift arrives, the doors' Landing, and the long frames.
Start with `runbook.md`, then `attribution.md` for what it can and cannot attribute.

- `src/` and `snippets/`: the full harness (`build.sh` regenerates `snippets/E2_install.luau` from `src/`). `E3_patch` and
  `E9_restore` add and remove per-script timing on every client script; `tests/run_patch.sh` checks the round trip.
- `item12-probe/`: the lean client and server ride probes used to prove item 12 (no script patch).
- Known gaps from its two runs:
  - the `TableDetail.recipe`/`scan` wraps never fired (TableDetailClient captures its functions at load);
  - `E3` keys its checksums by full name, so two scripts with one full name share a record;
  - per-instance signal handlers are not timed.
- What is still to attribute (DECISIONS b26-18): single frames of 0.4 to 0.85 s after arriving at 150 from G, in windows with
  almost no instances arriving; the 54 to 348 ms frames at G as the streets give walkers bodies.
