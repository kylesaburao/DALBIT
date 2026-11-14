//! [`ElementWriter`]: `seoul_rows.RowWriter` for one element. Each method checks its values as the Python does (sizes
//! positive and finite, finish keys, flags, names, kinds, local references naming rows already written) and puts every
//! number on the lattice as it writes it, so the element's rows are what the page will hold. A reference to another
//! element's row is checked at page assembly. A writer made with [`ElementWriter::with_finishes`] also rejects a
//! finish key (a part's, a light's, a sign's or a beam's colour) outside its node's declared [`FinishSet`], a typed
//! [`crate::finishes::FinishError::Undeclared`]; one made with [`ElementWriter::new`] checks the key's form only.

use geom::{Milli, Vec3};

use crate::element::{ElementId, ElementRows, count_u32};
use crate::error::{Result, row_error};
use crate::finishes::FinishSet;
use crate::rows::detail::LevelOfDetail;
use crate::rows::geometry::member_frame;
use crate::rows::names::{
    EMITTER_KINDS, FLAG_SEAT, LIGHT_CLASSES, LIGHT_KIT, MIDDLE_DOT, PIVOT_LEN, SCRIPT_KEYS, SIGN_STYLES,
};
use crate::rows::part::{Meta, Model, Part, Pivot};
use crate::rows::schema::{Cell, RowKey};
use crate::rows::value::{AttrValue, CFrame, Finish, Flags, Ref, Shape, Stream};

/// A number on the lattice; an error naming the field when it isn't finite.
fn num(what: &str, field: &str, v: f64) -> Result<Milli> {
    Milli::from_f64(v).map_err(|e| row_error(what, format!("{field} must be a finite number on the lattice: {e}")))
}

/// A non-empty string.
fn text(what: &str, field: &str, v: &str) -> Result<String> {
    if v.is_empty() {
        return Err(row_error(what, format!("{field} must be a non-empty string")));
    }
    Ok(v.to_owned())
}

/// A finish key, held by `declared` when there is one.
fn finish(declared: Option<&FinishSet>, what: &str, field: &str, v: &str) -> Result<Finish> {
    let key = Finish::parse(v).ok_or_else(|| row_error(what, format!("{field} must be a finish key, got {v:?}")))?;
    if let Some(set) = declared {
        set.check(&key)?;
    }
    Ok(key)
}

/// A number as an attribute value on the lattice.
pub fn attr_number(v: f64) -> Result<AttrValue> {
    Ok(AttrValue::Number(num("attr", "value", v)?))
}

/// A CFrame {x, y, z, yaw, pitch, roll} on the lattice; an error naming `what` when a value isn't finite.
pub fn cframe(what: &str, place: [f64; PIVOT_LEN]) -> Result<CFrame> {
    let mut out = [Milli(0); PIVOT_LEN];
    for (o, v) in out.iter_mut().zip(place) {
        *o = num(what, "cframe", v)?;
    }
    Ok(CFrame(out))
}

/// A CFrame {x, y, z, yaw, pitch, roll} as an attribute value on the lattice.
pub fn attr_cframe(place: [f64; PIVOT_LEN]) -> Result<AttrValue> {
    Ok(AttrValue::CFrame(cframe("attr", place)?))
}

/// A part's placement and look for [`ElementWriter::part`].
#[derive(Clone, Debug)]
pub struct PartSpec<'a> {
    /// The shape.
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The size (sx, sy, sz), each positive.
    pub size: Vec3,
    /// Yaw, pitch and roll, degrees.
    pub angles: [f64; 3],
    /// The finish key.
    pub finish: &'a str,
    /// The element's Meta row (0 none).
    pub meta: u32,
    /// The flags.
    pub flags: &'a str,
    /// The model.
    pub model: Ref,
}

/// A light row's values ([`ElementWriter::light`]).
#[derive(Clone, Debug)]
pub struct LightSpec<'a> {
    /// `spot`, `surface`, `point`, or `kit:<Kit.Light kind>`.
    pub class: &'a str,
    /// The face ("" none).
    pub face: &'a str,
    /// The range.
    pub range: f64,
    /// The angle.
    pub angle: f64,
    /// The brightness.
    pub brightness: f64,
    /// The colour finish key ("" allowed for a kit light).
    pub colour: &'a str,
    /// Shadows.
    pub shadows: bool,
    /// Enabled.
    pub enabled: bool,
}

