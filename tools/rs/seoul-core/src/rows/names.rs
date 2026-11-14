//! The row schema's names, each with its `seoul_rows.py` name (`docs/detail-notes/seoul/rows.md`).

/// `KEY_MODELS`.
pub const KEY_MODELS: &str = "Models";
/// `KEY_PARTS`.
pub const KEY_PARTS: &str = "Parts";
/// `KEY_META`.
pub const KEY_META: &str = "Meta";
/// `KEY_PART_NAMES`.
pub const KEY_PART_NAMES: &str = "PartNames";
/// `KEY_PART_TAGS`.
pub const KEY_PART_TAGS: &str = "PartTags";
/// `KEY_PART_ATTRS`.
pub const KEY_PART_ATTRS: &str = "PartAttrs";
/// `KEY_LIGHTS`.
pub const KEY_LIGHTS: &str = "Lights";
/// `KEY_ATTACHMENTS`.
pub const KEY_ATTACHMENTS: &str = "Attachments";
/// `KEY_BEAMS`.
pub const KEY_BEAMS: &str = "Beams";
/// `KEY_GATES`.
pub const KEY_GATES: &str = "Gates";
/// `KEY_EMITTERS`.
pub const KEY_EMITTERS: &str = "Emitters";
/// `KEY_SIGNS`.
pub const KEY_SIGNS: &str = "Signs";
/// `KEY_INTERIORS`.
pub const KEY_INTERIORS: &str = "Interiors";
/// `KEY_TABLET_PLACES`.
pub const KEY_TABLET_PLACES: &str = "TabletPlaces";
/// `KEY_TABLET_SEATS`.
pub const KEY_TABLET_SEATS: &str = "TabletSeats";
/// Scripts {model, key}: the allowlisted scripts cloned into a model (SeoulNames.Rows.Key.Scripts). Rust only (the
/// Python pages never write it).
pub const KEY_SCRIPTS: &str = "Scripts";
/// RingBores {part, inner}: a ring part's bore, its inner diameter ([`SHAPE_RING`]). Rust only.
pub const KEY_RING_BORES: &str = "RingBores";
/// AttachTags {attachment, tag}: a tag on an Attachments row's Attachment. Rust only.
pub const KEY_ATTACH_TAGS: &str = "AttachTags";
/// AttachAttrs {attachment, name, value}: an attribute on an Attachments row's Attachment. Rust only.
pub const KEY_ATTACH_ATTRS: &str = "AttachAttrs";
/// LightTags {light, tag}: a tag on a Lights row's Light. Rust only.
pub const KEY_LIGHT_TAGS: &str = "LightTags";
/// LightAttrs {light, name, value}: an attribute on a Lights row's Light. Rust only.
pub const KEY_LIGHT_ATTRS: &str = "LightAttrs";
/// `KEY_MODEL_ATTRS`: encoded only, a Models row's attrs.
pub const KEY_MODEL_ATTRS: &str = "ModelAttrs";
/// `KEY_MODEL_TAGS`: encoded only, a Models row's tags.
pub const KEY_MODEL_TAGS: &str = "ModelTags";
/// `KEY_STRINGS`: encoded only, the table set's strings.
pub const KEY_STRINGS: &str = "Strings";

/// `ENCODED_KEYS`: the encoded keys in the order `tables()` writes them (Strings after them).
pub const ENCODED_KEYS: [&str; 23] = [
    KEY_MODELS,
    KEY_MODEL_ATTRS,
    KEY_MODEL_TAGS,
    KEY_PARTS,
    KEY_META,
    KEY_PART_NAMES,
    KEY_PART_TAGS,
    KEY_PART_ATTRS,
    KEY_LIGHTS,
    KEY_ATTACHMENTS,
    KEY_BEAMS,
    KEY_GATES,
    KEY_EMITTERS,
    KEY_SIGNS,
    KEY_INTERIORS,
    KEY_TABLET_PLACES,
    KEY_TABLET_SEATS,
    KEY_SCRIPTS,
    KEY_RING_BORES,
    KEY_ATTACH_TAGS,
    KEY_ATTACH_ATTRS,
    KEY_LIGHT_TAGS,
    KEY_LIGHT_ATTRS,
];

/// The encoded Models columns (`COLUMNS[KEY_MODELS]`), every row's; [`MODEL_COLUMN_LEVEL_OF_DETAIL`] may follow.
pub const MODEL_COLUMNS: [&str; 10] = [
    "name",
    "parent",
    "stream",
    "pivotAttr",
    "px",
    "py",
    "pz",
    "pyaw",
    "ppitch",
    "proll",
];
/// The Parts columns (`FIELDS[KEY_PARTS]`, also the encoded order).
pub const PART_COLUMNS: [&str; 14] = [
    "shape", "cx", "cy", "cz", "sx", "sy", "sz", "yaw", "pitch", "roll", "finish", "meta", "flags", "model",
];
/// The Meta columns (`FIELDS[KEY_META]`).
pub const META_COLUMNS: [&str; 4] = ["sourceId", "group", "component", "placement"];
/// The ModelAttrs columns (`COLUMNS[KEY_MODEL_ATTRS]`).
pub const MODEL_ATTR_COLUMNS: [&str; 4] = ["model", "name", "kind", "value"];
/// The ModelTags columns (`COLUMNS[KEY_MODEL_TAGS]`).
pub const MODEL_TAG_COLUMNS: [&str; 2] = ["model", "tag"];

