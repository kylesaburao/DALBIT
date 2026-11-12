//! Where a study piece comes from: the builder whose code drew it and the outermost helper it was drawn through, named
//! as the node harness attributes them (`oracle/recorder.js`, by html line ranges), and the study functions the port
//! follows, each with its line in the spec.

use super::named_enum;

named_enum! {
    /// The study builder a piece's call site lies in (`recorder.js`'s `BUILDERS`).
    pub enum Builder {
        /// `buildGust` (html lines 523 to 638).
        Gust => "gust",
        /// `buildNeedle` (lines 639 to 796).
        Needle => "needle",
        /// `buildGate` (lines 797 to 924).
        Gate => "gate",
        /// `buildPark` (lines 937 to 1012), called by `buildGate`.
        Park => "park",
        /// `ceilingArt` (lines 1013 to 1038), called by `buildGate`.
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
        /// `siteEnv` (line 196), a tower's site and the stadium's envelope in its frame; it draws nothing itself.
        SiteEnv => "siteEnv",
        /// `stadiumBay` (line 207), where a collar meets the stadium; it draws nothing itself.
        StadiumBay => "stadiumBay",
        /// `eaveProf` (line 342).
        EaveProf => "eaveProf",
        /// `lipProf` (line 345).
        LipProf => "lipProf",
        /// `railProf` (line 348).
        RailProf => "railProf",
        /// `band` (line 351).
        Band => "band",
        /// `bracket` (line 356).
        Bracket => "bracket",
        /// `hbar` (line 362).
        Hbar => "hbar",
        /// `vbar` (line 363).
        Vbar => "vbar",
        /// `vline` (line 364).
        Vline => "vline",
        /// `frameBars` (line 365).
        FrameBars => "frameBars",
        /// `diagBars` (line 369).
        DiagBars => "diagBars",
        /// `gridBars` (line 380).
        GridBars => "gridBars",
        /// `ajaCell` (line 386).
        AjaCell => "ajaCell",
        /// `louvres` (line 395).
        Louvres => "louvres",
        /// `loggia` (line 398).
        Loggia => "loggia",
        /// `glassSlices` (line 408).
        GlassSlices => "glassSlices",
        /// `collarGlass` (line 420), the collar's glass; only `collar` calls it, so its pieces carry [`Helper::Collar`].
        CollarGlass => "collarGlass",
        /// `collar` (line 444).
        Collar => "collar",
        /// `collarStop` (line 474), the collar's drum face; only `collar` calls it, so its pieces carry
        /// [`Helper::Collar`].
        CollarStop => "collarStop",
        /// `seal` (line 506).
        Seal => "seal",
        /// `plantTerrace` (line 511).
        PlantTerrace => "plantTerrace",
        /// `Tower.prototype.tree` (line 257).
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
            Self::Matrix4 => 244,
            Self::ChamferRect => 81,
            Self::TowerPush => 248,
            Self::Quad => 268,
            Self::Prism => 285,
            Self::Ring => 307,
            Self::Fbox => 259,
            Self::Collar => 444,
            Self::SiteEnv => 196,
            Self::BuildGust => 523,
            Self::BuildNeedle => 639,
            Self::BuildGate => 797,
            Self::BuildPark => 937,
            Self::CeilingArt => 1013,
            Self::LitTexture => 1077,
        }
    }
}
