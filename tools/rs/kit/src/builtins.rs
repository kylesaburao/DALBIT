//! Luau's and the engine's globals: which names are globals, the constants and pure calls Kit's static values use
//! (computed exactly), and how a builtin treats its arguments when the evaluator traces what a call may change.

use crate::heap::Val;
use crate::value::{Color3, Vector3};

/// The globals of Luau's libraries and the Roblox engine a module may name.
pub const GLOBALS: [&str; 64] = [
    "assert",
    "error",
    "print",
    "warn",
    "type",
    "typeof",
    "tostring",
    "tonumber",
    "pairs",
    "ipairs",
    "next",
    "select",
    "pcall",
    "xpcall",
    "require",
    "setmetatable",
    "getmetatable",
    "rawget",
    "rawset",
    "rawequal",
    "rawlen",
    "unpack",
    "math",
    "table",
    "string",
    "utf8",
    "bit32",
    "os",
    "coroutine",
    "task",
    "debug",
    "buffer",
    "game",
    "workspace",
    "script",
    "plugin",
    "shared",
    "_G",
    "Enum",
    "Instance",
    "Color3",
    "Vector3",
    "Vector2",
    "CFrame",
    "UDim",
    "UDim2",
    "BrickColor",
    "NumberRange",
    "NumberSequence",
    "NumberSequenceKeypoint",
    "ColorSequence",
    "ColorSequenceKeypoint",
    "TweenInfo",
    "Rect",
    "Ray",
    "Region3",
    "PhysicalProperties",
    "Font",
    "Random",
    "DateTime",
    "tick",
    "time",
    "RaycastParams",
    "OverlapParams",
];
/// The `Enum` global, whose fields are enum types.
pub const ENUM: &str = "Enum";
/// Namespaces whose functions only read their arguments and return new values.
const CONTAINED_NAMESPACES: [&str; 24] = [
    "math.",
    "string.",
    "utf8.",
    "bit32.",
    "os.",
    "Color3.",
    "Vector3.",
    "Vector2.",
    "CFrame.",
    "UDim.",
    "UDim2.",
    "BrickColor.",
    "NumberRange.",
    "NumberSequence.",
    "NumberSequenceKeypoint.",
    "ColorSequence.",
    "ColorSequenceKeypoint.",
    "TweenInfo.",
    "Rect.",
    "Ray.",
    "Region3.",
    "PhysicalProperties.",
    "Font.",
    "DateTime.",
];
/// Functions that only read their arguments and return new values.
const CONTAINED: [&str; 14] = [
    "tostring",
    "tonumber",
    "type",
    "typeof",
    "print",
    "warn",
    "error",
    "rawequal",
    "rawlen",
    "table.find",
    "table.concat",
    "Instance.new",
    "tick",
    "time",
];
/// Functions that return their arguments or parts of them, so an argument escapes where the result does.
const PASS_THROUGH: [&str; 10] = [
    "assert",
    "select",
    "table.clone",
    "table.freeze",
    "table.unpack",
    "unpack",
    "rawget",
    "next",
    "pairs",
    "ipairs",
];

/// The builtins the evaluator computes, and the constant fields it knows, by path.
/// `Color3.fromRGB`.
pub const COLOR3_FROM_RGB: &str = "Color3.fromRGB";
/// `Color3.new`.
pub const COLOR3_NEW: &str = "Color3.new";
/// `Vector3.new`.
pub const VECTOR3_NEW: &str = "Vector3.new";
/// `table.freeze`.
pub const TABLE_FREEZE: &str = "table.freeze";
/// `math.max`.
pub const MATH_MAX: &str = "math.max";
/// `math.min`.
pub const MATH_MIN: &str = "math.min";
/// `math.abs`.
pub const MATH_ABS: &str = "math.abs";
/// `math.floor`.
pub const MATH_FLOOR: &str = "math.floor";
/// `math.ceil`.
pub const MATH_CEIL: &str = "math.ceil";
/// `math.sqrt`.
pub const MATH_SQRT: &str = "math.sqrt";
/// `math.rad`.
pub const MATH_RAD: &str = "math.rad";
/// `math.round`.
pub const MATH_ROUND: &str = "math.round";
/// `math.clamp`.
pub const MATH_CLAMP: &str = "math.clamp";
/// `math.pi`.
pub const MATH_PI: &str = "math.pi";
/// `math.huge`.
pub const MATH_HUGE: &str = "math.huge";
/// `Vector3.zero`.
pub const VECTOR3_ZERO: &str = "Vector3.zero";
/// `Vector3.one`.
pub const VECTOR3_ONE: &str = "Vector3.one";
/// `table.clone`, which the evaluator computes itself (it makes a table).
pub const TABLE_CLONE: &str = "table.clone";