/// `SHAPE_BOX`.
pub const SHAPE_BOX: &str = "box";
/// `SHAPE_WEDGE`.
pub const SHAPE_WEDGE: &str = "wedge";
/// `SHAPE_CYL`: Roblox's cylinder, its axis along local x.
pub const SHAPE_CYL: &str = "cyl";
/// `SHAPE_BALL`.
pub const SHAPE_BALL: &str = "ball";
/// A ring: a cylinder along local x (as [`SHAPE_CYL`]: sx its length, its outer diameter min(sy, sz)) less a coaxial
/// bore, the inner diameter its one RingBores row gives ([`KEY_RING_BORES`]); built as one union. Rust only.
pub const SHAPE_RING: &str = "ring";
/// `SHAPES`, with [`SHAPE_RING`].
pub const SHAPES: [&str; 5] = [SHAPE_BOX, SHAPE_WEDGE, SHAPE_CYL, SHAPE_BALL, SHAPE_RING];

/// `FLAG_DECOR`: no collide, no touch.
pub const FLAG_DECOR: char = 'd';
/// `FLAG_STRUCTURAL`: Kit.structural, locked.
pub const FLAG_STRUCTURAL: char = 's';
/// `FLAG_NO_SHADOW`.
pub const FLAG_NO_SHADOW: char = 'n';
/// `FLAG_SEAT`: a Seat.
pub const FLAG_SEAT: char = 'S';
/// `FLAGS`.
pub const FLAGS: [char; 4] = [FLAG_DECOR, FLAG_STRUCTURAL, FLAG_NO_SHADOW, FLAG_SEAT];

/// `STREAM_ATOMIC`.
pub const STREAM_ATOMIC: &str = "atomic";
/// `STREAM_PERSISTENT`.
pub const STREAM_PERSISTENT: &str = "persistent";
/// `STREAM_DEFAULT`.
pub const STREAM_DEFAULT: &str = "default";
/// Roblox's `ModelStreamingMode.Nonatomic`; Rust only (the Python pages never write it).
pub const STREAM_NONATOMIC: &str = "nonatomic";
/// `STREAMS`, with [`STREAM_NONATOMIC`].
pub const STREAMS: [&str; 4] = [STREAM_ATOMIC, STREAM_PERSISTENT, STREAM_DEFAULT, STREAM_NONATOMIC];

/// The Models column after [`MODEL_COLUMNS`], optional: a row holds it only when its model sets a level of detail
/// (Roblox's `Model.LevelOfDetail`, a Strings index naming one of [`LEVELS_OF_DETAIL`]); a row without it leaves
/// Roblox's default. Rust only (the Python pages never write it).
pub const MODEL_COLUMN_LEVEL_OF_DETAIL: &str = "levelOfDetail";
/// Roblox's `ModelLevelOfDetail.Automatic`.
pub const LOD_AUTOMATIC: &str = "Automatic";
/// Roblox's `ModelLevelOfDetail.StreamingMesh`.
pub const LOD_STREAMING_MESH: &str = "StreamingMesh";
/// Roblox's `ModelLevelOfDetail.Disabled`.
pub const LOD_DISABLED: &str = "Disabled";
/// The level-of-detail names, Roblox's `ModelLevelOfDetail` item names.
pub const LEVELS_OF_DETAIL: [&str; 3] = [LOD_AUTOMATIC, LOD_STREAMING_MESH, LOD_DISABLED];

/// `FINISH_PALETTE`: + a Kit.Palette entry.
pub const FINISH_PALETTE: &str = "P:";
/// `FINISH_CONTEXT`: + a Context.Finish entry.
pub const FINISH_CONTEXT: &str = "F:";
/// `FINISH_KIT`: + `<Kit table>.<entry>`, resolved as Kit[table].Finish[entry].
pub const FINISH_KIT: &str = "K:";
/// `FINISH_KIT_SEP`.
pub const FINISH_KIT_SEP: char = '.';
/// `FINISH_PREFIXES`.
pub const FINISH_PREFIXES: [&str; 3] = [FINISH_PALETTE, FINISH_CONTEXT, FINISH_KIT];
/// `FINISH_TONE_SEP`: a finish key may end in this and a signed integer tone step.
pub const FINISH_TONE_SEP: char = '@';

