//! Where a study piece comes from: the builder whose code drew it and the outermost helper it was drawn through, named
//! as the node harness attributes them (`oracle/recorder.js`, by html line ranges), and the study functions the port
//! follows, each with its line in the spec.

use super::named_enum;

named_enum! {
    /// The study builder a piece's call site lies in (`recorder.js`'s `BUILDERS`).
    pub enum Builder {
        /// `buildGust` (html lines 750 to 866).
        Gust => "gust",
        /// `buildNeedle` (lines 867 to 1025).
        Needle => "needle",
        /// `buildGate` (lines 1026 to 1154).
        Gate => "gate",
        /// `buildPark` (lines 1167 to 1242), called by `buildGate`.
        Park => "park",
        /// `ceilingArt` (lines 1243 to 1268), called by `buildGate`.
        Ceiling => "ceiling",
    }
}

named_enum! {
    /// The outermost shared helper a piece was drawn through (`recorder.js`'s `HELPERS`), or [`Helper::Inline`] when
    /// its builder drew it directly. It holds every helper in `HELPERS`, including those that never tag a piece because
    /// they draw nothing or only run inside another helper, which is then the outermost.
    pub enum Helper {
        /// Drawn by the builder's own code.
        Inline => "inline",
        /// `clipHP` (line 134), the half-plane clip; it draws nothing itself.
        ClipHp => "clipHP",
        /// `siteEnv` (line 224), a tower's site and the stadium's envelope in its frame; it draws nothing itself.
        SiteEnv => "siteEnv",
        /// `stadiumBay` (line 235), where a collar meets the stadium; it draws nothing itself.
        StadiumBay => "stadiumBay",
        /// `eaveProf` (line 370).
        EaveProf => "eaveProf",
        /// `lipProf` (line 373).
        LipProf => "lipProf",
        /// `railProf` (line 376).
        RailProf => "railProf",
        /// `band` (line 379).
        Band => "band",
        /// `bracket` (line 384).
        Bracket => "bracket",
        /// `hbar` (line 390).
        Hbar => "hbar",
        /// `vbar` (line 391).
        Vbar => "vbar",
        /// `vline` (line 392).
        Vline => "vline",
        /// `frameBars` (line 393).
        FrameBars => "frameBars",
        /// `diagBars` (line 397).
        DiagBars => "diagBars",
        /// `gridBars` (line 408).
        GridBars => "gridBars",
        /// `ajaCell` (line 414).
        AjaCell => "ajaCell",
        /// `louvres` (line 423).
        Louvres => "louvres",
        /// `loggia` (line 426).
        Loggia => "loggia",
        /// `glassSlices` (line 436).
        GlassSlices => "glassSlices",
        /// `collarGlass` (line 448), the collar's glass; only `collar` calls it, so its pieces carry [`Helper::Collar`].
        CollarGlass => "collarGlass",
        /// `collar` (line 472).
        Collar => "collar",
        /// `collarStop` (line 502), the collar's drum face; only `collar` calls it, so its pieces carry
        /// [`Helper::Collar`].
        CollarStop => "collarStop",
        /// `collarSeat` (line 539), the junction seat, passage and doors; each builder draws it last.
        CollarSeat => "collarSeat",
        /// `seal` (line 733).
        Seal => "seal",
        /// `plantTerrace` (line 738).
        PlantTerrace => "plantTerrace",
        /// `Tower.prototype.tree` (line 285).
        Tree => "tree",
    }
}

named_enum! {
    /// A study function the port follows (one per stub module), by its name in the spec.
    pub enum StudyFn {
        /// The study's random numbers (`study::rng`).
        Rnd => "rnd",
        /// `Math.hypot` and `Math.round` as the study calls them (`study::jsmath`): hypot is Rust's plain
        /// `f64::hypot`, round takes halves toward +infinity as JS does.
        MathHypot => "Math.hypot",
        /// three.js r128's `Matrix4` as the study composes it (`study::mat4`).
        Matrix4 => "THREE.Matrix4",
        /// The plan polygons (`study::poly`).
        ChamferRect => "chamferRect",
        /// The sink's box, blob and tree pushes (`study::tower`).
        TowerPush => "Tower.prototype.push",
        /// Two triangles of a quad (`study::quad`).
        Quad => "quad",
        /// Prisms: shells, slabs, glass slices (`study::prism`).
        Prism => "Tower.prototype.prism",
        /// Profile tubes along a polygon (`study::ring`).
        Ring => "Tower.prototype.ring",
        /// A box on a face (`study::fbox`).
        Fbox => "fbox",
        /// The shared facade pieces (`study::pieces`).
        Collar => "collar",
        /// The towers' sites and the stadium's envelope (`study::site`).
        SiteEnv => "siteEnv",
        /// GUST (`study::gust`).
        BuildGust => "buildGust",
        /// NEEDLE (`study::needle`).
        BuildNeedle => "buildNeedle",
        /// SKY GATE (`study::gate`).
        BuildGate => "buildGate",
        /// SKY GATE's park (`study::park`).
        BuildPark => "buildPark",
        /// The ceiling painting (`study::ceiling`).
        CeilingArt => "ceilingArt",
        /// The lit-room textures (`study::rooms`).
        LitTexture => "litTexture",
    }
}

impl StudyFn {
    /// The function's first line in the spec (`facade-3d.html` at [`crate::SPEC_SHA256`]); for V8's and three.js's
    /// functions, the study's first use.
    pub const fn line(self) -> u32 {
        match self {
            Self::Rnd => 77,
            Self::MathHypot => 96,
            Self::Matrix4 => 272,
            Self::ChamferRect => 81,
            Self::TowerPush => 276,
            Self::Quad => 296,
            Self::Prism => 313,
            Self::Ring => 335,
            Self::Fbox => 287,
            Self::Collar => 472,
            Self::SiteEnv => 224,
            Self::BuildGust => 750,
            Self::BuildNeedle => 867,
            Self::BuildGate => 1026,
            Self::BuildPark => 1167,
            Self::CeilingArt => 1243,
            Self::LitTexture => 1307,
        }
    }
}
