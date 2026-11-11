//! The self-test's fixtures, copied from code_quality_test.py under the same names, and its ratchet cases.

use std::collections::BTreeSet;

use crate::py::json::Value;
use crate::ratchet::{NEW_FILE_DEBT, better, keys_absent_everywhere, missing_key_outcome, new_file_debt, worse};
use crate::record::{ANY_CASTS, Analyzed, COUNTS, LITERALS, Record};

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

fn entry(keys: &[&str], value: i128) -> Value {
    Value::Object(keys.iter().map(|k| ((*k).to_owned(), Value::Int(value))).collect())
}

/// Python's `self_test_ratchet` cases, as `(name, passed)`.
pub fn ratchet_cases() -> Vec<(&'static str, bool)> {
    let int = |n| Value::Int(n);
    let zero = entry(&COUNTS, 0);
    let lacking_keys: Vec<&str> = COUNTS.iter().copied().filter(|k| *k != ANY_CASTS).collect();
    let lacking = entry(&lacking_keys, 0);
    let filled = |path: &str, measured: i128, rebaseline: bool, absent: bool| {
        let (note, failure) = missing_key_outcome(path, ANY_CASTS, &int(measured), rebaseline, absent);
        failure.is_none() && note.is_some_and(|n| n.starts_with(&format!("FILLED {path} {ANY_CASTS} {measured} ")))
    };
    let refused = |path: &str, measured: i128, rebaseline: bool, absent: bool| {
        let (note, failure) = missing_key_outcome(path, ANY_CASTS, &int(measured), rebaseline, absent);
        let want = format!("FAIL {ANY_CASTS} {path}: not in the baseline entry (record it with --rebaseline)");
        note.is_none() && failure.as_deref() == Some(want.as_str())
    };
    let absent = |base: Vec<(String, Value)>, paths: &[&str]| {
        let paths: Vec<String> = paths.iter().map(|p| (*p).to_owned()).collect();
        keys_absent_everywhere(&base, &paths).ok()
    };
    let set = |keys: &[&str]| Some(keys.iter().map(|k| (*k).to_owned()).collect::<BTreeSet<String>>());
    let others: Vec<&str> = COUNTS.iter().copied().filter(|k| *k != LITERALS).collect();
    let pair = |a: &Value, b: &Value| vec![("a".to_owned(), a.clone()), ("b".to_owned(), b.clone())];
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
            "a key absent from every entry in scope is new",
            absent(pair(&entry(&[LITERALS], 0), &entry(&[LITERALS], 1)), &["a", "b"]) == set(&others),
        ),
        (
            "a key missing from some entries is not new",
            absent(pair(&zero, &lacking), &["a", "b"]) == set(&[]),
        ),
        (
            "an out-of-scope entry doesn't decide",
            absent(pair(&zero, &lacking), &["b"]) == set(&[ANY_CASTS]),
        ),
        (
            "a full baseline has no new keys",
            absent(vec![("a".to_owned(), zero.clone())], &["a"]) == set(&[]),
        ),
        (
            "a key absent everywhere is filled with its count",
            filled("b", 3, true, true),
        ),
        ("a partial key at 0 is filled", filled("b", 0, true, false)),
        (
            "a partial key above 0 is refused as new-file debt",
            missing_key_outcome("b", ANY_CASTS, &int(2), true, false)
                == (
                    None,
                    Some(format!(
                        "FAIL new-debt b: {NEW_FILE_DEBT} {ANY_CASTS} 2 (the entry lacks the key)"
                    )),
                ),
        ),
        (
            "a normal run refuses a missing key",
            refused("b", 0, false, false) && refused("b", 3, false, true),
        ),
    ]
}
