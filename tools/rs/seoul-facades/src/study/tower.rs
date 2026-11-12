//! Ports the sink's pushes (html lines 245 to 257): `Tower.prototype.bb`, `tb`, `push` (line 248, a box under a
//! matrix), `boxW`, `blob` and `tree`, each raising `count` as the study does; and [`TagCursor`]'s methods, which give
//! every piece its [`PieceTag`] as the node harness attributes it (`oracle/recorder.js`).
//!
//! The study's `push` reads the global matrix `_m`; the port passes the matrix. A builder sets its builder
//! ([`TagCursor::set_builder`]) and its site before each drawing call ([`TagCursor::set_site`]); a shared helper draws
//! inside [`Tower::within`], where the outermost helper names the piece.

use super::mat4::Mat4;
use super::{PieceTag, TagCursor, Tagged, Tower, Tri};
use crate::names::{Builder, Helper, Mat};
use crate::{FacadeError, Result};

/// The name table reported when a piece is drawn before its builder is set: the tag has no builder key.
const BUILDER_TABLE: &str = "Builder";
/// `tree`'s canopy centre above its base, in radii (html line 257, `y + r * 0.8`).
const TREE_RISE: f64 = 0.8;
/// `tree`'s canopy height over its radius (html line 257, `r * 1.15`).
const TREE_TALL: f64 = 1.15;

impl TagCursor {
    /// The builder whose code draws from here on.
    pub fn set_builder(&mut self, builder: Builder) {
        self.builder = Some(builder);
    }

    /// The html line of the builder's next drawing call.
    pub fn set_site(&mut self, site: u32) {
        self.site = site;
    }

    /// Enters `helper`'s scope: it names the pieces drawn until [`TagCursor::leave`] unless an outer helper already
    /// does. Returns whether it took the scope, which `leave` is given back.
    pub fn enter(&mut self, helper: Helper) -> bool {
        if self.helper.is_some() {
            return false;
        }
        self.helper = Some(helper);
        true
    }

    /// Leaves a helper's scope: `entered` is what its [`TagCursor::enter`] returned.
    pub fn leave(&mut self, entered: bool) {
        if entered {
            self.helper = None;
        }
    }

    /// The tag the next piece will take, without advancing the call index (a primitive record's tag: its first
    /// piece's). Before [`TagCursor::set_builder`] it is a [`FacadeError::UnknownKey`] on the builder table with an
    /// empty key.
    pub fn peek(&self) -> Result<PieceTag> {
        let builder = self.builder.ok_or_else(|| FacadeError::UnknownKey {
            table: BUILDER_TABLE,
            key: String::new(),
        })?;
        Ok(PieceTag {
            builder,
            helper: self.helper.unwrap_or(Helper::Inline),
            site: self.site,
            call: self.calls.get(&self.site).copied().unwrap_or(0),
        })
    }

    /// The next piece's tag ([`TagCursor::peek`]), advancing its site's call index.
    pub fn tag(&mut self) -> Result<PieceTag> {
        let tag = self.peek()?;
        self.calls.insert(self.site, tag.call + 1);
        Ok(tag)
    }
}

impl Tower {
    /// Runs `body` in `helper`'s scope ([`TagCursor::enter`]), leaving it however `body` ends.
    pub fn within<R>(&mut self, helper: Helper, body: impl FnOnce(&mut Tower) -> Result<R>) -> Result<R> {
        let entered = self.cursor.enter(helper);
        let out = body(self);
        self.cursor.leave(entered);
        out
    }

    /// `bb(mat)`: `mat`'s boxes, opening its key on first use.
    pub fn bb(&mut self, mat: Mat) -> &mut Vec<Tagged<[f64; 16]>> {
        self.boxes.entry(mat)
    }

    /// `tb(mat)`: `mat`'s triangles, opening its key on first use.
    pub fn tb(&mut self, mat: Mat) -> &mut Vec<Tagged<Tri>> {
        self.tris.entry(mat)
    }

    /// `push(mat)`: a box of `mat` under the matrix `m` (the study's `_m`).
    pub fn push(&mut self, mat: Mat, m: &Mat4) -> Result<()> {
        let tag = self.cursor.tag()?;
        self.bb(mat).push(Tagged { piece: m.0, tag });
        self.count += 1;
        Ok(())
    }

    /// `boxW(mat, x, y, z, w, h, d)`: an axis-aligned box of `mat` centred on (x, y, z), w by h by d.
    #[allow(clippy::too_many_arguments)]
    pub fn box_w(&mut self, mat: Mat, x: f64, y: f64, z: f64, w: f64, h: f64, d: f64) -> Result<()> {
        let m = Mat4::make_translation(x, y, z).multiply(&Mat4::make_scale(w, h, d));
        self.push(mat, &m)
    }

    /// `blob(mat, x, y, z, sx, sy, sz)`: a blob of `mat` centred on (x, y, z), scaled (sx, sy, sz).
    #[allow(clippy::too_many_arguments)]
    pub fn blob(&mut self, mat: Mat, x: f64, y: f64, z: f64, sx: f64, sy: f64, sz: f64) -> Result<()> {
        let tag = self.cursor.tag()?;
        self.blobs.entry(mat).push(Tagged {
            piece: [x, y, z, sx, sy, sz],
            tag,
        });
        self.count += 1;
        Ok(())
    }

    /// `tree(x, y, z, r)`: a green canopy of radius `r` standing on (x, y, z).
    pub fn tree(&mut self, x: f64, y: f64, z: f64, r: f64) -> Result<()> {
        self.within(Helper::Tree, |t| {
            t.blob(Mat::Green, x, y + r * TREE_RISE, z, r, r * TREE_TALL, r)
        })
    }
}
