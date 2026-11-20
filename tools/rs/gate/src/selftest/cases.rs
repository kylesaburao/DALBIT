//! The self-test's fixtures, copied from code_quality_test.py under the same names, and the ratchet's cases.

use crate::exceptions::{Exception, parse as parse_exceptions};
use crate::py::json::Value;
use crate::ratchet::{Judged, better, judge, new_file_debt, worse};
use crate::record::{ANALYZE, ANY_CASTS, Analyzed, LITERALS, Record, STRICT, TOO_COMPLEX};

/// Python's `SELF_TEST_COUNTS`.
pub const SELF_TEST_COUNTS: [(&str, u64); 31] = [
    ("x:GetAttribute(\"A\")", 1),
    ("x:SetAttribute('A', 1)", 1),
    ("x:GetAttributeChangedSignal(\"A\"):Connect(f)", 1),
    ("x:WaitForChild(\"A\")", 1),
    ("x:WaitForChild(\"A\", 5)", 1),
    ("x:FindFirstChild(\"A\")", 1),
    ("x:FindFirstChild(\"A\", true)", 1),
    ("x:FindFirstChildOfClass(\"Humanoid\")", 1),
    ("CollectionService:GetTagged(\"T\")", 1),
    ("CollectionService:HasTag(x, \"T\")", 1),
    ("x:HasTag(\"T\")", 1),
    ("CollectionService:AddTag(x, \"T\")", 1),
    ("x:AddTag(\"T\")", 1),
    ("x:WaitForChild\"A\"", 1),
    ("if x.Name == \"A\" then end", 1),
    ("if x.Name ~= 'A' then end", 1),
    ("if \"A\" == x.Name then end", 1),
    ("if \"A\" ~= a.b[1].Name then end", 1),
    ("x:GetAttribute(ATTR.X)", 0),
    ("x:GetAttribute(name)", 0),
    ("CollectionService:HasTag(x, TAG)", 0),
    ("x:FindFirstChild([[A]])", 0),
    ("x:FindFirstChild(`A{n}`)", 0),
    ("-- x:GetAttribute(\"A\")", 0),
    ("--[[ x:GetAttribute(\"A\")\nx.Name == \"A\" ]]", 0),
    ("--[==[ x:GetAttribute(\"A\") ]] x.Name == \"A\" ]==]", 0),
    ("local s = 'x:GetAttribute(\"A\")'", 0),
    ("local s = \"x.Name == \\\"A\\\"\"", 0),
    ("local s = [[x:WaitForChild(\"A\")]]", 0),
    ("if \"A\" == x.Name:lower() then end", 0),
    (
        "local v = (y :: any):GetAttribute(\"A\") -- and a comment x:GetAttribute(\"B\")",
        1,
    ),
];
/// Python's `SELF_TEST_ANY`.
pub const SELF_TEST_ANY: [(&str, u64); 18] = [
    ("local v = x :: any", 1),
    ("local v = x::any", 1),
    ("local v = (x :: any).y", 1),
    ("local v = x :: any?", 1),
    ("local v = x :: any | nil", 1),
    ("local v = (a :: any) + (b ::any)", 2),
    ("local v = x :: anything", 0),
    ("local v = x :: AnyThing", 0),
    ("local v = x :: {any}", 0),
    ("local v: any = x", 0),
    ("-- local v = x :: any", 0),
    ("--[[ local v = x :: any ]]", 0),
    ("--[==[ x :: any ]] x :: any ]==]", 0),
    ("local s = \"x :: any\"", 0),
    ("local s = 'x::any'", 0),
    ("local s = [[x :: any]]", 0),
    ("local s = `x :: any`", 0),
    ("local v = x :: any -- y :: any \"z :: any\"", 1),
];
/// Python's `SELF_TEST_ANALYZE_PATH`.
pub const SELF_TEST_ANALYZE_PATH: &str = "studio/a/M.luau";
/// Python's `SELF_TEST_ANALYZE_ABS`.
pub const SELF_TEST_ANALYZE_ABS: &str = "/repo/studio/a/M.luau";
/// Python's `SELF_TEST_ANALYZE`.
pub const SELF_TEST_ANALYZE: [(&[&str], Analyzed); 9] = [
    (
        &["/repo/studio/a/M.luau [game/S/M]:3:1-4: (W0) TypeError: x"],
        Analyzed::Count(1),
    ),
    (&["studio/a/M.luau:3:1-4: (W0) LocalShadow: x"], Analyzed::Count(1)),
    (&["/repo/studio/a/M.luau:3:1: (E0) SyntaxError: x"], Analyzed::Count(1)),
    (
        &["/repo/studio/a/Other.luau [game/S/Other]:3:1-4: (W0) TypeError: x"],
        Analyzed::Count(0),
    ),
    (
        &["studio/a/M.luau.bak:3:1: (W0) x", "studio/a/MM.luau:3:1: (W0) x"],
        Analyzed::Count(0),
    ),
    (
        &[
            "[INFO] Loading definitions file: @roblox",
            "[WARN] client does not allow",
            "  {any} | {|  |}",
        ],
        Analyzed::Count(0),
    ),
    (
        &["/repo/studio/a/Other.luau:1:1: (E0) CodeTooComplex: Code is too complex to typecheck!"],
        Analyzed::Count(0),
    ),
    (
        &["/repo/studio/a/M.luau [game/S/M]:1:1: (E0) CodeTooComplex: Code is too complex to typecheck!"],
        Analyzed::TooComplex,
    ),
    (
        &["/repo/studio/a/M.luau: code is too complex to typecheck"],
        Analyzed::TooComplex,
    ),
];
/// `analyze_target`'s arguments: path, absolute path, real path, repo.
pub type TargetArgs = (&'static str, &'static str, &'static str, &'static str);
/// Python's `SELF_TEST_TARGET`: `analyze_target`'s arguments and the target it gives.
pub const SELF_TEST_TARGET: [(TargetArgs, (&str, &str)); 3] = [
    (
        (
            "studio/a/M.luau",
            "/repo/studio/a/M.luau",
            "/repo/studio/a/M.luau",
            "/repo",
        ),
        ("studio/a/M.luau", "/repo/studio/a/M.luau"),
    ),
    (
        (
            "studio/s/Shared/M.luau",
            "/repo/studio/s/Shared/M.luau",
            "/repo/studio/a/M.luau",
            "/repo",
        ),
        ("studio/a/M.luau", "/repo/studio/a/M.luau"),
    ),
    (
        (
            "studio/s/Shared/B/P.luau",
            "/repo/studio/s/Shared/B/P.luau",
            "/repo/studio/a/B/P.luau",
            "/repo",
        ),
        ("studio/a/B/P.luau", "/repo/studio/a/B/P.luau"),
    ),
];
/// Python's `SELF_TEST_STRICT`.
pub const SELF_TEST_STRICT: [(&[u8], bool); 6] = [
    (b"--!strict\nlocal x = 1\n", true),
    (b"--!strict\r\nlocal x = 1\n", true),
    (b"\n--!strict\nlocal x = 1\n", false),
    (b"\xef\xbb\xbf--!strict\n", false),
    (b"--!nonstrict\n", false),
    (b"local x = 1 --!strict\n", false),
];
/// Python's `SELF_TEST_LOCK_HELD`: an environment and whether a parent holds the slot.
pub const SELF_TEST_LOCK_HELD: [(&[(&str, &str)], bool); 4] = [
    (&[], false),
    (&[("MOONLIGHT_LOCK_HELD", "4242")], true),
    (&[("MOONLIGHT_LOCK_HELD", "")], false),
    (&[("MOONLIGHT_LOCK_HELD", "yes")], false),
];

