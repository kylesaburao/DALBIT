#![allow(clippy::all, clippy::pedantic, missing_docs)]
use kit::{Key, Kit, KitError};
use std::io::Write;

fn show(v: &kit::Value) -> String {
    match v {
        kit::Value::Bool(b) => format!("b:{b}"),
        kit::Value::Number(n) => format!("n:{n:?}"),
        kit::Value::Str(s) => format!(
            "s:{}",
            s.replace('\\', "\\\\").replace('\n', "\\n").replace('\t', "\\t")
        ),
        kit::Value::Color3(c) => format!("c:{:?},{:?},{:?}", c.r, c.g, c.b),
        kit::Value::Vector3(c) => format!("v:{:?},{:?},{:?}", c.x, c.y, c.z),
        kit::Value::Enum(e) => format!("e:Enum.{}.{}", e.enum_type, e.name),
        kit::Value::Table(t) if t.entries.is_empty() => "t:empty".to_owned(),
        kit::Value::Table(_) => "t:table".to_owned(),
        kit::Value::Function(_) => "f:".to_owned(),
    }
}

fn walk(kit: &Kit, path: &mut Vec<String>, out: &mut Vec<(String, bool, String)>) {
    let p: Vec<&str> = path.iter().map(String::as_str).collect();
    let is_table = !p.is_empty() && matches!(kit.value(&p), Ok(kit::Value::Table(_)));
    let try_keys = p.is_empty() || is_table || matches!(kit.keys(&p), Ok(_));
    if try_keys {
        if let Ok(keys) = kit.keys(&p) {
            if !keys.is_empty() || is_table {
                for k in keys {
                    path.push(match k {
                        Key::Index(i) => i.to_string(),
                        Key::Name(n) => n,
                    });
                    walk(kit, path, out);
                    path.pop();
                }
                return;
            }
        }
    }
    let v = kit.value(&p);
    let shown = v.as_ref().map(show).unwrap_or_default();
    out.push((p.join("."), v.is_ok(), shown));
}

fn main() {
    let root = std::env::args().nth(1).unwrap();
    let dump = std::env::args().nth(2).unwrap();
    let kit = Kit::load(std::path::Path::new(&root)).unwrap();
    for path in [
        &["ClubLife", "Show", "PanHalfTurns"][..],
        &["ClubLife", "Rave", "Cones", "MomentPanSpeed"],
        &["ClubLife", "Rave", "Cones", "MomentTiltSpeed"],
        &["ClubLife", "Rave", "Cones", "MomentAccel"],
        &["Celeb", "ClubStands", "key"],
        &["ClubLife", "Venue"],
    ] {
        match kit.value(path) {
            Ok(v) => println!("{}: {:?}", path.join("."), v),
            Err(e @ KitError::NotStatic { .. }) => println!("{}: {}", path.join("."), e),
            Err(e) => println!("{}: ERR {}", path.join("."), e),
        }
    }
    let mut out = Vec::new();
    walk(&kit, &mut Vec::new(), &mut out);
    let n = out.iter().filter(|(_, ok, _)| *ok).count();
    println!("static {} of {}", n, out.len());
    let mut f = std::fs::File::create(dump).unwrap();
    for (p, ok, v) in &out {
        writeln!(f, "{}\t{}\t{}", if *ok { "S" } else { "N" }, p, v).unwrap();
    }
}