/// One element's writer.
#[derive(Clone, Debug)]
pub struct ElementWriter {
    rows: ElementRows,
    declared: Option<FinishSet>,
}

impl ElementWriter {
    /// A writer for the element `id`.
    #[must_use]
    pub fn new(id: ElementId) -> Self {
        Self {
            rows: ElementRows::new(id),
            declared: None,
        }
    }

    /// A writer for the element `id` whose finish keys must be among `declared`, the node's declared finishes
    /// (`FinishSet::from_inputs`).
    #[must_use]
    pub fn with_finishes(id: ElementId, declared: FinishSet) -> Self {
        Self {
            rows: ElementRows::new(id),
            declared: Some(declared),
        }
    }

    /// The rows written.
    #[must_use]
    pub fn finish(self) -> ElementRows {
        self.rows
    }

    /// The rows written so far.
    #[must_use]
    pub fn rows(&self) -> &ElementRows {
        &self.rows
    }

    /// Checks a reference names a row of `len` already written (a foreign one is checked at assembly).
    fn check_ref(what: &str, r: &Ref, len: usize, allow_none: bool) -> Result<()> {
        match r {
            Ref::None if allow_none => Ok(()),
            Ref::None => Err(row_error(what, "a reference is required here")),
            Ref::Local(i) if *i >= 1 && usize::try_from(*i).is_ok_and(|i| i <= len) => Ok(()),
            Ref::Local(i) => Err(row_error(what, format!("{i} isn't a row index (1..{len})"))),
            Ref::Foreign(..) => Ok(()),
        }
    }

    /// `model(name, parent, stream, attrs, tags, pivot)`: a Models row; returns its local reference.
    pub fn model(
        &mut self,
        name: &str,
        parent: Ref,
        stream: Stream,
        attrs: Vec<(String, AttrValue)>,
        tags: Vec<String>,
        pivot: Option<(&str, [f64; 6])>,
    ) -> Result<Ref> {
        let what = "model";
        let name = text(what, "name", name)?;
        Self::check_ref(what, &parent, self.rows.models.len(), true)?;
        for (k, _) in &attrs {
            text(what, "an attribute name", k)?;
        }
        for t in &tags {
            text(what, "a tag", t)?;
        }
        let pivot = match pivot {
            Some((attr, place)) => {
                let attr = text(what, "pivot_attr", attr)?;
                let mut out = [Milli(0); 6];
                for (o, v) in out.iter_mut().zip(place) {
                    *o = num(what, "pivot", v)?;
                }
                Some(Pivot { attr, place: out })
            }
            None => None,
        };
        let names: Vec<&str> = attrs.iter().map(|(k, _)| k.as_str()).collect();
        if names.iter().enumerate().any(|(i, k)| names[..i].contains(k)) {
            return Err(row_error(what, "an attribute name is given twice"));
        }
        self.rows.models.push(Model {
            name,
            parent,
            stream,
            attrs,
            tags,
            pivot,
            level_of_detail: None,
            world_pivot: None,
        });
        Ok(Ref::Local(count_u32(self.rows.models.len())?))
    }

    /// Sets the level of detail of `model`, a Models row this element wrote (none until set: Roblox's default).
    pub fn level_of_detail(&mut self, model: &Ref, level: LevelOfDetail) -> Result<()> {
        self.own_model("level_of_detail", model)?.level_of_detail = Some(level);
        Ok(())
    }

    /// Sets the world pivot of `model`, a Models row this element wrote, to the CFrame {x, y, z, yaw, pitch, roll}
    /// (none until set: the builder leaves Roblox's default).
    pub fn world_pivot(&mut self, model: &Ref, place: [f64; PIVOT_LEN]) -> Result<()> {
        let what = "world_pivot";
        let frame = cframe(what, place)?;
        self.own_model(what, model)?.world_pivot = Some(frame);
        Ok(())
    }

    /// The Models row `model` names, one this element wrote; an error naming `what` otherwise.
    fn own_model(&mut self, what: &str, model: &Ref) -> Result<&mut Model> {
        let Ref::Local(i) = model else {
            return Err(row_error(what, "the model must be one of this element's Models rows"));
        };
        usize::try_from(*i)
            .ok()
            .and_then(|i| i.checked_sub(1))
            .and_then(|i| self.rows.models.get_mut(i))
            .ok_or_else(|| row_error(what, format!("{i} isn't a Models row")))
    }