fn record(any_casts: u64) -> Record {
    Record {
        strict: false,
        literals: 0,
        analyze: Analyzed::Count(0),
        selene_errors: 0,
        selene_warnings: 0,
        stylua_hunks: 0,
        any_casts,
    }
}

/// The file the ratchet's cases judge.
const PATH: &str = "studio/a/B.luau";

/// The ratchet's cases, as `(name, passed)`.
pub fn ratchet_cases() -> Vec<(&'static str, bool)> {
    let int = |n| Value::Int(n);
    let accepted = |key: &str, from: Value, to: Value| Exception {
        path: PATH.to_owned(),
        key: key.to_owned(),
        from,
        to,
        words: "the user, fixture".to_owned(),
    };
    let raise = [accepted(LITERALS, int(2), int(3))];
    let unstrict = [accepted(STRICT, Value::Bool(true), Value::Bool(false))];
    fn judged<'a>(key: &str, now: Value, old: Value, all: &'a [Exception]) -> Option<Judged<'a>> {
        judge(PATH, key, &now, &old, all).ok()
    }
    let allowed = |j: Option<Judged>| matches!(j, Some(Judged::Allowed(..)));
    let failed = |j: Option<Judged>| matches!(j, Some(Judged::Fail(_)));
    vec![
        (
            "any_casts rise fails",
            worse(ANY_CASTS, &int(2), &int(1)).is_ok_and(|w| w.is_some()),
        ),
        (
            "any_casts equal passes",
            worse(ANY_CASTS, &int(1), &int(1)).is_ok_and(|w| w.is_none()),
        ),
        (
            "any_casts drop is better",
            better(ANY_CASTS, &int(0), &int(1)).unwrap_or(false),
        ),
        (
            "new file with a cast carries debt",
            new_file_debt(&record(1)) == format!("{ANY_CASTS} 1"),
        ),
        ("new file at zero carries none", new_file_debt(&record(0)).is_empty()),
        (
            "a drop passes with no exception",
            judged(LITERALS, int(1), int(2), &[]) == Some(Judged::Pass),
        ),
        (
            "a rise with no exception fails",
            failed(judged(LITERALS, int(3), int(2), &[])),
        ),
        (
            "an accepted raise passes up to its value",
            allowed(judged(LITERALS, int(3), int(2), &raise)),
        ),
        (
            "a rise past the accepted value fails",
            failed(judged(LITERALS, int(4), int(2), &raise)),
        ),
        (
            "an exception from another base value doesn't apply",
            failed(judged(LITERALS, int(3), int(1), &raise)),
        ),
        (
            "an exception for another key doesn't apply",
            failed(judged(ANY_CASTS, int(3), int(2), &raise)),
        ),
        (
            "an accepted loss of strict passes",
            allowed(judged(STRICT, Value::Bool(false), Value::Bool(true), &unstrict)),
        ),
        (
            "a numeric analyze count turned too complex fails",
            failed(judged(ANALYZE, Value::Str(TOO_COMPLEX.to_owned()), int(0), &[])),
        ),
        (
            "an exceptions line needs five fields",
            parse_exceptions("studio/a/B.luau\tliterals\t2\t3\n").is_err(),
        ),
    ]
}