/// How a callee treats its arguments, for tracing what a call may change.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ArgUse {
    /// It only reads them.
    Contained,
    /// It returns them or parts of them: they escape where the call's result does.
    PassThrough,
    /// It may keep or change them (a Luau function, `table.insert`, `pcall`, an engine method).
    Escapes,
}

/// How the builtin at `path` treats its arguments.
pub fn arg_use(path: &str) -> ArgUse {
    if CONTAINED.contains(&path) || CONTAINED_NAMESPACES.iter().any(|ns| path.starts_with(ns)) {
        ArgUse::Contained
    } else if PASS_THROUGH.contains(&path) {
        ArgUse::PassThrough
    } else {
        ArgUse::Escapes
    }
}

/// The value of a constant global field (`math.pi`, `math.huge`, `Vector3.zero`, `Vector3.one`).
pub fn constant(path: &str) -> Option<Val> {
    let v = match path {
        MATH_PI => Val::Num(std::f64::consts::PI),
        MATH_HUGE => Val::Num(f64::INFINITY),
        VECTOR3_ZERO => Val::Vector3(Vector3 { x: 0.0, y: 0.0, z: 0.0 }),
        VECTOR3_ONE => Val::Vector3(Vector3 { x: 1.0, y: 1.0, z: 1.0 }),
        _ => return None,
    };
    Some(v)
}

/// The value of calling the builtin at `path` with `args`, for the calls Kit's static values use; `None` for any
/// other call or arguments of other types (the value is then known only when Kit runs).
pub fn call(path: &str, args: &[Val]) -> Option<Val> {
    if path == TABLE_FREEZE {
        return match args {
            [table @ Val::Table(_)] => Some(table.clone()),
            _ => None,
        };
    }
    let nums: Option<Vec<f64>> = args
        .iter()
        .map(|a| if let Val::Num(n) = a { Some(*n) } else { None })
        .collect();
    let nums = nums?;
    let three = || {
        let at = |i: usize| nums.get(i).copied().unwrap_or(0.0);
        (nums.len() <= 3).then(|| (at(0), at(1), at(2)))
    };
    let one = || if let [x] = nums.as_slice() { Some(*x) } else { None };
    let v = match path {
        COLOR3_FROM_RGB => three().map(|(r, g, b)| Val::Color3(Color3::from_rgb(r, g, b)))?,
        COLOR3_NEW => three().map(|(r, g, b)| Val::Color3(Color3 { r, g, b }))?,
        VECTOR3_NEW => three().map(|(x, y, z)| Val::Vector3(Vector3 { x, y, z }))?,
        // Luau's math.max and math.min keep the first argument unless a later one compares greater (or less).
        MATH_MAX => Val::Num(nums.iter().copied().reduce(|r, x| if x > r { x } else { r })?),
        MATH_MIN => Val::Num(nums.iter().copied().reduce(|r, x| if x < r { x } else { r })?),
        MATH_ABS => Val::Num(one()?.abs()),
        MATH_FLOOR => Val::Num(one()?.floor()),
        MATH_CEIL => Val::Num(one()?.ceil()),
        MATH_SQRT => Val::Num(one()?.sqrt()),
        MATH_RAD => Val::Num(one()?.to_radians()),
        // Luau's math.round rounds halves away from zero, as f64::round does.
        MATH_ROUND => Val::Num(one()?.round()),
        MATH_CLAMP => match nums.as_slice() {
            [x, lo, hi] if lo <= hi => Val::Num(x.max(*lo).min(*hi)),
            _ => return None,
        },
        _ => return None,
    };
    Some(v)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn argument_use_by_path() {
        assert_eq!(arg_use("math.max"), ArgUse::Contained);
        assert_eq!(arg_use("table.find"), ArgUse::Contained);
        assert_eq!(arg_use("table.clone"), ArgUse::PassThrough);
        assert_eq!(arg_use("table.insert"), ArgUse::Escapes);
        assert_eq!(arg_use("pcall"), ArgUse::Escapes);
    }

    #[test]
    fn pure_calls_compute_exactly() {
        let n = |v: f64| Val::Num(v);
        assert_eq!(call("math.max", &[n(1.0), n(3.0), n(2.0)]), Some(n(3.0)));
        assert_eq!(call("math.ceil", &[n(2.5)]), Some(n(3.0)));
        assert_eq!(call("math.round", &[n(-2.5)]), Some(n(-3.0)));
        assert_eq!(
            call("Vector3.new", &[n(1.0)]),
            Some(Val::Vector3(Vector3 { x: 1.0, y: 0.0, z: 0.0 }))
        );
        assert_eq!(call("math.max", &[]), None);
        assert_eq!(call("math.abs", &[Val::Nil]), None);
        assert_eq!(call("string.rep", &[n(1.0)]), None);
    }
}
