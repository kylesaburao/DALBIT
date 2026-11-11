//! The MT19937 generator as CPython 3.9's `Modules/_randommodule.c` runs it: `init_genrand`, `init_by_array` and
//! `genrand_uint32`, with the reference implementation's constants under their C names.

/// The state's length in words (C `N`).
const N: usize = 624;
/// The twist's middle offset (C `M`).
const M: usize = 397;
/// The twist matrix's constant vector a (C `MATRIX_A`).
const MATRIX_A: u32 = 0x9908_b0df;
/// The most significant bit of a word (C `UPPER_MASK`).
const UPPER_MASK: u32 = 0x8000_0000;
/// The least significant 31 bits of a word (C `LOWER_MASK`).
const LOWER_MASK: u32 = 0x7fff_ffff;
/// `init_by_array`'s first step seeds the state with this value through `init_genrand`.
const INIT_BY_ARRAY_SEED: u32 = 19_650_218;
/// `init_genrand`'s multiplier.
const GENRAND_MULT: u32 = 1_812_433_253;
/// `init_by_array`'s multiplier in its first loop.
const ARRAY_MULT_1: u32 = 1_664_525;
/// `init_by_array`'s multiplier in its second loop.
const ARRAY_MULT_2: u32 = 1_566_083_941;
/// The shift both initialisers mix the previous word with.
const INIT_SHIFT: u32 = 30;
/// Tempering: the shifts and masks `genrand_uint32` applies to each output word.
const TEMPER_SHIFT_U: u32 = 11;
const TEMPER_SHIFT_S: u32 = 7;
const TEMPER_MASK_B: u32 = 0x9d2c_5680;
const TEMPER_SHIFT_T: u32 = 15;
const TEMPER_MASK_C: u32 = 0xefc6_0000;
const TEMPER_SHIFT_L: u32 = 18;

/// One MT19937 state: 624 words and the index of the next word to temper.
#[derive(Clone, Debug)]
pub(crate) struct Mt19937 {
    state: [u32; N],
    index: usize,
}

impl Mt19937 {
    /// The state `init_by_array(key)` leaves. An empty key is read as `[0]`, as CPython never passes one.
    pub(crate) fn from_key(key: &[u32]) -> Self {
        let zero_key = [0u32];
        let key = if key.is_empty() { &zero_key[..] } else { key };
        let mut mt = Self::from_genrand(INIT_BY_ARRAY_SEED);
        let s = &mut mt.state;
        let mut i = 1usize;
        let mut j = 0usize;
        for _ in 0..N.max(key.len()) {
            let prev = s[i - 1] ^ (s[i - 1] >> INIT_SHIFT);
            // `j` is below the key's length, which CPython also holds as a 32-bit count; the cast keeps its low bits
            // as C's `(uint32_t)j` does.
            s[i] = (s[i] ^ prev.wrapping_mul(ARRAY_MULT_1))
                .wrapping_add(key[j])
                .wrapping_add(j as u32);
            i += 1;
            j += 1;
            if i >= N {
                s[0] = s[N - 1];
                i = 1;
            }
            if j >= key.len() {
                j = 0;
            }
        }
        for _ in 0..N - 1 {
            let prev = s[i - 1] ^ (s[i - 1] >> INIT_SHIFT);
            // `i` is below N, so the cast is exact.
            s[i] = (s[i] ^ prev.wrapping_mul(ARRAY_MULT_2)).wrapping_sub(i as u32);
            i += 1;
            if i >= N {
                s[0] = s[N - 1];
                i = 1;
            }
        }
        s[0] = UPPER_MASK;
        mt
    }

    /// The state `init_genrand(seed)` leaves; its first draw twists the whole state.
    fn from_genrand(seed: u32) -> Self {
        let mut state = [0u32; N];
        state[0] = seed;
        for i in 1..N {
            let prev = state[i - 1] ^ (state[i - 1] >> INIT_SHIFT);
            // `i` is below N, so the cast is exact.
            state[i] = GENRAND_MULT.wrapping_mul(prev).wrapping_add(i as u32);
        }
        Self { state, index: N }
    }

    /// The next tempered 32-bit word (`genrand_uint32`).
    pub(crate) fn next_u32(&mut self) -> u32 {
        if self.index >= N {
            self.twist();
        }
        let mut y = self.state[self.index];
        self.index += 1;
        y ^= y >> TEMPER_SHIFT_U;
        y ^= (y << TEMPER_SHIFT_S) & TEMPER_MASK_B;
        y ^= (y << TEMPER_SHIFT_T) & TEMPER_MASK_C;
        y ^= y >> TEMPER_SHIFT_L;
        y
    }

    /// Regenerates all N words, as `genrand_uint32` does when the index runs off the end.
    fn twist(&mut self) {
        let s = &mut self.state;
        for kk in 0..N {
            let y = (s[kk] & UPPER_MASK) | (s[(kk + 1) % N] & LOWER_MASK);
            let mag = if y & 1 == 0 { 0 } else { MATRIX_A };
            s[kk] = s[(kk + M) % N] ^ (y >> 1) ^ mag;
        }
        self.index = 0;
    }
}
