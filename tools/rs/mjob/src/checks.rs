//! The named checks `mjob run` runs: one constant per check and the table [`CHECKS`]. A check's command runs in the
//! job's worktree, in its working folder, with the extra arguments appended ([`Check::argv`]).

use std::fmt::Write as _;
use std::path::Path;

/// Stands for the job's folder in an argv template.
pub const JOBDIR_FIELD: &str = "{jobdir}";
/// The repo's root as a working folder.
pub const ROOT_DIR: &str = "";

/// How many machine-pool slots mjob holds while a check runs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Slots {
    /// A fixed count (0 for a check that takes its own slots from the pool).
    Fixed(usize),
    /// The integer of the top-level line `<name> = <n>` in the repo-relative file `file`, read in the job's
    /// worktree; a missing or bad line is an error.
    FromFile {
        /// The repo-relative file.
        file: &'static str,
        /// The constant's name.
        name: &'static str,
    },
}

/// Whether a check needs extra arguments.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Args {
    /// Extra arguments are appended when given.
    Optional,
    /// At least one extra argument.
    Required,
}

/// One named check.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Check {
    /// The name `mjob run` takes.
    pub name: &'static str,
    /// What the check runs, for `mjob checks`.
    pub about: &'static str,
    /// The command; [`JOBDIR_FIELD`] in an argument becomes the job's folder.
    pub argv: &'static [&'static str],
    /// Written before each extra argument (e.g. `--only`), or `None` to append them as they are.
    pub arg_flag: Option<&'static str>,
    /// The repo-relative working folder ([`ROOT_DIR`] for the root).
    pub workdir: &'static str,
    /// The slots mjob holds while it runs.
    pub slots: Slots,
    /// Whether extra arguments are required.
    pub args: Args,
}

/// run_suites' wrapper, which builds the Rust runner from the job's worktree, then runs it.
const RUN_SUITES: &str = "tools/rs/bin/run_suites";
/// run_suites' `--log` option.
const LOG_FLAG: &str = "--log";
/// run_suites' log path in the job's folder ([`JOBDIR_FIELD`]): run_suites writes its `.status` and `.times` beside
/// it and checks in, so its stages step the job's task (`MCHECK_TASK`). Not the job's own log, whose `.status` is
/// mjob's.
pub const SUITES_LOG: &str = "{jobdir}/run_suites.log";
/// The `--only` suites of run_suites (docs/ops/gates.md "Every offline suite"; docs/BUILDER.md "Heavy runs").
pub const SUITES: Check = Check {
    name: "suites",
    about: "the named suites of run_suites; it takes its own slots",
    argv: &[RUN_SUITES, LOG_FLAG, SUITES_LOG],
    arg_flag: Some("--only"),
    workdir: ROOT_DIR,
    slots: Slots::Fixed(0),
    args: Args::Required,
};

/// Every offline suite (docs/ops/gates.md "Every offline suite").
pub const FULL_SUITE: Check = Check {
    name: "full-suite",
    about: "every suite of run_suites; it takes its own slots",
    argv: &[RUN_SUITES, LOG_FLAG, SUITES_LOG],
    arg_flag: None,
    workdir: ROOT_DIR,
    slots: Slots::Fixed(0),
    args: Args::Optional,
};

/// The code-quality gate (docs/ops/gates.md "Code quality").
pub const GATE: Check = Check {
    name: "gate",
    about: "the code-quality gate; it takes its own slots",
    argv: &["zsh", "tools/rs/bin/code_quality"],
    arg_flag: None,
    workdir: ROOT_DIR,
    slots: Slots::Fixed(0),
    args: Args::Optional,
};

/// Every Seoul plan check, writing nothing (studio/context/seoul_plan.py's usage; docs/BUILDER.md "Seoul plan runs").
pub const SEOUL_CHECK: Check = Check {
    name: "seoul-check",
    about: "seoul_plan.py --check; holds seoul_fork.py's WORKERS_MAX slots",
    argv: &["python3", "studio/context/seoul_plan.py", "--check"],
    arg_flag: None,
    workdir: ROOT_DIR,
    slots: Slots::FromFile {
        file: "studio/context/seoul_fork.py",
        name: "WORKERS_MAX",
    },
    args: Args::Optional,
};

/// The show numerics check (docs/ops/gates.md, the numerics generation block).
pub const NUMERICS: Check = Check {
    name: "numerics",
    about: "generate_numerics.py --check",
    argv: &[
        "python3",
        "docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py",
        "--check",
    ],
    arg_flag: None,
    workdir: ROOT_DIR,
    slots: Slots::Fixed(1),
    args: Args::Optional,
};

/// The show numerics check on the plain interpreter (docs/ops/gates.md; docs/ops/release-check.md).
pub const NUMERICS_PLAIN: Check = Check {
    name: "numerics-plain",
    about: "generate_numerics.py --check --plain",
    argv: &[
        "python3",
        "docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py",
        "--check",
        "--plain",
    ],
    arg_flag: None,
    workdir: ROOT_DIR,
    slots: Slots::Fixed(1),
    args: Args::Optional,
};

/// The district plan and its checks, writing into the job's folder (docs/ops/plan.md "`district_plan.py`").
pub const DISTRICT: Check = Check {
    name: "district",
    about: "district_plan.py, its outputs in the job's folder",
    argv: &[
        "python3",
        "district_plan.py",
        "{jobdir}/District.svg",
        "{jobdir}/DistrictPlan.luau",
    ],
    arg_flag: None,
    workdir: "studio/context",
    slots: Slots::Fixed(1),
    args: Args::Optional,
};

