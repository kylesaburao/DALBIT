//! Parity with the Python generators' reading of Kit: a sample of paths the seoul, district and plan generators read
//! (Kit.Detail, Kit.LiftHall, Kit.Lifts, Kit.House, Kit.Moon, Kit.SeoulTowerKit, Kit.SkyArt, Kit.Palette and
//! Kit.Finish), each read from the real studio/build/Kit.luau by this crate and by a Python reference that takes Kit's
//! text from `studio/gates/kit_source.py` (`python3 -I`, sys.path set to studio/gates, no seoul module imported) and
//! reads each value the way the generators' readers do: a number from its one assignment (in its block's constructor,
//! as `Kit.T.X =`, or through a `local d = Kit.T` alias), its references to other Kit and Plan numbers substituted and
//! its `+ - * /` arithmetic evaluated (seoul_stadium_checks.kit_number, seoul_below_luau.LuauValues); a string, a
//! list, an `rgb(...)` colour or a palette swatch from its constructor's text. Numbers must agree bit for bit,
//! strings exactly. A missing python3 or a path the reference can't read fails the test.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use kit::{Key, Kit, Value};

/// The interpreter, run isolated (`-I`).
const PYTHON: &str = "python3";
/// The folder holding kit_source.py, relative to the repo root.
const GATES: &str = "studio/gates";
/// The fewest paths the sample holds (brief 62's kit item).
const MIN_SAMPLE: usize = 50;
/// A reference line's fields: kind, path, status, value.
const FIELDS: usize = 4;
/// The status of a value the reference read.
const OK: &str = "ok";

