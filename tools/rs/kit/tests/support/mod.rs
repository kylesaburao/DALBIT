//! A checkout to load: Kit's modules written under a test folder, at the paths `kit::KIT_ENTRY`, `kit::PALETTE_MODULE` and
//! `kit::PLAN_MODULE` name.

use std::fs;
use std::path::{Path, PathBuf};

use kit::{KIT_ENTRY, Kit, KitError, PALETTE_MODULE, PLAN_MODULE};

/// A palette module with one swatch, as KitPalette.luau writes them.
pub const PALETTE: &str = "local M = Enum.Material
local rgb = Color3.fromRGB
export type Swatch = { [number]: Enum.Material | Color3, Transparency: number? }
local Palette: { [string]: Swatch } = {
\tBrass = { M.Metal, rgb(181, 146, 88) },
\tGlass = { M.Glass, rgb(196, 210, 214), Transparency = 0.75 },
}
return Palette
";
/// A plan module.
pub const PLAN: &str = "return {\n\tDOOR = { 10, 20 },\n\tH = 5.5,\n}\n";

/// A folder under the test target's temp dir, emptied, named `name`.
pub fn folder(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("kit-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// Writes Kit's text (and the palette and plan) into checkout `name` and returns its root.
pub fn checkout(name: &str, kit: &str) -> PathBuf {
    let root = folder(name);
    for (path, text) in [(KIT_ENTRY, kit), (PALETTE_MODULE, PALETTE), (PLAN_MODULE, PLAN)] {
        let file = root.join(path);
        fs::create_dir_all(file.parent().unwrap()).unwrap();
        fs::write(file, text).unwrap();
    }
    root
}

/// Loads a checkout of `kit`.
pub fn load(name: &str, kit: &str) -> Result<Kit, KitError> {
    Kit::load(&checkout(name, kit))
}

/// Kit's text with `body` between `local Kit = {}` and `return Kit`, requiring the plan and the palette.
pub fn module(body: &str) -> String {
    format!(
        "local Plan = require(script.Parent.Plan)\nlocal Kit = {{}}\nKit.Palette = require(script.Parent.KitPalette)\n\
         {body}\nreturn Kit\n"
    )
}