/// Every check `mjob run` knows.
pub const CHECKS: &[Check] = &[
    SUITES,
    FULL_SUITE,
    GATE,
    SEOUL_CHECK,
    NUMERICS,
    NUMERICS_PLAIN,
    DISTRICT,
];

/// The check named `name` in `table`.
pub fn find<'a>(table: &'a [Check], name: &str) -> Option<&'a Check> {
    table.iter().find(|check| check.name == name)
}

impl Check {
    /// Why `args` can't run this check, if they can't.
    pub fn args_error(&self, args: &[String]) -> Option<String> {
        match self.args {
            Args::Required if args.is_empty() => Some(format!("check {} needs at least one argument", self.name)),
            _ => None,
        }
    }

    /// The command for a job in `jobdir` with the extra `args`: the template with [`JOBDIR_FIELD`] filled, then
    /// each argument (after [`Check::arg_flag`] when set).
    pub fn argv(&self, jobdir: &Path, args: &[String]) -> Vec<String> {
        let jobdir = jobdir.to_string_lossy();
        let mut argv: Vec<String> = self
            .argv
            .iter()
            .map(|part| part.replace(JOBDIR_FIELD, &jobdir))
            .collect();
        for arg in args {
            argv.extend(self.arg_flag.map(str::to_owned));
            argv.push(arg.clone());
        }
        argv
    }
}

/// How `mjob checks` shows the root as a working folder.
const ROOT_SHOWN: &str = ".";
/// Joins a command's words.
const WORD_SEPARATOR: &str = " ";
/// Stands for the extra arguments in `mjob checks`: one argument, a flagged one, and the optional form.
const ARG_SHOWN: &str = "<arg>..";
const FLAGGED_ARG_SHOWN: &str = "<name>..";
const OPTIONAL_OPEN: &str = "[";
const OPTIONAL_CLOSE: &str = "]";
/// The labels of a check's second `mjob checks` line: slots, working folder and command.
const SLOTS_LABEL: &str = "slots";
const DIR_LABEL: &str = "in";
const COMMAND_LABEL: &str = "runs";
/// Joins the second line's parts.
const DETAIL_SEPARATOR: &str = "; ";
/// Between a slot count's constant and its file.
const FROM_FILE_OF: &str = "of";
/// Between the name column and the rest.
const LISTING_GAP: &str = "  ";

/// The extra arguments as `mjob checks` shows them.
fn args_shown(check: &Check) -> String {
    let args = match check.arg_flag {
        Some(flag) => format!("{flag}{WORD_SEPARATOR}{FLAGGED_ARG_SHOWN}"),
        None => ARG_SHOWN.to_owned(),
    };
    match check.args {
        Args::Required => args,
        Args::Optional => format!("{OPTIONAL_OPEN}{args}{OPTIONAL_CLOSE}"),
    }
}

/// The table as `mjob checks` prints it: per check, its name and what it runs, then its slots, working folder and
/// command.
pub fn listing(table: &[Check]) -> String {
    let width = table.iter().map(|check| check.name.len()).max().unwrap_or(0);
    let mut out = String::new();
    for check in table {
        let slots = match check.slots {
            Slots::Fixed(count) => count.to_string(),
            Slots::FromFile { file, name } => format!("{name} {FROM_FILE_OF} {file}"),
        };
        let dir = if check.workdir == ROOT_DIR {
            ROOT_SHOWN
        } else {
            check.workdir
        };
        let command = format!(
            "{}{WORD_SEPARATOR}{}",
            check.argv.join(WORD_SEPARATOR),
            args_shown(check)
        );
        let sep = DETAIL_SEPARATOR;
        let detail = format!("{SLOTS_LABEL} {slots}{sep}{DIR_LABEL} {dir}{sep}{COMMAND_LABEL} {command}");
        let _ = writeln!(out, "{:width$}{LISTING_GAP}{}", check.name, check.about);
        let _ = writeln!(out, "{:width$}{LISTING_GAP}{detail}", "");
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn strings(parts: &[&str]) -> Vec<String> {
        parts.iter().map(|part| (*part).to_owned()).collect()
    }

    #[test]
    fn names_are_unique() {
        for (i, check) in CHECKS.iter().enumerate() {
            assert!(
                CHECKS[i + 1..].iter().all(|other| other.name != check.name),
                "{}",
                check.name
            );
        }
    }

    #[test]
    fn suites_flags_each_name() {
        let argv = SUITES.argv(Path::new("/j"), &strings(&["npc", "lifts"]));
        assert_eq!(
            argv,
            strings(&[
                RUN_SUITES,
                LOG_FLAG,
                "/j/run_suites.log",
                "--only",
                "npc",
                "--only",
                "lifts"
            ])
        );
        assert_eq!(
            FULL_SUITE.argv(Path::new("/j"), &[]),
            strings(&[RUN_SUITES, LOG_FLAG, "/j/run_suites.log"])
        );
        assert!(SUITES.args_error(&[]).is_some());
        assert!(FULL_SUITE.args_error(&[]).is_none());
    }

    #[test]
    fn district_writes_into_the_job_folder() {
        let argv = DISTRICT.argv(Path::new("/j/x"), &[]);
        assert_eq!(
            argv,
            strings(&[
                "python3",
                "district_plan.py",
                "/j/x/District.svg",
                "/j/x/DistrictPlan.luau"
            ])
        );
        assert_eq!(DISTRICT.workdir, "studio/context");
    }

    #[test]
    fn listing_names_every_check() {
        let text = listing(CHECKS);
        for check in CHECKS {
            assert!(text.contains(check.name), "{text}");
        }
        assert!(
            text.contains("slots WORKERS_MAX of studio/context/seoul_fork.py"),
            "{text}"
        );
    }
}
