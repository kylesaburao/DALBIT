//! The named tolerances, each with its Python source. Plan coordinates run to thousands of studs with millimetre detail;
//! every test below works on differences of nearby points (a cross or dot of two edge vectors), so these absolute
//! values hold at plan scale as they do in the Python.

/// Lengths closer than this are equal: far below a part's precision, far above float rounding (`LENGTH_EPS` of
/// `studio/context/seoul_stadium_geom.py`).
pub const LENGTH_EPS: f64 = 1e-7;
/// Areas below this are rounding along a shared edge or point, not an overlap or a region (`AREA_EPS` of
/// `studio/context/seoul_stadium_geom.py`).
pub const AREA_EPS: f64 = 1e-6;
/// The fewest corners a polygon has (`MIN_POLYGON_SIDES` of `studio/context/seoul_stadium_geom.py`).
pub const MIN_POLYGON_SIDES: usize = 3;
/// How near a segment a point counts as on it (`ON_SEGMENT_EPS` of `studio/context/seoul_landscape_geom.py`).
pub const ON_SEGMENT_EPS: f64 = 1e-9;
/// How near a band's edge a vertex counts as on it, and the least height a band overlap has (`BAND_EPS` of
/// `studio/context/seoul_landscape_geom.py`).
pub const BAND_EPS: f64 = 1e-6;
/// A cut rect or span narrower than this is left out: the site's default for the rect cuts' `min_piece` argument
/// (`MIN_PIECE` of `studio/context/seoul_landscape_geom.py`, a design value the caller passes on).
pub const MIN_PIECE: f64 = 1.0;
/// A turn whose cross product is above `-CONVEX_EPS` is left or straight (`is_convex`'s default `eps` in
/// `studio/context/seoul_landscape_geom.py`).
pub const CONVEX_EPS: f64 = 1e-9;
/// A corner whose turn's cross product is within `COLLINEAR_EPS` times its first side's length lies on a straight run
/// (`drop_collinear`'s default `eps` in `studio/context/seoul_landscape_geom.py`).
pub const COLLINEAR_EPS: f64 = 1e-9;
/// A corner is an ear only when its turn's cross product is above this (`triangulate`'s literal in
/// `studio/context/seoul_landscape_geom.py`).
pub const EAR_EPS: f64 = 1e-12;
/// A polygon with an area at most this isn't simple (`is_simple`'s literal in
/// `studio/context/seoul_landscape_geom.py`).
pub const SIMPLE_AREA_EPS: f64 = 1e-9;
/// A point whose side-of-line cross product is within this lies on the line (`segments_meet`'s literal in
/// `studio/context/seoul_landscape_geom.py`).
pub const SIDE_EPS: f64 = 1e-12;
/// A side shorter than this has no normal (`edges`' literal in `studio/context/seoul_landscape_geom.py`).
pub const EDGE_EPS: f64 = 1e-9;
/// A rect axis whose dot with a polygon side's normal is under this runs along that side (`clip`'s literal in
/// `studio/context/seoul_landscape_geom.py`), and a kept half-size this close to the whole is uncut (`removed_part`'s).
pub const AXIS_EPS: f64 = 1e-9;
/// A polygon enclosing less than this has no area centroid (`poly_centroid`'s literal in
/// `studio/context/seoul_landscape_geom.py`).
pub const CENTROID_AREA_EPS: f64 = 1e-12;
/// Two unit segment directions of an open polyline whose cross product is under this are parallel: their offset
/// corner is the next segment's moved start (`EPS` of `studio/context/seoul_towers_layout.py`, its `offset_chain`).
pub const CHAIN_PARALLEL_EPS: f64 = 1e-6;
/// The default limit on an offset corner's mitre, as a multiple of the offset distance: `1 / sin(a / 2)` for a corner
/// of interior angle `a`, so 100 allows corners down to about 1.15 degrees. The Python offsets have no limit; past this
/// the corner would be a spike, and the offset is an error instead.
pub const MITRE_LIMIT: f64 = 100.0;
/// [`crate::spans::frange`] takes a value this far past its end (`frange`'s literal in
/// `studio/context/seoul_landscape_geom.py`).
pub const FRANGE_EPS: f64 = 1e-9;
