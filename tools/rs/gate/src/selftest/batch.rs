//! The self-test's batch section (Python's `self_test_batch`, its fallbacks and the live batch).

use std::collections::BTreeMap;
use std::path::Path;

use super::fake::{FakeRun, LIVE, LIVE_SOURCEMAP, LOG, PLAN_PREFIX, alone, batch_stdout, sentinel_line, target};
use super::verdict;
use crate::analyze::attrib::Target;
use crate::analyze::batch::{
    BATCH_SENTINEL_STEM, batch_records, interleave, plan_batches, split_blocks, write_sentinels,
};
use crate::analyze::{ANALYZE_TOOL, Analyzer, FreeSlots, relpath};
use crate::error::GateError;
use crate::out::Out;
use crate::proc::{Runner, System, which};
use crate::record::Analyzed;
use crate::scope::SCOPE_EXT;
use crate::temp::TempDir;

type Records = BTreeMap<String, Analyzed>;

fn want(pair: &[Target]) -> Records {
    BTreeMap::from([
        (pair[0].absolute.clone(), Analyzed::Count(1)),
        (pair[1].absolute.clone(), Analyzed::Count(3)),
    ])
}

/// One case's line, `(name, ok, got, want)` shown as Python would on a failure.
type Case = (&'static str, bool, String);

fn case<T: PartialEq + std::fmt::Debug>(name: &'static str, got: T, want: T) -> Case {
    let ok = got == want;
    (
        name,
        ok,
        if ok {
            String::new()
        } else {
            format!(" (got {got:?}, want {want:?})")
        },
    )
}

/// The fallback cases (Python's `self_test_batch_fallbacks`).
fn fallbacks(pair: &[Target], sentinels: &[String], repo: &Path, out: &Out) -> Vec<Case> {
    let batch_of = |runner: FakeRun| {
        let an = Analyzer {
            repo,
            cwd: repo,
            runner: &runner,
            slots: &FreeSlots,
            out,
        };
        let records = an.batch(pair, "sm.json", sentinels).ok();
        let singles = runner.singles.lock().map(|s| *s).unwrap_or_default();
        (records, singles)
    };
    let stdout = batch_stdout();
    let swapped: Vec<String> = [0, 1, 2, 7, 4, 5, 6, 3].iter().map(|&i| stdout[i].clone()).collect();
    let all = Some(want(pair));
    vec![
        case(
            "a batch charges each file from its own block",
            batch_of(FakeRun::new(Some(stdout.clone()), "")),
            (all.clone(), 0),
        ),
        case(
            "a timed-out batch falls back to per-file",
            batch_of(FakeRun::new(None, "")),
            (all.clone(), 2),
        ),
        case(
            "a batch missing a sentinel falls back to per-file",
            batch_of(FakeRun::new(Some(stdout[..stdout.len() - 1].to_vec()), "")),
            (all.clone(), 2),
        ),
        case(
            "a batch with sentinels out of order falls back to per-file",
            batch_of(FakeRun::new(Some(swapped), "")),
            (all.clone(), 2),
        ),
        case(
            "a batch with a diagnostic on stderr falls back to per-file",
            batch_of(FakeRun::new(Some(stdout.clone()), alone(&pair[0].absolute)[0])),
            (all.clone(), 2),
        ),
        case(
            "a batch with only log lines on stderr stands",
            batch_of(FakeRun::new(Some(stdout), LOG)),
            (all, 0),
        ),
    ]
}

/// The pure cases (Python's `cases` in `self_test_batch`).
fn pure_cases(pair: &[Target], sentinels: &[String], repo: &Path, out: &Out) -> Vec<Case> {
    let stdout = batch_stdout();
    let joined = stdout.join("\n");
    let mut empty_first = vec![sentinel_line(0)];
    empty_first.extend(stdout[4..].iter().cloned());
    let mut complex_b: Vec<String> = stdout[..4].to_vec();
    complex_b.push("/repo/studio/a/B.luau: code is too complex to typecheck".to_owned());
    complex_b.push(sentinel_line(1));
    let targets: Vec<Target> = (0..10)
        .map(|i| {
            target(
                &format!("{PLAN_PREFIX}{i}{SCOPE_EXT}"),
                &format!("/repo/studio/a/F{i}{SCOPE_EXT}"),
            )
        })
        .collect();
    let size = |t: &Target| {
        t.path[PLAN_PREFIX.len()..t.path.len() - SCOPE_EXT.len()]
            .parse()
            .unwrap_or(0)
    };
    let plan = plan_batches(&targets, 3, size);
    let mut flat: Vec<Target> = plan.iter().flatten().cloned().collect();
    flat.sort();
    let files: Vec<String> = pair.iter().map(|t| t.absolute.clone()).collect();
    let an_cmd = Analyzer {
        repo,
        cwd: repo,
        runner: &System,
        slots: &FreeSlots,
        out,
    }
    .command("sm.json", &interleave(&files, sentinels));
    let lines: Vec<&str> = stdout.iter().map(String::as_str).collect();
    let records = |text: &str, err: &str| batch_records(text, err, pair).ok();
    let mut complex = want(pair);
    complex.insert(pair[1].absolute.clone(), Analyzed::TooComplex);
    let mut empty = want(pair);
    empty.insert(pair[0].absolute.clone(), Analyzed::Count(0));
    let s0 = sentinel_line(0);
    let s10 = sentinel_line(10);
    vec![
        case(
            "the command puts each file's sentinel after it",
            an_cmd[an_cmd.len() - 4..].to_vec(),
            vec![
                files[0].clone(),
                sentinels[0].clone(),
                files[1].clone(),
                sentinels[1].clone(),
            ],
        ),
        case(
            "each file is charged from its own block",
            records(&joined, LOG),
            Some(want(pair)),
        ),
        case(
            "a file with no lines gets an empty block, not the next file's",
            records(&empty_first.join("\n"), ""),
            Some(empty),
        ),
        case(
            "too complex is charged to its own file only",
            records(&complex_b.join("\n"), ""),
            Some(complex),
        ),
        case(
            "a sentinel's line is in no block",
            split_blocks(&lines, 2).and_then(|b| b[1].last().map(|l| (*l).to_owned())),
            Some("studio/a/B.luau:8:1-4: (W0) LocalShadow: z".to_owned()),
        ),
        case(
            "sentinel 1 is not sentinel 10",
            split_blocks(&[s0.as_str(), s10.as_str()], 2).is_none(),
            true,
        ),
        case(
            "the plan puts every target in one batch",
            flat == targets && plan.len() == 3,
            true,
        ),
        case(
            "the plan deals the largest first, in turn",
            plan.iter().map(|b| b[0].path.clone()).collect::<Vec<_>>(),
            vec![
                "studio/a/F9.luau".to_owned(),
                "studio/a/F8.luau".to_owned(),
                "studio/a/F7.luau".to_owned(),
            ],
        ),
        case(
            "the plan makes no more batches than targets",
            plan_batches(&targets[..2], 5, |_| 0).len(),
            2,
        ),
    ]
}

/// One real luau-lsp batch over two temp files: `(batched, alone, wanted)`, or `None` when luau-lsp isn't installed
/// (Python's `self_test_batch_live`).
fn live(repo: &Path, out: &Out) -> Option<Result<(Records, Records, Records), GateError>> {
    which(ANALYZE_TOOL)?;
    Some((|| {
        let dir = TempDir::new()?;
        let real = std::fs::canonicalize(dir.path()).map_err(|e| GateError::io("resolve", dir.path(), e))?;
        let cwd = std::env::current_dir().map_err(|e| GateError::io("read", Path::new("."), e))?;
        let sourcemap = real.join("sourcemap.json");
        std::fs::write(&sourcemap, LIVE_SOURCEMAP).map_err(|e| GateError::io("write", &sourcemap, e))?;
        let mut targets = Vec::new();
        for (name, source, _) in LIVE {
            let path = real.join(format!("{name}{SCOPE_EXT}"));
            std::fs::write(&path, source).map_err(|e| GateError::io("write", &path, e))?;
            targets.push(target(&relpath(&path, &cwd), &path.display().to_string()));
        }
        let sentinels: Vec<String> = write_sentinels(&real, targets.len())?
            .iter()
            .map(|p| p.display().to_string())
            .collect();
        let an = Analyzer {
            repo,
            cwd: &cwd,
            runner: &System,
            slots: &FreeSlots,
            out,
        };
        let sm = sourcemap.display().to_string();
        let batched = an.batch(&targets, &sm, &sentinels)?;
        let mut each = BTreeMap::new();
        for t in &targets {
            each.insert(t.absolute.clone(), an.file(t, &sm)?);
        }
        let wanted = targets
            .iter()
            .zip(LIVE)
            .map(|(t, (_, _, n))| (t.absolute.clone(), Analyzed::Count(n)))
            .collect();
        Ok((batched, each, wanted))
    })())
}

/// Runs the batch section, printing its lines; `(cases, failures)`.
pub fn self_test_batch(_runner: &dyn Runner, repo: &Path, out: &Out) -> (usize, usize) {
    let pair = [
        target("studio/a/A.luau", "/repo/studio/a/A.luau"),
        target("studio/a/B.luau", "/repo/studio/a/B.luau"),
    ];
    let sentinels: Vec<String> = (0..2)
        .map(|i| format!("/tmp/x/{BATCH_SENTINEL_STEM}{i}{SCOPE_EXT}"))
        .collect();
    let mut cases = pure_cases(&pair, &sentinels, repo, out);
    cases.extend(fallbacks(&pair, &sentinels, repo, out));
    let mut failed = 0;
    for (name, ok, tail) in &cases {
        failed += usize::from(!ok);
        out.line(&format!("{} batch {name}{tail}", verdict(*ok)));
    }
    let Some(result) = live(repo, out) else {
        let how = crate::run::INSTALL[0].1;
        out.line(&format!("SKIP batch live: {ANALYZE_TOOL} is not installed ({how})"));
        return (cases.len(), failed);
    };
    let (ok, tail) = match result {
        Ok((batched, each, wanted)) => {
            let ok = batched == each && each == wanted;
            (
                ok,
                if ok {
                    String::new()
                } else {
                    format!(" (batch {batched:?}, alone {each:?}, want {wanted:?})")
                },
            )
        }
        Err(e) => (false, format!(" ({e})")),
    };
    out.line(&format!(
        "{} batch live: two files in one luau-lsp batch get their own counts, as alone{tail}",
        verdict(ok)
    ));
    (cases.len() + 1, failed + usize::from(!ok))
}