/// The sample: (kind, dotted path). Kinds: `num` a number, `str` a string, `list` a list of numbers, `color` an
/// `rgb(...)` value, `rgb` a palette swatch `{ M.<material>, rgb(...), Transparency = ... }`, `same` a Kit.Finish
/// entry that is a Kit.Palette swatch (the value is the swatch's name).
const SAMPLE: &[(&str, &str)] = &[
    ("num", "Detail.JOINT_TOL"),
    ("num", "Detail.COPLANAR_SET"),
    ("num", "Detail.COPLANAR_TOL"),
    ("num", "Detail.SEAM_W"),
    ("num", "Detail.JOINT_ASPECT"),
    ("num", "Detail.JOINT_SECTION"),
    ("num", "Detail.INLAY_STEP"),
    ("num", "Detail.SHOE_H"),
    ("num", "Detail.SHOE_D"),
    ("num", "Detail.GLASS_T"),
    ("num", "Detail.LAPTOP_W"),
    ("num", "Detail.LAPTOP_D"),
    ("num", "Detail.EQUIP_INSET"),
    ("num", "Detail.DECK_D"),
    ("num", "Detail.MIXER_H"),
    ("num", "Detail.BRASS_LINE"),
    ("num", "Detail.BRASS_LINE_D"),
    ("num", "Detail.FRAME_W"),
    ("num", "Detail.DIFFUSER_T"),
    ("num", "Detail.COVE_DROP"),
    ("num", "Detail.COVE_D"),
    ("num", "Detail.FINISH_T"),
    ("num", "Detail.GLOW_W"),
    ("num", "Detail.RECESS"),
    ("num", "Detail.SEAT_T"),
    ("num", "Detail.WALL_SHELF_T"),
    ("num", "Detail.PANELLING_D"),
    ("num", "Detail.LEAF_T"),
    ("num", "Detail.TREE_H"),
    ("num", "Detail.UMBRA_POT_H"),
    ("num", "Detail.LOBBY_CEILING_T"),
    ("num", "Detail.BEAM_CORE_W"),
    ("num", "Detail.BEAM_GLOW_T"),
    ("num", "Detail.BEAM_GLOW_W"),
    ("num", "Detail.BEAM_T"),
    ("num", "Detail.LASER_T"),
    ("num", "Detail.LASER_WIDTH"),
    ("num", "Detail.LASER_HEAD_CLEAR"),
    ("num", "Detail.MOON_D"),
    ("num", "Detail.SEOK_EAVE"),
    ("num", "Detail.HANJI_W"),
    ("num", "Detail.MOON_CLEAR"),
    ("num", "Detail.PLANTER_TREE_LEAN"),
    ("num", "Detail.PLANTER_TREE_LEVELS"),
    ("num", "Detail.PLANTER_TREE_STEMS"),
    ("num", "Detail.PLANTER_TREE_TAPER"),
    ("num", "Detail.PLANTER_TREE_TRUNK"),
    ("num", "LiftHall.SLAT_W"),
    ("num", "LiftHall.CEIL_D"),
    ("num", "LiftHall.SLAT_PITCH"),
    ("num", "LiftHall.BACK_T"),
    ("num", "LiftHall.REVEAL"),
    ("num", "LiftHall.MOUNT_Z"),
    ("num", "LiftHall.DOOR_SET"),
    ("num", "Lifts.CallDistance"),
    ("num", "Lifts.GroundN"),
    ("num", "Lifts.Dwell"),
    ("num", "Lifts.DoorHoldMax"),
    ("num", "Lifts.CarGap"),
    ("num", "Lifts.CarH"),
    ("num", "Lifts.FrontStep"),
    ("num", "Lifts.CarFront"),
    ("num", "Lifts.CarWall"),
    ("num", "Lifts.CarFloorT"),
    ("num", "Lifts.CarCeilingT"),
    ("num", "House.AgentRadius"),
    ("num", "SLICE.y1"),
    ("num", "Moon.BezelD"),
    ("num", "Moon.BezelW"),
    ("list", "Moon.Upper"),
    ("list", "Moon.Lower"),
    ("num", "SeoulTowerKit.GLASS_SET"),
    ("num", "SeoulTowerKit.PIER_SLOTS"),
    ("num", "SeoulTowerKit.SLOT_W"),
    ("num", "SeoulTowerKit.BAND_H"),
    ("num", "SeoulTowerKit.BAND_PROUD"),
    ("num", "SeoulTowerKit.BAND_LIFT"),
    ("num", "SeoulTowerKit.BAND_TIP"),
    ("num", "SeoulTowerKit.CAP_T"),
    ("num", "SeoulTowerKit.BRACKET_STEP"),
    ("num", "SkyArt.Ink1"),
    ("num", "SkyArt.Ink2"),
    ("num", "SkyArt.Ink3"),
    ("num", "SkyArt.Ink4"),
    ("color", "SkyArt.Paper"),
    ("color", "SkyArt.K"),
    ("str", "Lifts.Service.DoorName"),
    ("str", "Lifts.TowerFloors.Terrace.en"),
    ("num", "Lifts.TowerFloors.Terrace.storey"),
    ("str", "SkyArt.Tag"),
    ("str", "SkyArt.QueueModule"),
    ("rgb", "Palette.Brass"),
    ("rgb", "Palette.Glass"),
    ("rgb", "Palette.Stone"),
    ("rgb", "Palette.Fabric"),
    ("rgb", "Palette.Water"),
    ("rgb", "Palette.Hood"),
    ("rgb", "Palette.Ember"),
    ("rgb", "Palette.Walnut"),
    ("rgb", "Palette.Oak"),
    ("rgb", "Palette.Black"),
    ("rgb", "Palette.Concrete"),
    ("rgb", "Palette.Invisible"),
    ("same", "Finish.GrillRim"),
    ("same", "Finish.LobbyFloor"),
    ("same", "Finish.LobbyWall"),
    ("same", "Finish.LiftDoor"),
    ("same", "Finish.ServiceDoor"),
    ("same", "Finish.KitchenWall"),
    ("same", "Finish.HwaWall"),
    ("same", "Finish.UmbraFloor"),
];

/// The Python reference: reads `kind<TAB>path` lines on stdin and prints `kind<TAB>path<TAB>ok|err<TAB>value`.
const REFERENCE: &str = r##"import ast, os, re, sys
gates, repo = sys.argv[1], sys.argv[2]
sys.path.insert(0, gates)
from kit_source import kit_files, kit_text