    /// `meta(source_id, group, component, placement)`: a Meta row; the same tuple returns the same index.
    pub fn meta(&mut self, source_id: &str, group: &str, component: &str, placement: &str) -> Result<u32> {
        let what = "meta";
        let m = Meta {
            source_id: text(what, "source_id", source_id)?,
            group: text(what, "group", group)?,
            component: text(what, "component", component)?,
            placement: text(what, "placement", placement)?,
        };
        if let Some(i) = self.rows.meta.iter().position(|x| *x == m) {
            return count_u32(i + 1);
        }
        self.rows.meta.push(m);
        count_u32(self.rows.meta.len())
    }

    /// `box`, `wedge`, `cyl` or `ball`: a Parts row; returns its local index. A ring is written with its bore by
    /// [`ElementWriter::ring`].
    pub fn part(&mut self, spec: &PartSpec<'_>) -> Result<u32> {
        if spec.shape == Shape::Ring {
            return Err(row_error(
                spec.shape.name(),
                "a ring is written with its bore by ring()",
            ));
        }
        self.any_part(spec)
    }

    /// `ring(spec, inner)`: a Parts row of shape `ring` and its RingBores row, the bore `inner` across, coaxial with
    /// the part's local x; returns the part's local index. The bore must be positive and narrower than the ring's
    /// outer diameter, min(sy, sz), on the lattice.
    pub fn ring(&mut self, spec: &PartSpec<'_>, inner: f64) -> Result<u32> {
        let what = "ring";
        if spec.shape != Shape::Ring {
            return Err(row_error(
                what,
                format!("the shape must be ring, got {}", spec.shape.name()),
            ));
        }
        let bore = num(what, "inner", inner)?;
        let outer = num(what, "a size", spec.size.y.min(spec.size.z))?;
        if bore.0 <= 0 || bore >= outer {
            return Err(row_error(
                what,
                format!(
                    "the bore must be positive and under the outer diameter {}, got {inner}",
                    outer.to_f64()
                ),
            ));
        }
        let at = self.any_part(spec)?;
        self.add(RowKey::RingBores, vec![Cell::Ref(Ref::Local(at)), Cell::Num(bore)])?;
        Ok(at)
    }

    /// A Parts row of any shape.
    fn any_part(&mut self, spec: &PartSpec<'_>) -> Result<u32> {
        let what = spec.shape.name();
        let c = [spec.centre.x, spec.centre.y, spec.centre.z];
        let s = [spec.size.x, spec.size.y, spec.size.z];
        let mut centre = [Milli(0); 3];
        let mut size = [Milli(0); 3];
        let mut angles = [Milli(0); 3];
        for i in 0..3 {
            centre[i] = num(what, "a centre", c[i])?;
            angles[i] = num(what, "an angle", spec.angles[i])?;
            size[i] = num(what, "a size", s[i])?;
            if size[i].0 <= 0 {
                return Err(row_error(
                    what,
                    format!("a size must be positive on the lattice, got {}", s[i]),
                ));
            }
        }
        if usize::try_from(spec.meta).map_or(true, |m| m > self.rows.meta.len()) {
            return Err(row_error(what, format!("{} isn't a Meta index", spec.meta)));
        }
        let flags = Flags::parse(spec.flags).ok_or_else(|| {
            row_error(
                what,
                format!("flags must be distinct letters of dsnS, got {:?}", spec.flags),
            )
        })?;
        Self::check_ref(what, &spec.model, self.rows.models.len(), true)?;
        self.rows.parts.push(Part {
            shape: spec.shape,
            centre,
            size,
            angles,
            finish: finish(self.declared.as_ref(), what, "finish", spec.finish)?,
            meta: spec.meta,
            flags,
            model: spec.model.clone(),
        });
        count_u32(self.rows.parts.len())
    }

    /// `member(a, b, w, h)`: a part from plan point a to b, |b - a| along local x, w across (sy), h up (sz), roll 0;
    /// `spec`'s centre, size and angles are replaced. An error for a zero length.
    pub fn member(&mut self, a: Vec3, b: Vec3, w: f64, h: f64, spec: &PartSpec<'_>) -> Result<u32> {
        let (centre, length, yaw, pitch) = member_frame(a, b)?;
        self.part(&PartSpec {
            centre,
            size: Vec3::new(length, w, h),
            angles: [yaw, pitch, 0.0],
            ..spec.clone()
        })
    }

