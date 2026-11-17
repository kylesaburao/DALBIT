//! render_plan.py's palette (lines 13 to 33): the sheet's colours and font, as Python's strings.

/// render_plan.py:14 `PAPER`: the sheet.
pub const PAPER: &str = "#f3efe7";
/// render_plan.py:15 `INK`: lines and text.
pub const INK: &str = "#25221f";
/// render_plan.py:16 `POCHE`: cut solids.
pub const POCHE: &str = "#2d2926";
/// render_plan.py:17 `FAINT`: faint lines and notes.
pub const FAINT: &str = "#9a9389";
/// render_plan.py:18 `STONE`: stone floors.
pub const STONE: &str = "#ebe5da";
/// render_plan.py:19 `STONE_LO`: lower stone floors.
pub const STONE_LO: &str = "#d6cdbf";
/// render_plan.py:20 `DARK_STONE`: dark stone.
pub const DARK_STONE: &str = "#4a4541";
/// render_plan.py:21 `GLASS`: glass lines.
pub const GLASS: &str = "#5f97ab";
/// render_plan.py:22 `WATER`: water.
pub const WATER: &str = "#a3bfcc";
/// render_plan.py:23 `WATER_EDGE`: water's edge.
pub const WATER_EDGE: &str = "#55798b";
/// render_plan.py:24 `LAWN`: the lawn.
pub const LAWN: &str = "#aec18a";
/// render_plan.py:25 `PLANT`: planting.
pub const PLANT: &str = "#6f8f55";
/// render_plan.py:26 `OAK`: oak.
pub const OAK: &str = "#c39a62";
/// render_plan.py:27 `OAK_LT`: light oak.
pub const OAK_LT: &str = "#e4cda8";
/// render_plan.py:28 `WALNUT`: walnut.
pub const WALNUT: &str = "#6b4a33";
/// render_plan.py:29 `BRASS`: brass.
pub const BRASS: &str = "#b08b3a";
/// render_plan.py:30 `LIGHT`: light.
pub const LIGHT: &str = "#ffcf7a";
/// render_plan.py:31 `EMBER`: embers.
pub const EMBER: &str = "#d9733a";
/// render_plan.py:32 `BLACK`: black.
pub const BLACK: &str = "#161514";
/// render_plan.py:33 `FONT`: the sheet's font stack.
pub const FONT: &str = "'Avenir Next','Helvetica Neue',Helvetica,Arial,sans-serif";

/// render_plan.py:702 `DEFS`: the sheet's SVG `<defs>` (hatches, the lawn, the shaft gradient, the glow, the arrow
/// markers), with the palette's colours.
pub static DEFS: std::sync::LazyLock<String> = std::sync::LazyLock::new(|| {
    format!(
        r##"
<defs>
  <pattern id="conc" patternUnits="userSpaceOnUse" width="7" height="7" patternTransform="rotate(45)">
    <rect width="7" height="7" fill="#bdb5a8"/>
    <line x1="0" y1="0" x2="0" y2="7" stroke="#8f877b" stroke-width="1.1"/>
  </pattern>
  <pattern id="conc_lt" patternUnits="userSpaceOnUse" width="7" height="7" patternTransform="rotate(45)">
    <rect width="7" height="7" fill="#dcd5ca"/>
    <line x1="0" y1="0" x2="0" y2="7" stroke="#b3ab9f" stroke-width="0.9"/>
  </pattern>
  <pattern id="mech" patternUnits="userSpaceOnUse" width="10" height="10">
    <rect width="10" height="10" fill="#e3ddd3"/>
    <path d="M0,10 L10,0 M0,0 L10,10" stroke="#c4bcaf" stroke-width="0.8"/>
  </pattern>
  <pattern id="lawn" patternUnits="userSpaceOnUse" width="6" height="6">
    <rect width="6" height="6" fill="{LAWN}"/>
    <circle cx="1.5" cy="1.5" r="0.7" fill="#93ab6c"/><circle cx="4.5" cy="4.5" r="0.7" fill="#93ab6c"/>
  </pattern>
  <pattern id="deck" patternUnits="userSpaceOnUse" width="9" height="9" patternTransform="rotate(45)">
    <rect width="9" height="9" fill="#9d958a"/>
    <line x1="0" y1="0" x2="0" y2="9" stroke="#6f685f" stroke-width="1.3"/>
  </pattern>
  <linearGradient id="shaft_v" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{LIGHT}" stop-opacity="0.55"/>
    <stop offset="1" stop-color="{LIGHT}" stop-opacity="1"/>
  </linearGradient>
  <filter id="glow" x="-80%" y="-80%" width="260%" height="260%">
    <feGaussianBlur stdDeviation="7"/>
  </filter>
  <marker id="arr" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
    <path d="M0,0 L10,5 L0,10 z" fill="{INK}"/>
  </marker>
  <marker id="arr_faint" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="8" markerHeight="8" orient="auto">
    <path d="M0,0 L10,5 L0,10 z" fill="{GLASS}"/>
  </marker>
</defs>
"##
    )
});
