//! Python's `round(x, ndigits)` on a float (CPython's `double_round`): the double's exact decimal value rounded half to
//! even at `ndigits` decimals (`_Py_dg_dtoa` mode 3), then read back as the nearest double (`_Py_dg_strtod`). So
//! `round(2.675, 2)` is 2.67 (2.675's double lies under the tie) and `round(0.125, 2)` is 0.12 (an exact tie goes to
//! even), where a scale-and-round would give 2.68 and 0.13.

/// CPython's `NDIGITS_MAX` (`floatobject.c`): past this many decimals every double is already exact, and `round`
/// returns it unchanged.
const NDIGITS_MAX: i32 = 323;
/// CPython's `NDIGITS_MIN`: before this many places left of the point every double rounds to a signed zero.
const NDIGITS_MIN: i32 = -308;
/// Decimals that hold any finite double's exact value (2^-1074, the least subnormal, has 1074).
const EXACT_DECIMALS: usize = 1074;
/// The decimal radix.
const RADIX: u8 = 10;
/// The digit a tie starts with.
const HALF_DIGIT: u8 = 5;

/// `round(x, nd)` as Python computes it for a float `x` (module doc). A non-finite `x` is returned as it is.
#[must_use]
pub fn pyround(x: f64, nd: i32) -> f64 {
    if !x.is_finite() || nd > NDIGITS_MAX {
        return x;
    }
    if nd < NDIGITS_MIN {
        return 0.0 * x;
    }
    let exact = format!("{:.*}", EXACT_DECIMALS, x.abs());
    let (whole, frac) = exact.split_once('.').unwrap_or((exact.as_str(), ""));
    let digits: Vec<u8> = whole.bytes().chain(frac.bytes()).map(|b| b - b'0').collect();
    let point = i64::try_from(whole.len()).unwrap_or(i64::MAX);
    // the digits kept: those before decimal place `nd` (a negative nd keeps fewer than the whole part)
    let keep = usize::try_from(point.saturating_add(i64::from(nd)).max(0)).unwrap_or(0);
    let (kept, rest) = digits.split_at(keep.min(digits.len()));
    let mut kept = kept.to_vec();
    if let Some((&first, tail)) = rest.split_first() {
        let past_half = tail.iter().any(|&d| d != 0);
        let odd = kept.last().is_some_and(|&d| d % 2 == 1);
        if first > HALF_DIGIT || (first == HALF_DIGIT && (past_half || odd)) {
            increment(&mut kept);
        }
    }
    let mantissa: String = if kept.is_empty() {
        "0".to_owned()
    } else {
        kept.iter().map(|&d| char::from(b'0' + d)).collect()
    };
    let value: f64 = format!("{mantissa}e{}", -nd).parse().unwrap_or(0.0);
    if x.is_sign_negative() { -value } else { value }
}

/// Adds one in the last place of a decimal digit string, carrying (a carry past the first digit prepends a 1).
fn increment(digits: &mut Vec<u8>) {
    for d in digits.iter_mut().rev() {
        if *d + 1 < RADIX {
            *d += 1;
            return;
        }
        *d = 0;
    }
    digits.insert(0, 1);
}

#[cfg(test)]
mod tests {
    use super::*;

    /// (x, nd, Python's `round(x, nd)`), from `python3 -I -c 'print(repr(round(x, nd)))'` on CPython 3.9.
    const CASES: [(f64, i32, f64); 23] = [
        (0.0005, 3, 0.001),
        (0.0015, 3, 0.002),
        (2.675, 2, 2.67),
        (2.675, 3, 2.675),
        (-0.0005, 3, -0.001),
        (-0.0015, 3, -0.002),
        (0.0625, 3, 0.062),
        (0.1875, 3, 0.188),
        (-0.0625, 3, -0.062),
        (0.5, 0, 0.0),
        (1.5, 0, 2.0),
        (123_456.789_51, 3, 123_456.79),
        (-0.125, 2, -0.12),
        (-2.5, 0, -2.0),
        (0.125, 2, 0.12),
        (0.375, 2, 0.38),
        (-0.0004, 3, -0.0),
        (1234.5, -1, 1230.0),
        (1250.0, -2, 1200.0),
        (1350.0, -2, 1400.0),
        (2.5, 0, 2.0),
        (3.5, 0, 4.0),
        (-1.0005, 3, -1.0),
    ];

    #[test]
    fn matches_python_on_its_ties_and_near_ties() {
        for (x, nd, want) in CASES {
            let got = pyround(x, nd);
            assert_eq!(
                got.to_bits(),
                want.to_bits(),
                "round({x:?}, {nd}) gave {got:?}, Python {want:?}"
            );
        }
    }

    #[test]
    fn a_carry_past_the_first_digit_and_the_unchanged_cases() {
        assert_eq!(pyround(9.9996, 3), 10.0);
        assert_eq!(pyround(99.5, 0), 100.0);
        assert_eq!(pyround(0.4, -1), 0.0);
        assert!(pyround(f64::NAN, 3).is_nan());
        assert_eq!(pyround(f64::INFINITY, 3), f64::INFINITY);
        assert_eq!(pyround(1.0e-5, NDIGITS_MAX + 1), 1.0e-5);
        assert_eq!(pyround(-7.0, NDIGITS_MIN - 1).to_bits(), (-0.0f64).to_bits());
    }

    #[test]
    fn keeps_a_negative_zero_and_non_finite_values() {
        assert!(pyround(-0.0001, 3).is_sign_negative());
        assert_eq!(pyround(-0.0001, 3), 0.0);
        assert_eq!(pyround(1e300, 3), 1e300);
        assert!(pyround(f64::NAN, 3).is_nan());
        assert_eq!(pyround(f64::INFINITY, 3), f64::INFINITY);
    }
}