    /// Adds a per-part row after checking its shape and its local references.
    fn add(&mut self, key: RowKey, row: Vec<Cell>) -> Result<u32> {
        let what = key.name();
        if !key.fits(&row) {
            return Err(row_error(what, "the row doesn't fit the key's fields"));
        }
        for ((_, col), cell) in key.fields().iter().zip(&row) {
            if let (crate::rows::schema::Col::Ref(t), Cell::Ref(r)) = (col, cell) {
                let len = match t {
                    crate::rows::schema::Target::Part => self.rows.parts.len(),
                    crate::rows::schema::Target::Model => self.rows.models.len(),
                    crate::rows::schema::Target::Attachment => self.rows.rows(RowKey::Attachments).len(),
                    crate::rows::schema::Target::TabletPlace => self.rows.rows(RowKey::TabletPlaces).len(),
                    crate::rows::schema::Target::Light => self.rows.rows(RowKey::Lights).len(),
                };
                Self::check_ref(what, r, len, false)?;
            }
        }
        self.rows.push_row(key, row)
    }

    /// `name(part, name)`.
    pub fn name(&mut self, part: Ref, name: &str) -> Result<u32> {
        let name = text("name", "name", name)?;
        self.add(RowKey::PartNames, vec![Cell::Ref(part), Cell::Str(name)])
    }

    /// `tag(part, tag)`.
    pub fn tag(&mut self, part: Ref, tag: &str) -> Result<u32> {
        let tag = text("tag", "tag", tag)?;
        self.add(RowKey::PartTags, vec![Cell::Ref(part), Cell::Str(tag)])
    }

    /// `attr(part, name, value)`.
    pub fn attr(&mut self, part: Ref, name: &str, value: AttrValue) -> Result<u32> {
        let name = text("attr", "name", name)?;
        self.add(
            RowKey::PartAttrs,
            vec![Cell::Ref(part), Cell::Str(name), Cell::Attr(value)],
        )
    }

    /// `light(part, ...)`.
    pub fn light(&mut self, part: Ref, l: &LightSpec<'_>) -> Result<u32> {
        let what = "light";
        let is_kit = l.class.len() > LIGHT_KIT.len() && l.class.starts_with(LIGHT_KIT);
        if !is_kit && !LIGHT_CLASSES.contains(&l.class) {
            return Err(row_error(
                what,
                format!("class must be one of {LIGHT_CLASSES:?} or kit:<kind>"),
            ));
        }
        if !is_kit || !l.colour.is_empty() {
            finish(self.declared.as_ref(), what, "colour", l.colour)?;
        }
        let row = vec![
            Cell::Ref(part),
            Cell::Str(l.class.to_owned()),
            Cell::Str(l.face.to_owned()),
            Cell::Num(num(what, "range", l.range)?),
            Cell::Num(num(what, "angle", l.angle)?),
            Cell::Num(num(what, "brightness", l.brightness)?),
            Cell::Str(l.colour.to_owned()),
            Cell::Bool(l.shadows),
            Cell::Bool(l.enabled),
        ];
        self.add(RowKey::Lights, row)
    }

    /// `attach(part, name, ox, oy, oz)`: returns the Attachments index a beam names.
    pub fn attach(&mut self, part: Ref, name: &str, offset: Vec3) -> Result<u32> {
        let what = "attach";
        let row = vec![
            Cell::Ref(part),
            Cell::Str(text(what, "name", name)?),
            Cell::Num(num(what, "ox", offset.x)?),
            Cell::Num(num(what, "oy", offset.y)?),
            Cell::Num(num(what, "oz", offset.z)?),
        ];
        self.add(RowKey::Attachments, row)
    }

    /// `attach_tag(attachment, tag)`: a tag on an Attachments row's Attachment.
    pub fn attach_tag(&mut self, attachment: Ref, tag: &str) -> Result<u32> {
        let tag = text("attach_tag", "tag", tag)?;
        self.add(RowKey::AttachTags, vec![Cell::Ref(attachment), Cell::Str(tag)])
    }

    /// `attach_attr(attachment, name, value)`: an attribute on an Attachments row's Attachment.
    pub fn attach_attr(&mut self, attachment: Ref, name: &str, value: AttrValue) -> Result<u32> {
        let name = text("attach_attr", "name", name)?;
        self.add(
            RowKey::AttachAttrs,
            vec![Cell::Ref(attachment), Cell::Str(name), Cell::Attr(value)],
        )
    }

