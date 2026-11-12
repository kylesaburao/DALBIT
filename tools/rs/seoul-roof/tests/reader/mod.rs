//! The joint oracle's reader (tests only): the dump's values (floats as their repr strings, "raise" for a call that
//! raised), the joint module's inputs read from them, and [`Check`], which compares within the design's parity
//! tolerance and keeps what differs.
#![allow(dead_code)]

use geom::Vec3;
use serde_json::Value;

use seoul_roof::joint::Bar;
use seoul_roof::joint::Result;
use seoul_roof::joint::Section;
use seoul_roof::joint::mitre::Shape;
use seoul_roof::joint::turn::TurnPiece;
use seoul_roof::joint::wedge::{Piece, RunFrame};

/// The design's parity tolerance (`docs/detail-notes/62/rust-roof.md` section 9: values within 1e-9).
pub const PARITY: f64 = 1e-9;
/// A call the Python raised in.
pub const RAISE: &str = "raise";
/// How many mismatches to print.
pub const SHOWN: usize = 40;

pub fn num(v: &Value) -> f64 {
    v.as_str().expect("a float as its repr").parse().expect("a float")
}

pub fn vec3(v: &Value) -> Vec3 {
    Vec3::new(num(&v[0]), num(&v[1]), num(&v[2]))
}

pub fn bar(v: &Value) -> Bar {
    Bar {
        c: vec3(&v["c"]),
        axes: [vec3(&v["axes"][0]), vec3(&v["axes"][1]), vec3(&v["axes"][2])],
        size: [num(&v["size"][0]), num(&v["size"][1]), num(&v["size"][2])],
    }
}

pub fn shape(v: &Value) -> Shape {
    Shape {
        c: vec3(&v["c"]),
        ex: vec3(&v["ex"]),
        ey: vec3(&v["ey"]),
        size: [num(&v["size"][0]), num(&v["size"][1]), num(&v["size"][2])],
    }
}

pub fn raised(v: &Value) -> bool {
    v.as_str() == Some(RAISE)
}

/// Mismatches, counted and the first few kept.
#[derive(Default)]
pub struct Check {
    /// Values compared.
    pub compared: usize,
    /// What differed.
    pub failed: Vec<String>,
}

impl Check {
    pub fn fail(&mut self, at: &str, why: String) {
        self.failed.push(format!("{at}: {why}"));
    }

    pub fn num(&mut self, at: &str, want: &Value, got: f64) {
        self.compared += 1;
        let w = num(want);
        if !((w - got).abs() <= PARITY || (w.is_infinite() && w == got)) {
            self.fail(at, format!("python {w:?}, rust {got:?}"));
        }
    }

    pub fn vec(&mut self, at: &str, want: &Value, got: Vec3) {
        for (k, g) in got.to_array().into_iter().enumerate() {
            self.num(&format!("{at}[{k}]"), &want[k], g);
        }
    }

    pub fn flag(&mut self, at: &str, want: &Value, got: bool) {
        self.compared += 1;
        if want.as_bool() != Some(got) {
            self.fail(at, format!("python {want}, rust {got}"));
        }
    }

    pub fn shape(&mut self, at: &str, want: &Value, got: &Shape) {
        self.vec(&format!("{at}.c"), &want["c"], got.c);
        self.vec(&format!("{at}.ex"), &want["ex"], got.ex);
        self.vec(&format!("{at}.ey"), &want["ey"], got.ey);
        for k in 0..got.size.len() {
            self.num(&format!("{at}.size[{k}]"), &want["size"][k], got.size[k]);
        }
    }

    /// A raise, a none or a value against the Rust result.
    pub fn outcome<T>(&mut self, at: &str, want: &Value, got: Got<'_, T>, mut each: impl FnMut(&mut Self, &T)) {
        self.compared += 1;
        match (raised(want), want.is_null(), got) {
            (true, _, Got::Raised) | (false, true, Got::Nothing) => {}
            (false, false, Got::Value(v)) => each(self, v),
            (_, _, g) => self.fail(at, format!("python {}, rust {}", short(want), g.name())),
        }
    }

    pub fn shapes(&mut self, at: &str, want: &Value, got: &Result<Vec<Shape>>) {
        self.compared += 1;
        match (raised(want), got) {
            (true, Err(_)) => {}
            (false, Ok(list)) if want.as_array().map(Vec::len) == Some(list.len()) => {
                for (k, s) in list.iter().enumerate() {
                    self.shape(&format!("{at}[{k}]"), &want[k], s);
                }
            }
            _ => self.fail(
                at,
                format!("python {}, rust {:?}", short(want), got.as_ref().map(Vec::len)),
            ),
        }
    }
}

pub fn short(v: &Value) -> String {
    let text = v.to_string();
    text.chars().take(SHOWN * 2).collect()
}

/// A Rust result as the dump writes it: a raise, a none or a value.
pub enum Got<'a, T> {
    /// It raised.
    Raised,
    /// None.
    Nothing,
    /// A value.
    Value(&'a T),
}

impl<T> Got<'_, T> {
    pub fn name(&self) -> &'static str {
        match self {
            Self::Raised => RAISE,
            Self::Nothing => "none",
            Self::Value(_) => "a value",
        }
    }
}

/// An optional result.
pub fn got<T>(r: &Result<Option<T>>) -> Got<'_, T> {
    match r {
        Err(_) => Got::Raised,
        Ok(None) => Got::Nothing,
        Ok(Some(v)) => Got::Value(v),
    }
}

/// A result that is a value unless it raised.
pub fn got_value<T>(r: &Result<T>) -> Got<'_, T> {
    match r {
        Err(_) => Got::Raised,
        Ok(v) => Got::Value(v),
    }
}

pub fn turn_piece(t: &Value, axes: &Value) -> TurnPiece {
    TurnPiece {
        t: vec3(t),
        axes: [vec3(&axes[0]), vec3(&axes[1])],
    }
}

pub fn run_frame(v: &Value) -> RunFrame {
    RunFrame {
        o: vec3(&v["o"]),
        t: vec3(&v["t"]),
        up: vec3(&v["up"]),
        b: vec3(&v["b"]),
        length: num(&v["length"]),
    }
}

pub fn section(v: &Value) -> Section {
    Section {
        w: num(&v["w"]),
        h: num(&v["h"]),
    }
}

pub fn piece(v: &Value) -> Option<Piece> {
    (!v.is_null()).then(|| Piece {
        f: run_frame(&v["frame"]),
        lo: num(&v["lo"]),
        hi: num(&v["hi"]),
    })
}
