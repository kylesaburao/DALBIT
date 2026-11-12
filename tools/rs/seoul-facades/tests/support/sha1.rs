//! SHA-1 (FIPS 180-4), for naming the spec file by its sha1 as the plan and the harness do. Test support only.

/// The initial hash value.
const H0: [u32; 5] = [0x6745_2301, 0xEFCD_AB89, 0x98BA_DCFE, 0x1032_5476, 0xC3D2_E1F0];
/// The round constants, one per 20 rounds.
const K: [u32; 4] = [0x5A82_7999, 0x6ED9_EBA1, 0x8F1B_BCDC, 0xCA62_C1D6];
/// Bytes per block.
const BLOCK: usize = 64;
/// Bytes of the trailing bit length.
const LENGTH_BYTES: usize = 8;
/// Words in the message schedule.
const ROUNDS: usize = 80;
/// Rounds per round constant.
const ROUNDS_PER_K: usize = 20;
/// The padding's first byte.
const PAD: u8 = 0x80;

/// The sha1 of `bytes` as lower-case hex.
pub fn sha1_hex(bytes: &[u8]) -> String {
    let mut message = bytes.to_vec();
    let bits = (bytes.len() as u64).wrapping_mul(8);
    message.push(PAD);
    while message.len() % BLOCK != BLOCK - LENGTH_BYTES {
        message.push(0);
    }
    message.extend_from_slice(&bits.to_be_bytes());
    let mut h = H0;
    for block in message.chunks(BLOCK) {
        let mut w = [0u32; ROUNDS];
        for (i, word) in block.chunks(4).enumerate() {
            w[i] = u32::from_be_bytes([word[0], word[1], word[2], word[3]]);
        }
        for i in 16..ROUNDS {
            w[i] = (w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16]).rotate_left(1);
        }
        let [mut a, mut b, mut c, mut d, mut e] = h;
        for (i, wi) in w.iter().enumerate() {
            let f = match i / ROUNDS_PER_K {
                0 => (b & c) | (!b & d),
                2 => (b & c) | (b & d) | (c & d),
                _ => b ^ c ^ d,
            };
            let t = a
                .rotate_left(5)
                .wrapping_add(f)
                .wrapping_add(e)
                .wrapping_add(K[i / ROUNDS_PER_K])
                .wrapping_add(*wi);
            e = d;
            d = c;
            c = b.rotate_left(30);
            b = a;
            a = t;
        }
        for (hi, v) in h.iter_mut().zip([a, b, c, d, e]) {
            *hi = hi.wrapping_add(v);
        }
    }
    h.iter().map(|v| format!("{v:08x}")).collect()
}

#[test]
fn sha1_matches_the_standard_vectors() {
    assert_eq!(sha1_hex(b"abc"), "a9993e364706816aba3e25717850c26c9cd0d89d");
    assert_eq!(sha1_hex(b""), "da39a3ee5e6b4b0d3255bfef95601890afd80709");
    assert_eq!(
        sha1_hex(b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
        "84983e441c3bd26ebaae4aa1f95129e5e54670f1"
    );
}