IDENT = r"[A-Za-z_][A-Za-z0-9_]*"
FILES = kit_files(repo)
TEXT = re.sub(r"--[^\n]*", "", kit_text(repo))
PALETTE = re.sub(r"--[^\n]*", "", FILES[1][1])
with open(os.path.join(repo, "studio/build/Plan.luau"), encoding="utf-8") as f:
    PLAN = re.sub(r"--[^\n]*", "", f.read())
ARITH = (ast.Expression, ast.BinOp, ast.UnaryOp, ast.Constant, ast.Add, ast.Sub, ast.Mult, ast.Div, ast.USub, ast.UAdd)

def block(text, header):
    m = re.search(header, text, re.M)
    if m is None:
        raise ValueError("no %s" % header)
    start = text.index("{", m.end() - 1)
    depth = 0
    for i in range(start, len(text)):
        depth += {"{": 1, "}": -1}.get(text[i], 0)
        if depth == 0:
            return text[start:i + 1]
    raise ValueError("unclosed %s" % header)

def fields(table):
    parts, cur, depth = [], [], 0
    for ch in table[1:-1]:
        depth += {"{": 1, "(": 1, "}": -1, ")": -1}.get(ch, 0)
        if ch == "," and depth == 0:
            parts.append("".join(cur)); cur = []
        else:
            cur.append(ch)
    parts.append("".join(cur))
    out, items = {}, []
    for part in parts:
        m = re.match(r"\s*(%s)\s*=\s*(.+?)\s*$" % IDENT, part, re.S)
        if m is not None:
            out[m.group(1)] = m.group(2)
        elif part.strip():
            items.append(part.strip())
    return out, items

PLAN_FIELDS = fields(block(PLAN, r"^return\s*\{"))[0]

def scopes():
    out = []
    for m in re.finditer(r"^([ \t]*)local\s+(%s)\s*=\s*Kit\.(%s)\s*$" % (IDENT, IDENT), TEXT, re.M):
        indent, end = m.group(1), len(TEXT)
        if indent:
            pos = TEXT.find("\n", m.end())
            while pos != -1:
                nxt = TEXT.find("\n", pos + 1)
                line = TEXT[pos + 1:] if nxt == -1 else TEXT[pos + 1:nxt]
                if line.strip() and not line.startswith(indent):
                    end = pos + 1
                    break
                pos = nxt
        out.append((m.group(2), m.group(3), m.end(), end))
    return out
SCOPES = scopes()

def assignment(table, name):
    rhs = r"\s*=\s*([^,\n]+?)\s*,?\s*$"
    found = [(m.group(1), m.start()) for m in re.finditer(r"^\s*Kit\.%s\.%s%s" % (table, name, rhs), TEXT, re.M)]
    m = re.search(r"^Kit\.%s\s*=\s*\{" % table, TEXT, re.M)
    if m is not None:
        span = block(TEXT, r"^Kit\.%s\s*=\s*\{" % table)
        own, _ = fields(span)
        if name in own:
            found.append((own[name].rstrip(","), m.start()))
    for alias, tbl, start, end in SCOPES:
        if tbl == table:
            for m in re.finditer(r"^\s*%s\.%s%s" % (alias, name, rhs), TEXT[start:end], re.M):
                found.append((m.group(1), start + m.start()))
    if len(found) != 1:
        raise ValueError("Kit.%s.%s assigned %d times" % (table, name, len(found)))
    return found[0]

def number_expr(src, at, depth=0):
    if depth > 8:
        raise ValueError("loop")
    aliases = {a: t for a, t, s, e in SCOPES if s <= at < e}
    src = re.sub(r"\bPlan\.(%s)\[(\d+)\]" % IDENT, lambda m: repr(number_expr(fields(PLAN_FIELDS[m.group(1)])[1][int(m.group(2)) - 1], 0, depth + 1)), src)
    src = re.sub(r"\bPlan\.(%s)" % IDENT, lambda m: repr(number_expr(PLAN_FIELDS[m.group(1)], 0, depth + 1)), src)
    src = re.sub(r"\bKit\.(%s)\.(%s)" % (IDENT, IDENT), lambda m: repr(number(m.group(1), m.group(2), depth + 1)), src)
    src = re.sub(r"(?<![\w.])(%s)\.(%s)" % (IDENT, IDENT),
                 lambda m: repr(number(aliases[m.group(1)], m.group(2), depth + 1)) if m.group(1) in aliases else m.group(0), src)
    tree = ast.parse(src.strip(), mode="eval")
    if not all(isinstance(n, ARITH) for n in ast.walk(tree)):
        raise ValueError("not arithmetic: %r" % src)
    return float(eval(compile(tree, "kitref", "eval")))