/// `LIGHT_SPOT`.
pub const LIGHT_SPOT: &str = "spot";
/// `LIGHT_SURFACE`.
pub const LIGHT_SURFACE: &str = "surface";
/// `LIGHT_POINT`.
pub const LIGHT_POINT: &str = "point";
/// `LIGHT_CLASSES`.
pub const LIGHT_CLASSES: [&str; 3] = [LIGHT_SPOT, LIGHT_SURFACE, LIGHT_POINT];
/// `LIGHT_KIT`: + a Kit.Light kind.
pub const LIGHT_KIT: &str = "kit:";

/// `EMITTER_HAZE`.
pub const EMITTER_HAZE: &str = "haze";
/// `EMITTER_KINDS`.
pub const EMITTER_KINDS: [&str; 1] = [EMITTER_HAZE];

/// `SIGN_PLATE`.
pub const SIGN_PLATE: &str = "plate";
/// `SIGN_EXIT`.
pub const SIGN_EXIT: &str = "exit";
/// `SIGN_STYLES`.
pub const SIGN_STYLES: [&str; 2] = [SIGN_PLATE, SIGN_EXIT];

/// `MIDDLE_DOT`: never in game text (`docs/ops/rules.md`).
pub const MIDDLE_DOT: char = '\u{b7}';
/// `PIVOT_LEN`: a pivot's {x, y, z, yaw, pitch, roll}.
pub const PIVOT_LEN: usize = 6;

/// `NO_STRING`: the Strings index of the empty string.
pub const NO_STRING: u32 = luaupage::encode::NO_STRING;
/// `BOOL_FALSE`.
pub const BOOL_FALSE: i64 = luaupage::encode::BOOL_FALSE;
/// `BOOL_TRUE`.
pub const BOOL_TRUE: i64 = luaupage::encode::BOOL_TRUE;
/// `ATTR_KIND_NUMBER`: an attribute's value is the number.
pub const ATTR_KIND_NUMBER: i64 = 1;
/// `ATTR_KIND_STRING`: its value is a Strings index.
pub const ATTR_KIND_STRING: i64 = 2;
/// `ATTR_KIND_BOOLEAN`: its value is 0 or 1.
pub const ATTR_KIND_BOOLEAN: i64 = 3;
/// A CFrame: its value is [`PIVOT_LEN`] cells {x, y, z, yaw, pitch, roll}. Rust only (the Python pages never write it).
pub const ATTR_KIND_CFRAME: i64 = 4;
/// A Color3: its value is [`COLOR3_LEN`] cells {r, g, b}, each a whole number from 0 to 255. Rust only.
pub const ATTR_KIND_COLOR3: i64 = 5;
/// A Color3 value's cells.
pub const COLOR3_LEN: usize = 3;
/// The value cells of the one-cell kinds (number, string and boolean).
pub const ATTR_SCALAR_LEN: usize = 1;

/// The Models columns after [`MODEL_COLUMN_LEVEL_OF_DETAIL`], optional: a row holds them only when its model sets a
/// world pivot (Roblox's `Model.WorldPivot`, the CFrame {x, y, z, yaw, pitch, roll}), and such a row holds the
/// levelOfDetail cell too, [`NO_STRING`] when the model sets no level of detail. Rust only (the Python pages never
/// write them).
pub const MODEL_COLUMNS_WORLD_PIVOT: [&str; PIVOT_LEN] = ["wx", "wy", "wz", "wyaw", "wpitch", "wroll"];

/// The TabletPlaces columns after its fields, optional (SeoulNames.Rows.TabletPlaceTail.offset): the place's CFrame
/// relative to its part, {x, y, z, yaw, pitch, roll} in the part's own plan axes (x along sx, y along sy, z up) and
/// composed as rows.md's transform composes a part; a row without them puts the place at its part's own CFrame. Rust
/// only (the Python pages never write them).
pub const TABLET_PLACE_COLUMNS_OFFSET: [&str; PIVOT_LEN] = ["ox", "oy", "oz", "oyaw", "opitch", "oroll"];

/// A Scripts row's source key `SkyGlow`: mirrors SeoulNames.Scripts.SkyGlow (the Sky Garden ceiling's night glow and
/// its recolour queue, with Kit.SkyArt's values on the model).
pub const SCRIPTS_SKY_GLOW: &str = "SkyGlow";
/// Every Scripts source key, SeoulNames.Scripts' keys (the allowlist; `tests/script_keys.rs` checks the two agree).
pub const SCRIPT_KEYS: [&str; 1] = [SCRIPTS_SKY_GLOW];

/// `ATTR_SHOW_DOMAIN`: mirrors SeoulNames.Attr.ShowDomain (a lit strip's show domain).
pub const ATTR_SHOW_DOMAIN: &str = "ShowDomain";
/// `ATTR_SHOW_SAMPLE`: mirrors SeoulNames.Attr.ShowSample (a lit strip's sample).
pub const ATTR_SHOW_SAMPLE: &str = "ShowSample";
/// `VENUE_ID`: the stadium's venue id, a Kit.ShowVenues key.
pub const VENUE_ID: &str = "hanmadang";