    /// `light_tag(light, tag)`: a tag on a Lights row's Light.
    pub fn light_tag(&mut self, light: Ref, tag: &str) -> Result<u32> {
        let tag = text("light_tag", "tag", tag)?;
        self.add(RowKey::LightTags, vec![Cell::Ref(light), Cell::Str(tag)])
    }

    /// `light_attr(light, name, value)`: an attribute on a Lights row's Light.
    pub fn light_attr(&mut self, light: Ref, name: &str, value: AttrValue) -> Result<u32> {
        let name = text("light_attr", "name", name)?;
        self.add(
            RowKey::LightAttrs,
            vec![Cell::Ref(light), Cell::Str(name), Cell::Attr(value)],
        )
    }

    /// `emitter(part, kind, enabled)`.
    pub fn emitter(&mut self, part: Ref, kind: &str, enabled: bool) -> Result<u32> {
        if !EMITTER_KINDS.contains(&kind) {
            return Err(row_error(
                "emitter",
                format!("kind must be one of {EMITTER_KINDS:?}, got {kind:?}"),
            ));
        }
        self.add(
            RowKey::Emitters,
            vec![Cell::Ref(part), Cell::Str(kind.to_owned()), Cell::Bool(enabled)],
        )
    }

    /// `sign(part, face, text, font, colour, style)`: no middle dot in the text.
    pub fn sign(&mut self, part: Ref, face: &str, words: &str, font: &str, colour: &str, style: &str) -> Result<u32> {
        let what = "sign";
        if words.contains(MIDDLE_DOT) {
            return Err(row_error(what, format!("no middle dot in game text: {words:?}")));
        }
        if !SIGN_STYLES.contains(&style) {
            return Err(row_error(
                what,
                format!("style must be one of {SIGN_STYLES:?}, got {style:?}"),
            ));
        }
        finish(self.declared.as_ref(), what, "colour", colour)?;
        let row = vec![
            Cell::Ref(part),
            Cell::Str(text(what, "face", face)?),
            Cell::Str(text(what, "text", words)?),
            Cell::Str(text(what, "font", font)?),
            Cell::Str(colour.to_owned()),
            Cell::Str(style.to_owned()),
        ];
        self.add(RowKey::Signs, row)
    }

    /// `interior(part, entry)`.
    pub fn interior(&mut self, part: Ref, entry: &str) -> Result<u32> {
        let entry = text("interior", "entry", entry)?;
        self.add(RowKey::Interiors, vec![Cell::Ref(part), Cell::Str(entry)])
    }

    /// `tablet_place(part, place, key, name, tablet)`: returns the TabletPlaces index a seat names. The place stands at
    /// its part's own CFrame.
    pub fn tablet_place(&mut self, part: Ref, place: &str, key: &str, name: &str, tablet: bool) -> Result<u32> {
        let row = Self::tablet_place_row(part, place, key, name, tablet)?;
        self.add(RowKey::TabletPlaces, row)
    }

    /// [`ElementWriter::tablet_place`] standing at `offset` from its part: {x, y, z, yaw, pitch, roll} in the part's
    /// own plan axes ([`crate::rows::names::TABLET_PLACE_COLUMNS_OFFSET`]), each on the lattice.
    pub fn tablet_place_at(
        &mut self,
        part: Ref,
        place: &str,
        key: &str,
        name: &str,
        tablet: bool,
        offset: [f64; PIVOT_LEN],
    ) -> Result<u32> {
        let mut row = Self::tablet_place_row(part, place, key, name, tablet)?;
        for v in offset {
            row.push(Cell::Num(num("tablet_place", "offset", v)?));
        }
        self.add(RowKey::TabletPlaces, row)
    }

    /// A TabletPlaces row's fields.
    fn tablet_place_row(part: Ref, place: &str, key: &str, name: &str, tablet: bool) -> Result<Vec<Cell>> {
        let what = "tablet_place";
        Ok(vec![
            Cell::Ref(part),
            Cell::Str(text(what, "place", place)?),
            Cell::Str(text(what, "key", key)?),
            Cell::Str(text(what, "name", name)?),
            Cell::Bool(tablet),
        ])
    }