def number(table, name, depth=0):
    src, at = assignment(table, name)
    return number_expr(src, at, depth)

def nested(path):
    m = re.search(r"^Kit\.%s\s*=\s*([^\n{]+?)\s*$" % r"\.".join(path), TEXT, re.M)
    if m is not None:
        return m.group(1)
    for cut in range(len(path), 0, -1):
        header = r"^Kit\.%s\s*=\s*\{" % r"\.".join(path[:cut])
        if re.search(header, TEXT, re.M):
            break
    src = block(TEXT, header)
    for key in path[cut:]:
        own, items = fields(src)
        src = own[key] if not key.isdigit() else items[int(key) - 1]
    return src.strip()

def swatch(name):
    own, _ = fields(block(PALETTE, r"^local Palette\b[^\n]*= \{"))
    m = re.fullmatch(r"\{\s*M\.(\w+),\s*rgb\((\d+),\s*(\d+),\s*(\d+)\)(.*)\}", own[name].strip(), re.S)
    extra = dict((k, float(v)) for k, v in re.findall(r"(\w+)\s*=\s*(-?[\d.]+)", m.group(5)))
    return m.group(1), [int(m.group(i)) for i in (2, 3, 4)], extra

for line in sys.stdin.read().splitlines():
    kind, path = line.split("\t")[0], line.split("\t")[1].split(".")
    try:
        if kind == "num":
            value = repr(number(path[0], path[1])) if len(path) == 2 else repr(number_expr(nested(path), 0))
        elif kind == "str":
            m = re.fullmatch(r'"([^"\n]*)"', nested(path))
            value = m.group(1)
        elif kind == "list":
            value = " ".join(repr(float(v)) for v in re.fullmatch(r"\{([^{}]*)\}", nested(path)).group(1).split(","))
        elif kind == "color":
            value = " ".join(re.fullmatch(r"rgb\((\d+),\s*(\d+),\s*(\d+)\)", nested(path)).groups())
        elif kind == "same":
            value = re.fullmatch(r"Kit\.Palette\.(\w+)", nested(path)).group(1)
        elif kind == "rgb":
            material, rgb, extra = swatch(path[1])
            value = " ".join([material] + [str(c) for c in rgb] + ["%s=%r" % kv for kv in sorted(extra.items())])
        print("%s\t%s\tok\t%s" % (kind, ".".join(path), value))
    except Exception as e:
        print("%s\t%s\terr\t%s" % (kind, ".".join(path), str(e).replace("\t", " ").replace("\n", " ")))
"##;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

