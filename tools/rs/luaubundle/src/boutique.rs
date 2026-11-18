//! The boutique driver (studio/context/tests/boutique.py): `studio/context/tests/boutique.luau` on the build mock, with
//! the sources of the shop constructor, the district plan, the joints gate and the display rules as its gate chunk.

use std::collections::HashMap;
use std::path::Path;

use crate::Result;
use crate::mock::{DRIVER_FLAGS, bundle, read_text, run};
use crate::source::long_string;

/// The modules of the boutique's shop constructor, files of studio/context by name. The first is the module the harness
/// builds from; each one after it is a sibling it requires as `require(script.Parent.<Name>)`, which the harness loads
/// once, on first require, through the same environment. A split of `Shops` adds its sibling modules here.
pub const SHOPS_MODULES: &[&str] = &["Shops"];

const HARNESS: &str = "studio/context/tests/boutique.luau";
const CONTEXT: &str = "studio/context";
const LUAU_EXT: &str = ".luau";
const DISTRICT_PLAN: &str = "studio/context/DistrictPlan.luau";
const JOINTS: &str = "studio/gates/joints.luau";
const DISPLAY_RULES: &str = "studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau";

/// Source texts that stand in for a module's file (the loader's test), by module name.
pub type Overrides = HashMap<String, String>;

fn module_text(repo: &Path, name: &str, overrides: &Overrides) -> Result<String> {
    match overrides.get(name) {
        Some(text) => Ok(text.clone()),
        None => read_text(&repo.join(format!("{CONTEXT}/{name}{LUAU_EXT}"))),
    }
}

/// The gate chunk: a chunk returning the sources the harness loads. Each of `modules` after the first is a field of
/// `Siblings`, which is left out when there is none.
pub fn gate_chunk(repo: &Path, modules: &[&str], overrides: &Overrides) -> Result<String> {
    let source = |path: &str| read_text(&repo.join(path)).map(|text| long_string(&text));
    let Some((first, siblings)) = modules.split_first() else {
        return Err(crate::Error("no shop modules".to_owned()));
    };
    let mut fields = format!(
        "Shops = {}, DistrictPlan = {}, joints = {}, DisplayRules = {}",
        long_string(&module_text(repo, first, overrides)?),
        source(DISTRICT_PLAN)?,
        source(JOINTS)?,
        source(DISPLAY_RULES)?
    );
    if !siblings.is_empty() {
        let mut list = Vec::new();
        for name in siblings {
            list.push(format!(
                "{name} = {}",
                long_string(&module_text(repo, name, overrides)?)
            ));
        }
        fields.push_str(&format!(", Siblings = {{ {} }}", list.join(", ")));
    }
    Ok(format!("return {{ {fields} }}"))
}

/// The chunk luau runs for the boutique's check.
pub fn chunk(repo: &Path, modules: &[&str], overrides: &Overrides) -> Result<String> {
    let harness = read_text(&repo.join(HARNESS))?;
    bundle(repo, Some((&harness, &gate_chunk(repo, modules, overrides)?)))
}

/// Runs the boutique's check; luau's exit code.
pub fn run_boutique(repo: &Path) -> Result<i32> {
    run(&chunk(repo, SHOPS_MODULES, &Overrides::new())?, &DRIVER_FLAGS)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::tree::tests::repo;

    /// The Python driver's bundle, written to `out` by running its `main` with `run` replaced.
    const CAPTURE: &str = "import sys; sys.path.insert(0, 'studio/context/tests'); import boutique as b; \
        b.bmt.run = lambda chunk, flags=(): open(sys.argv[1], 'w', encoding='utf-8', newline='').write(chunk) and 0; \
        b.main()";

    /// With only `Shops` listed, the chunk is boutique.py's, byte for byte.
    #[test]
    fn the_bundle_is_the_pythons_byte_for_byte() {
        let repo = repo();
        let dir = crate::tree::TempDir::new("boutique-parity-").unwrap_or_else(|e| panic!("{e}"));
        let out = dir.path().join("python_bundle.luau");
        let status = std::process::Command::new("python3")
            .args(["-I", "-c", CAPTURE])
            .arg(&out)
            .current_dir(&repo)
            .env("PYTHONPATH", repo.join("studio/gates/tests"))
            .status()
            .unwrap_or_else(|e| panic!("python3: {e}"));
        assert!(status.success(), "boutique.py's bundle capture failed");
        let python = std::fs::read(&out).unwrap_or_else(|e| panic!("{e}"));
        let rust = chunk(&repo, &["Shops"], &Overrides::new()).unwrap_or_else(|e| panic!("{e}"));
        assert!(python == rust.as_bytes(), "the Rust bundle differs from boutique.py's");
    }

    #[test]
    fn siblings_add_a_field_and_none_adds_nothing() {
        let repo = repo();
        let over = Overrides::from([
            ("Shops".to_owned(), "a".to_owned()),
            ("One".to_owned(), "b".to_owned()),
            ("Two".to_owned(), "c".to_owned()),
        ]);
        let plain = gate_chunk(&repo, &["Shops"], &over).unwrap_or_else(|e| panic!("{e}"));
        assert!(!plain.contains("Siblings"));
        let split = gate_chunk(&repo, &["Shops", "One", "Two"], &over).unwrap_or_else(|e| panic!("{e}"));
        assert!(split.ends_with(", Siblings = { One = [=[\nb]=], Two = [=[\nc]=] } }"));
    }

    /// A `Shops` that requires a fake sibling which requires another: the harness loads each once, through the same
    /// environment, and the boutique still builds and passes its checks.
    #[test]
    fn the_harness_loads_siblings_lazily_and_once() {
        let repo = repo();
        let prelude = "local A = require(script.Parent.FixtureA)\nlocal B = require(script.Parent.FixtureB)\n\
            assert(A.b == B and B.loads == 1 and A.sees_game == game, 'sibling loader')\n";
        let shops = format!(
            "{prelude}{}",
            module_text(&repo, "Shops", &Overrides::new()).unwrap_or_else(|e| panic!("{e}"))
        );
        let over = Overrides::from([
            ("Shops".to_owned(), shops),
            (
                "FixtureA".to_owned(),
                "return { b = require(script.Parent.FixtureB), sees_game = game }".to_owned(),
            ),
            (
                "FixtureB".to_owned(),
                "loads = (loads or 0) + 1\nreturn { loads = loads }".to_owned(),
            ),
        ]);
        let chunk = chunk(&repo, &["Shops", "FixtureA", "FixtureB"], &over).unwrap_or_else(|e| panic!("{e}"));
        let code = run(&chunk, &DRIVER_FLAGS).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(code, 0, "the boutique harness failed with the fixture siblings");
    }
}
