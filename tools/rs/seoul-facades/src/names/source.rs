//! Where a study piece comes from: the builder whose code drew it and the outermost helper it was drawn through, named
//! as the node harness attributes them (`oracle/recorder.js`, by html line ranges), and the study functions the port
//! follows, each with its line in the spec.

use super::named_enum;

named_enum! {
    /// The study builder a piece's call site lies in (`recorder.js`'s `BUILDERS`).
    pub enum Builder {
        /// `buildGust` (html lines 343 to 455).
        Gust => "gust",
        /// `buildNeedle` (lines 456 to 565).
        Needle => "needle",
        /// `buildGate` (lines 566 to 680).
        Gate => "gate",
        /// `buildPark` (lines 693 to 768), called by `buildGate`.
        Park => "park",
        /// `ceilingArt` (lines 769 to 794), called by `buildGate`.
        Ceiling => "ceiling",
    }
}

named_enum! {
    /// The outermost shared helper a piece was drawn through (`recorder.js`'s `HELPERS`), or [`Helper::Inline`] when
    /// its builder drew it directly.
    pub enum Helper {
        /// Drawn by the builder's own code.
        Inline => "inline",
        /// `eaveProf` (line 227).
        EaveProf => "eaveProf",
        /// `lipProf` (line 230).
        LipProf => "lipProf",
        /// `railProf` (line 233).
        RailProf => "railProf",
        /// `band` (line 236).
        Band => "band",
        /// `bracket` (line 241).
        Bracket => "bracket",
        /// `hbar` (line 247).
        Hbar => "hbar",
        /// `vbar` (line 248).
        Vbar => "vbar",
        /// `vline` (line 249).
        Vline => "vline",
        /// `frameBars` (line 250).
        FrameBars => "frameBars",
        /// `diagBars` (line 254).
        DiagBars => "diagBars",
        /// `gridBars` (line 265).
        GridBars => "gridBars",
        /// `ajaCell` (line 271).
        AjaCell => "ajaCell",
        /// `louvres` (line 280).
        Louvres => "louvres",
        /// `loggia` (line 283).
        Loggia => "loggia",
        /// `glassSlices` (line 293).
        GlassSlices => "glassSlices",
        /// `collar` (line 305).
        Collar => "collar",
        /// `seal` (line 326).
        Seal => "seal",
        /// `plantTerrace` (line 331).
        PlantTerrace => "plantTerrace",
        /// `Tower.prototype.tree` (line 147).
        Tree => "tree",
    }
}

named_enum! {
    /// A study function the port follows (one per stub module), by its name in the spec.
    pub enum StudyFn {
        /// The study's random numbers (`study::rng`).
        Rnd => "rnd",
        /// V8's `Math.hypot` and `Math.round` as the study calls them (`study::jsmath`).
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
            Self::Rnd => 75,
            Self::MathHypot => 94,
            Self::Matrix4 => 134,
            Self::ChamferRect => 79,
            Self::TowerPush => 138,
            Self::Quad => 158,
            Self::Prism => 175,
            Self::Ring => 197,
            Self::Fbox => 149,
            Self::Collar => 305,
            Self::BuildGust => 343,
            Self::BuildNeedle => 456,
            Self::BuildGate => 566,
            Self::BuildPark => 693,
            Self::CeilingArt => 769,
            Self::LitTexture => 819,
        }
    }
}