fn reference(repo: &Path) -> Vec<Vec<String>> {
    let mut child = Command::new(PYTHON)
        .args(["-I", "-c", REFERENCE])
        .arg(repo.join(GATES))
        .arg(repo)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .expect("python3 runs");
    let input: String = SAMPLE.iter().map(|(kind, path)| format!("{kind}\t{path}\n")).collect();
    child.stdin.take().unwrap().write_all(input.as_bytes()).unwrap();
    let out = child.wait_with_output().unwrap();
    assert!(
        out.status.success(),
        "reference failed: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    let text = String::from_utf8(out.stdout).unwrap();
    text.lines()
        .map(|l| l.split('\t').map(str::to_owned).collect())
        .collect()
}

fn number(text: &str) -> f64 {
    text.parse::<f64>()
        .unwrap_or_else(|_| panic!("reference number {text:?}"))
}

fn same_number(path: &str, ours: f64, theirs: f64) -> Result<(), String> {
    if ours.to_bits() == theirs.to_bits() {
        Ok(())
    } else {
        Err(format!("{path}: kit {ours:?}, reference {theirs:?}"))
    }
}

/// A swatch as the reference prints it: `<material> <r> <g> <b> [<field>=<number>]...`.
fn swatch_text(value: &Value) -> Option<String> {
    let Value::Table(t) = value else { return None };
    let (Some(Value::Enum(m)), Some(Value::Color3(c))) = (t.get(&Key::Index(1)), t.get(&Key::Index(2))) else {
        return None;
    };
    let rgb = c.to_rgb8()?;
    let mut parts = vec![
        m.name.clone(),
        rgb[0].to_string(),
        rgb[1].to_string(),
        rgb[2].to_string(),
    ];
    for (key, v) in &t.entries {
        if let (Key::Name(n), Value::Number(x)) = (key, v) {
            parts.push(format!("{n}={x:?}"));
        }
    }
    Some(parts.join(" "))
}

fn check(kit: &Kit, kind: &str, dotted: &str, value: &str) -> Result<(), String> {
    let path: Vec<&str> = dotted.split('.').collect();
    let err = |e: kit::KitError| format!("{dotted}: {e}");
    match kind {
        "num" => same_number(dotted, kit.number(&path).map_err(err)?, number(value)),
        "str" => {
            let ours = kit.str(&path).map_err(err)?;
            if ours == value {
                Ok(())
            } else {
                Err(format!("{dotted}: kit {ours:?}, reference {value:?}"))
            }
        }
        "list" => {
            let ours = kit.list(&path).map_err(err)?;
            let theirs: Vec<f64> = value.split(' ').map(number).collect();
            if ours.len() != theirs.len() {
                return Err(format!(
                    "{dotted}: kit {} items, reference {}",
                    ours.len(),
                    theirs.len()
                ));
            }
            for (o, t) in ours.iter().zip(theirs) {
                let Value::Number(o) = o else {
                    return Err(format!("{dotted}: kit item {o:?}"));
                };
                same_number(dotted, *o, t)?;
            }
            Ok(())
        }
        "color" => match kit.value(&path).map_err(err)? {
            Value::Color3(c) => {
                let ours = c.to_rgb8().map(|[r, g, b]| format!("{r} {g} {b}"));
                if ours.as_deref() == Some(value) {
                    Ok(())
                } else {
                    Err(format!("{dotted}: kit {ours:?}, reference {value}"))
                }
            }
            other => Err(format!("{dotted}: kit {other:?}")),
        },
        "rgb" => {
            let ours = swatch_text(&kit.value(&path).map_err(err)?);
            if ours.as_deref() == Some(value) {
                Ok(())
            } else {
                Err(format!("{dotted}: kit {ours:?}, reference {value}"))
            }
        }
        "same" => {
            let ours = kit.value(&path).map_err(err)?;
            let swatch = kit.value(&["Palette", value]).map_err(err)?;
            if ours == swatch {
                Ok(())
            } else {
                Err(format!("{dotted}: kit {ours:?}, Kit.Palette.{value} {swatch:?}"))
            }
        }
        _ => Err(format!("{dotted}: unknown kind {kind}")),
    }
}

#[test]
fn the_sample_matches_the_python_reading() {
    assert!(SAMPLE.len() >= MIN_SAMPLE, "the sample holds {} paths", SAMPLE.len());
    let repo = repo();
    let kit = Kit::load(&repo).unwrap();
    let lines = reference(&repo);
    assert_eq!(lines.len(), SAMPLE.len(), "one reference line per path");
    let mut failures = Vec::new();
    for ((kind, path), line) in SAMPLE.iter().zip(&lines) {
        assert_eq!(line.len(), FIELDS, "reference line {line:?}");
        assert_eq!((line[0].as_str(), line[1].as_str()), (*kind, *path), "reference order");
        if line[2] != OK {
            failures.push(format!("{path}: the reference can't read it: {}", line[3]));
        } else if let Err(e) = check(&kit, kind, path, &line[3]) {
            failures.push(e);
        }
    }
    assert!(
        failures.is_empty(),
        "{} of {} differ:\n{}",
        failures.len(),
        SAMPLE.len(),
        failures.join("\n")
    );
}