    /// `tablet_seat(list, seat, name)`: a local seat must be flagged as a Seat.
    pub fn tablet_seat(&mut self, list: Ref, seat: Ref, name: &str) -> Result<u32> {
        let what = "tablet_seat";
        if let Ref::Local(i) = seat {
            let flagged = usize::try_from(i)
                .ok()
                .and_then(|i| self.rows.parts.get(i.wrapping_sub(1)))
                .is_some_and(|p| p.flags.has(FLAG_SEAT));
            if !flagged {
                return Err(row_error(what, format!("part {i} isn't flagged {FLAG_SEAT} (a Seat)")));
            }
        }
        let name = text(what, "name", name)?;
        self.add(
            RowKey::TabletSeats,
            vec![Cell::Ref(list), Cell::Ref(seat), Cell::Str(name)],
        )
    }

    /// `beam(part0, att0, part1, att1, ...)`: each local attachment on its part, segments at least 1, transparency
    /// from 0 to 1.
    pub fn beam(&mut self, b: &BeamSpec<'_>) -> Result<u32> {
        let what = "beam";
        for (part, att) in [(&b.part0, &b.att0), (&b.part1, &b.att1)] {
            if let (Ref::Local(_), Ref::Local(a)) = (part, att) {
                let on = usize::try_from(*a)
                    .ok()
                    .and_then(|a| self.rows.rows(RowKey::Attachments).get(a.wrapping_sub(1)))
                    .and_then(|row| row.first());
                if on.is_some_and(|c| *c != Cell::Ref(part.clone())) {
                    return Err(row_error(what, format!("attachment {a} isn't on its part")));
                }
            }
        }
        if b.segments < 1 {
            return Err(row_error(
                what,
                format!("segments must be a positive integer, got {}", b.segments),
            ));
        }
        if !(0.0..=1.0).contains(&b.transparency) {
            return Err(row_error(
                what,
                format!("transparency must be from 0 to 1, got {}", b.transparency),
            ));
        }
        finish(self.declared.as_ref(), what, "colour", b.colour)?;
        let segments = i64::from(b.segments);
        let row = vec![
            Cell::Ref(b.part0.clone()),
            Cell::Ref(b.att0.clone()),
            Cell::Ref(b.part1.clone()),
            Cell::Ref(b.att1.clone()),
            Cell::Num(num(what, "width0", b.width0)?),
            Cell::Num(num(what, "width1", b.width1)?),
            Cell::Num(num(what, "emission", b.emission)?),
            Cell::Num(luaupage_int(what, segments)?),
            Cell::Bool(b.face_camera),
            Cell::Bool(b.enabled),
            Cell::Str(b.colour.to_owned()),
            Cell::Num(num(what, "transparency", b.transparency)?),
        ];
        self.add(RowKey::Beams, row)
    }

    /// `gate(model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound)`: width positive.
    pub fn gate(&mut self, g: &GateSpec<'_>) -> Result<u32> {
        let what = "gate";
        if g.width <= 0.0 {
            return Err(row_error(what, format!("width must be positive, got {}", g.width)));
        }
        let row = vec![
            Cell::Ref(g.model.clone()),
            Cell::Num(num(what, "hx", g.hinge.x)?),
            Cell::Num(num(what, "hy", g.hinge.y)?),
            Cell::Num(num(what, "hz", g.hinge.z)?),
            Cell::Num(num(what, "width", g.width)?),
            Cell::Num(num(what, "cx", g.centre.0)?),
            Cell::Num(num(what, "cy", g.centre.1)?),
            Cell::Num(num(what, "open_yaw", g.open_yaw)?),
            Cell::Ref(g.carrier.clone()),
            Cell::Str(text(what, "sound", g.sound)?),
        ];
        self.add(RowKey::Gates, row)
    }

    /// `script(model, key)`: the scripts the allowlist names for `key` (one of [`SCRIPT_KEYS`], SeoulNames.Scripts),
    /// cloned into `model` by the builder; an error for a key the allowlist lacks.
    pub fn script(&mut self, model: Ref, key: &str) -> Result<u32> {
        let what = "script";
        if !SCRIPT_KEYS.contains(&key) {
            return Err(row_error(
                what,
                format!("key must be one of {SCRIPT_KEYS:?}, got {key:?}"),
            ));
        }
        self.add(RowKey::Scripts, vec![Cell::Ref(model), Cell::Str(key.to_owned())])
    }
}

/// An integer cell.
fn luaupage_int(what: &str, v: i64) -> Result<Milli> {
    v.checked_mul(geom::lattice::MILLI)
        .map(Milli)
        .ok_or_else(|| row_error(what, format!("{v} is off the lattice")))
}

