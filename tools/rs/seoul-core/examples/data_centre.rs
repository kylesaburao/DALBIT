//! Export the pinned GUST floor study to the Edit constructors. See the generated page for the command.
use seoul_core::data_centre::STUDY;
use serde_json::Value;
use std::error::Error;
use std::fmt::Write;

fn emit(value: &Value, out: &mut String) -> Result<(), Box<dyn Error>> {
    match value {
        Value::Array(items) => {
            out.push('{');
            for item in items {
                emit(item, out)?;
                out.push(',');
            }
            out.push('}');
        }
        Value::Object(fields) => {
            out.push('{');
            for (name, item) in fields {
                if name == "end" {
                    write!(out, "[{name:?}]=")?;
                } else {
                    write!(out, "{name}=")?;
                }
                if name == "circles" {
                    out.push_str("circles");
                } else {
                    emit(item, out)?;
                }
                out.push(',');
            }
            out.push('}');
        }
        Value::Null => return Err("null would leave a hole in a Luau array".into()),
        _ => write!(out, "{value}")?,
    }
    Ok(())
}

fn main() -> Result<(), Box<dyn Error>> {
    let mut layout: Value = serde_json::from_str(STUDY)?;
    // The local lift opens on the east. Pull the stair foot back by the construction allowance
    // so a primary-width party can round the end rail without clipping the row opposite.
    const EAST_SETBACK_M: f64 = 0.9;
    let end = layout["stairs"][2].as_f64().ok_or("missing east stair extent")?;
    layout["stairs"][2] = Value::from(end - EAST_SETBACK_M);
    let mut out = String::from(
        "--!strict\n-- GUST-layout.json, upper U,V metres. Regenerate from root with a checkout-specific Cargo target:\n\
         -- cargo run --manifest-path tools/rs/Cargo.toml -p seoul-core --example data_centre | stylua - | stylua - > studio/build/Build/DataCentreLayout.luau\n\
         local circles: {{number | string}} = ",
    );
    emit(&layout["circles"], &mut out)?;
    out.push_str("\nreturn table.freeze(");
    emit(&layout, &mut out)?;
    println!("{out})");
    Ok(())
}
