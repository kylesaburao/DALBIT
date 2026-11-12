//! One event's journal line (the contract's "The line"): `id`, `writer`, `seq`, `t`, `task` (absent for the
//! needs-user kinds), `kind`, then the kind's fields, in that order, ended by `\n`.

use crate::cli::{Kind, Start};
use crate::json::Object;

/// The kinds' names in the line.
pub const KIND_START: &str = "start";
pub const KIND_STEP: &str = "step";
pub const KIND_BLOCK: &str = "block";
pub const KIND_DONE: &str = "done";
pub const KIND_NOTE: &str = "note";
pub const KIND_NEEDS_USER: &str = "needs-user";
pub const KIND_NEEDS_USER_CLEAR: &str = "needs-user-clear";
/// The format of `t`: UTC with milliseconds and `Z`.
pub const TIME_FORMAT: &str = "%Y-%m-%dT%H:%M:%S%.3fZ";
/// Joins the writer and the sequence number in an id.
pub const ID_SEPARATOR: char = ':';

/// The keys every line starts with, in order.
pub const KEY_ID: &str = "id";
pub const KEY_WRITER: &str = "writer";
pub const KEY_SEQ: &str = "seq";
pub const KEY_T: &str = "t";
pub const KEY_TASK: &str = "task";
pub const KEY_KIND: &str = "kind";
/// A start's keys.
pub const KEY_OWNER: &str = "owner";
const KEY_TITLE: &str = "title";
const KEY_PID: &str = "pid";
const KEY_LOG: &str = "log";
const KEY_EXPECT_S: &str = "expect_s";
const KEY_CWD: &str = "cwd";
const KEY_BRANCH: &str = "branch";
const KEY_HOST_PID: &str = "host_pid";
/// The other kinds' keys.
const KEY_STAGE: &str = "stage";
const KEY_N: &str = "n";
const KEY_TOTAL: &str = "total";
const KEY_REASON: &str = "reason";
const KEY_RESULT: &str = "result";
const KEY_SHA: &str = "sha";
const KEY_TEXT: &str = "text";
const KEY_NID: &str = "nid";

/// The current UTC time in the line's format.
pub fn now() -> String {
    chrono::Utc::now().format(TIME_FORMAT).to_string()
}

/// The id of `writer`'s event `seq`: `<writer>:<seq>`.
pub fn id(writer: &str, seq: u64) -> String {
    format!("{writer}{ID_SEPARATOR}{seq}")
}

/// The kind's name in the line.
pub fn kind_name(kind: &Kind) -> &'static str {
    match kind {
        Kind::Start(_) => KIND_START,
        Kind::Step { .. } => KIND_STEP,
        Kind::Block { .. } => KIND_BLOCK,
        Kind::Done { .. } => KIND_DONE,
        Kind::Note { .. } => KIND_NOTE,
        Kind::NeedsUser { .. } => KIND_NEEDS_USER,
        Kind::NeedsUserClear { .. } => KIND_NEEDS_USER_CLEAR,
    }
}

/// The line of `writer`'s event `seq` at time `t`.
pub fn render(writer: &str, seq: u64, t: &str, task: Option<&str>, kind: &Kind) -> String {
    let id = id(writer, seq);
    let mut object = Object::new();
    object
        .string(KEY_ID, &id)
        .string(KEY_WRITER, writer)
        .int(KEY_SEQ, seq)
        .string(KEY_T, t);
    if let Some(task) = task {
        object.string(KEY_TASK, task);
    }
    object.string(KEY_KIND, kind_name(kind));
    match kind {
        Kind::Start(start) => start_fields(&mut object, start),
        Kind::Step { stage, n, total } => {
            object.string(KEY_STAGE, stage).int(KEY_N, *n).int(KEY_TOTAL, *total);
        }
        Kind::Block { reason } => {
            object.string(KEY_REASON, reason);
        }
        Kind::Done { result, sha } => {
            object.string(KEY_RESULT, result.as_str());
            if let Some(sha) = sha {
                object.string(KEY_SHA, sha);
            }
        }
        Kind::Note { text } => {
            object.string(KEY_TEXT, text);
        }
        Kind::NeedsUser { id: given, text } => {
            object
                .string(KEY_NID, given.as_deref().unwrap_or(&id))
                .string(KEY_TEXT, text);
        }
        Kind::NeedsUserClear { nid } => {
            object.string(KEY_NID, nid);
        }
    }
    object.line()
}

fn start_fields(object: &mut Object, start: &Start) {
    object.string(KEY_OWNER, &start.owner).string(KEY_TITLE, &start.title);
    if let Some(pid) = start.pid {
        object.int(KEY_PID, u64::from(pid));
    }
    if let Some(log) = &start.log {
        object.string(KEY_LOG, log);
    }
    if let Some(expect_s) = start.expect_s {
        object.int(KEY_EXPECT_S, expect_s);
    }
    object.string(KEY_CWD, &start.cwd);
    if let Some(branch) = &start.branch {
        object.string(KEY_BRANCH, branch);
    }
    object.int(KEY_HOST_PID, u64::from(start.host_pid));
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::cli::Outcome;

    const T: &str = "2026-11-11T23:01:02.345Z";

    #[test]
    fn a_start_line_has_the_contract_key_order() {
        let start = Start {
            owner: "b4".into(),
            title: "mcheck".into(),
            pid: Some(42),
            log: Some("/tmp/x.log".into()),
            expect_s: Some(2400),
            cwd: "/w".into(),
            branch: Some("b4-63".into()),
            host_pid: 7,
        };
        let line = render("b4", 12, T, Some("63/mcheck"), &Kind::Start(start));
        assert_eq!(
            line,
            "{\"id\":\"b4:12\",\"writer\":\"b4\",\"seq\":12,\"t\":\"2026-11-11T23:01:02.345Z\",\"task\":\"63/mcheck\",\
             \"kind\":\"start\",\"owner\":\"b4\",\"title\":\"mcheck\",\"pid\":42,\"log\":\"/tmp/x.log\",\
             \"expect_s\":2400,\"cwd\":\"/w\",\"branch\":\"b4-63\",\"host_pid\":7}\n"
        );
    }

    #[test]
    fn needs_user_takes_its_own_id_unless_given_and_has_no_task() {
        let kind = Kind::NeedsUser {
            id: None,
            text: "upload".into(),
        };
        let line = render("main", 3, T, None, &kind);
        assert!(line.contains("\"kind\":\"needs-user\",\"nid\":\"main:3\",\"text\":\"upload\"}"));
        assert!(!line.contains("\"task\""));
        let done = Kind::Done {
            result: Outcome::Fail,
            sha: Some("abcd".into()),
        };
        assert!(render("b4", 1, T, Some("x"), &done).ends_with("\"result\":\"fail\",\"sha\":\"abcd\"}\n"));
    }

    #[test]
    fn now_has_the_contract_format() {
        let t = now();
        assert_eq!(t.len(), T.len());
        assert!(t.ends_with('Z'));
    }
}