/// A beam row's values ([`ElementWriter::beam`]).
#[derive(Clone, Debug)]
pub struct BeamSpec<'a> {
    /// The first part.
    pub part0: Ref,
    /// Its attachment.
    pub att0: Ref,
    /// The second part.
    pub part1: Ref,
    /// Its attachment.
    pub att1: Ref,
    /// The width at att0.
    pub width0: f64,
    /// The width at att1.
    pub width1: f64,
    /// LightEmission.
    pub emission: f64,
    /// Segments, at least 1.
    pub segments: u32,
    /// FaceCamera.
    pub face_camera: bool,
    /// Enabled.
    pub enabled: bool,
    /// The colour finish key.
    pub colour: &'a str,
    /// Transparency, 0 to 1.
    pub transparency: f64,
}

/// A gate row's values ([`ElementWriter::gate`]).
#[derive(Clone, Debug)]
pub struct GateSpec<'a> {
    /// The leaf's model.
    pub model: Ref,
    /// The hinge (hx, hy, hz).
    pub hinge: Vec3,
    /// The leaf's width, positive.
    pub width: f64,
    /// The opening's centre (cx, cy).
    pub centre: (f64, f64),
    /// The open yaw, relative to closed.
    pub open_yaw: f64,
    /// The carrier part.
    pub carrier: Ref,
    /// A Kit.Sound.Doors key.
    pub sound: &'a str,
}

#[cfg(test)]
mod tests {
    use super::*;

    fn spec(model: Ref) -> PartSpec<'static> {
        PartSpec {
            shape: Shape::Box,
            centre: Vec3::new(0.0, 0.0, -2.0),
            size: Vec3::new(40.0, 30.0, 4.0),
            angles: [0.0; 3],
            finish: "P:Concrete",
            meta: 0,
            flags: "s",
            model,
        }
    }

    #[test]
    fn writes_the_python_example() {
        let mut w = ElementWriter::new(ElementId::of("deck", "slab", "a").unwrap());
        let deck = w
            .model("Deck", Ref::None, Stream::Persistent, vec![], vec![], None)
            .unwrap();
        assert!(w.level_of_detail(&Ref::Local(2), LevelOfDetail::Disabled).is_err());
        w.level_of_detail(&deck, LevelOfDetail::Disabled).unwrap();
        let m = w.meta("seoul.deck.slab.001", "deck", "slab", "deck").unwrap();
        assert_eq!(w.meta("seoul.deck.slab.001", "deck", "slab", "deck").unwrap(), m);
        let slab = w
            .part(&PartSpec {
                meta: m,
                ..spec(deck.clone())
            })
            .unwrap();
        w.tag(Ref::Local(slab), "SeoulRail").unwrap();
        let rows = w.finish();
        assert_eq!(rows.parts.len(), 1);
        assert_eq!(rows.models[0].level_of_detail, Some(LevelOfDetail::Disabled));
        assert_eq!(rows.parts[0].size[0], Milli(40_000));
        assert_eq!(rows.rows(RowKey::PartTags).len(), 1);
    }

    #[test]
    fn rejects_what_seoul_rows_rejects() {
        let mut w = ElementWriter::new(ElementId::of("x", "y", "z").unwrap());
        assert!(
            w.part(&PartSpec {
                finish: "Concrete",
                ..spec(Ref::None)
            })
            .is_err()
        );
        assert!(
            w.part(&PartSpec {
                flags: "ss",
                ..spec(Ref::None)
            })
            .is_err()
        );
        assert!(
            w.part(&PartSpec {
                size: Vec3::new(0.0, 1.0, 1.0),
                ..spec(Ref::None)
            })
            .is_err()
        );
        assert!(w.part(&spec(Ref::Local(1))).is_err());
        assert!(w.tag(Ref::Local(1), "t").is_err());
        let p = w.part(&spec(Ref::None)).unwrap();
        assert!(
            w.sign(Ref::Local(p), "Front", "A \u{b7} B", "LabelFont", "P:Gold", "plate")
                .is_err()
        );
        assert!(w.tablet_seat(Ref::Local(1), Ref::Local(p), "Seat").is_err());
        let a = Vec3::new(1.0, 1.0, 1.0);
        assert!(w.member(a, a, 1.0, 1.0, &spec(Ref::None)).is_err());
    }
}
