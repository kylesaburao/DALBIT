//! The screen from fixture data: every block's heading and rows, the row limit's "and N more", unavailable blocks,
//! the full-suite lock's holder and a failed places.sh.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use mstatus::model::{BranchRow, Branches, JobRow, JobState, Jobs, Places, PoolState, Snapshot};
use mstatus::render::render;

const NOW: u64 = 1_800_000_000;

fn snapshot() -> Snapshot {
    Snapshot {
        hours: 24,
        now: NOW,
        branches: Ok(Branches {
            rows: vec![
                BranchRow {
                    name: "b4-62-rust".to_owned(),
                    short: "c40071b26".to_owned(),
                    committed: NOW - 125,
                    counts: Ok((1, 3)),
                    worktree: Some("/r/k-bbq-roblox-b4-rust".to_owned()),
                },
                BranchRow {
                    name: "b3-roof".to_owned(),
                    short: "aaaabbbbc".to_owned(),
                    committed: NOW - 7_500,
                    counts: Err("rev-list failed".to_owned()),
                    worktree: None,
                },
            ],
            more: 4,
        }),
        jobs_root: "/j".to_owned(),
        jobs: Ok(Jobs {
            rows: vec![
                JobRow {
                    id: "20261111-140322-c40071b26-gate".to_owned(),
                    check: "gate".to_owned(),
                    short: "c40071b26".to_owned(),
                    state: JobState::Running,
                    stage: Ok(("run".to_owned(), 3, 5)),
                    started: NOW - 725,
                    elapsed: 725,
                },
                JobRow {
                    id: "20261111-120000-unresolved-suites".to_owned(),
                    check: "suites".to_owned(),
                    short: "unresolved".to_owned(),
                    state: JobState::Done(125),
                    stage: Ok(("cleanup".to_owned(), 5, 5)),
                    started: NOW - 9_000,
                    elapsed: 1,
                },
                JobRow {
                    id: "x".to_owned(),
                    check: "?".to_owned(),
                    short: "?".to_owned(),
                    state: JobState::Unreadable("job meta: no pid".to_owned()),
                    stage: Err("no status".to_owned()),
                    started: NOW,
                    elapsed: 0,
                },
            ],
            more: 0,
        }),
        pool: Ok(PoolState {
            free: 18,
            size: 20,
            full_suite: Ok(Some("pid 7 in /r since 2026-11-11T10:00:00-08:00".to_owned())),
        }),
        places: Places {
            lines: vec!["34872 k-bbq-roblox: pid 1, http 200, HEAD abc".to_owned()],
            failure: Some("exit status: 1".to_owned()),
        },
    }
}

#[test]
fn renders_every_block() {
    let expected = "\
Branches not on origin/main, last commit within 24h:
  b4-62-rust  c40071b26  ahead 1  behind 3  2m05s  /r/k-bbq-roblox-b4-rust
  b3-roof     aaaabbbbc  ahead ?  behind ?  2h05m  -                        counts unavailable: rev-list failed
  and 4 more
Jobs in /j:
  20261111-140322-c40071b26-gate     gate    c40071b26   running        stage run      step 3 of 5  12m05s
  20261111-120000-unresolved-suites  suites  unresolved  done exit 125  stage cleanup  step 5 of 5  1s
  x                                  ?       ?           unreadable     stage ?        step ?       0s      \
meta unavailable: job meta: no pid; status unavailable: no status
Pool:
  18 of 20 slots free
  full-suite lock: held by pid 7 in /r since 2026-11-11T10:00:00-08:00
Places (tools/director/places.sh status, from the main checkout):
  34872 k-bbq-roblox: pid 1, http 200, HEAD abc
  places.sh status failed: exit status: 1
";
    assert_eq!(render(&snapshot()), expected);
}

#[test]
fn renders_empty_and_unavailable_blocks() {
    let snapshot = Snapshot {
        branches: Ok(Branches {
            rows: Vec::new(),
            more: 0,
        }),
        jobs: Err("/j: permission denied".to_owned()),
        pool: Ok(PoolState {
            free: 20,
            size: 20,
            full_suite: Ok(None),
        }),
        places: Places {
            lines: Vec::new(),
            failure: None,
        },
        ..snapshot()
    };
    let text = render(&snapshot);
    assert!(
        text.contains("within 24h:\n  none\nJobs in /j:\n  unavailable: /j: permission denied\n"),
        "{text}"
    );
    assert!(
        text.contains("  20 of 20 slots free\n  full-suite lock: free\n"),
        "{text}"
    );
    assert!(text.ends_with("from the main checkout):\n  none\n"), "{text}");
}
