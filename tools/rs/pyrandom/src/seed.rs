//! The `init_by_array` keys of CPython 3.9's seeds (`Lib/random.py`'s `seed` and `_randommodule.c`'s `random_seed`):
//! an int's key is the 32-bit words of `abs(seed)`, least significant first, as many as its bit length needs and at
//! least one; a str's key is the int that version-2 seeding makes of it.

use sha2::{Digest, Sha512};

/// The bytes in one generator word.
const WORD_BYTES: usize = 4;

/// `random_seed`'s key for an int: the words of `abs(seed)` (seed 0 gives `[0]`).
pub(crate) fn key_from_int(seed: i128) -> Vec<u32> {
    key_from_le_bytes(&seed.unsigned_abs().to_le_bytes())
}

/// The key of `seed(s)` for a str with version 2, 3.9's default: the int
/// `int.from_bytes(s.encode() + sha512(s.encode()).digest(), 'big')`. Rust's str is UTF-8, as `encode()` is.
pub(crate) fn key_from_str(seed: &str) -> Vec<u32> {
    let text = seed.as_bytes();
    let digest = Sha512::digest(text);
    // The big-endian bytes text + digest, reversed into the int's little-endian bytes.
    let le: Vec<u8> = text.iter().chain(digest.iter()).rev().copied().collect();
    key_from_le_bytes(&le)
}

/// The key of the non-negative int whose little-endian bytes are `le`: its 32-bit words, least significant first,
/// without the zero words above its highest set bit, and at least one word (`random_seed`'s `keyused`).
fn key_from_le_bytes(le: &[u8]) -> Vec<u32> {
    let mut key: Vec<u32> = le
        .chunks(WORD_BYTES)
        .map(|chunk| {
            let mut word = [0u8; WORD_BYTES];
            word[..chunk.len()].copy_from_slice(chunk);
            u32::from_le_bytes(word)
        })
        .collect();
    while key.len() > 1 && key.last() == Some(&0) {
        key.pop();
    }
    if key.is_empty() {
        key.push(0);
    }
    key
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn int_key_words() {
        assert_eq!(key_from_int(0), vec![0]);
        assert_eq!(key_from_int(-5), vec![5]);
        assert_eq!(key_from_int(1 << 32), vec![0, 1]);
        assert_eq!(key_from_int(i128::MIN), vec![0, 0, 0, 1 << 31]);
    }

    #[test]
    fn le_bytes_trim_and_pad() {
        assert_eq!(key_from_le_bytes(&[]), vec![0]);
        assert_eq!(key_from_le_bytes(&[0, 0, 0, 0, 0, 0]), vec![0]);
        assert_eq!(key_from_le_bytes(&[1, 2, 3, 4, 5]), vec![0x0403_0201, 5]);
        assert_eq!(key_from_le_bytes(&[1, 0, 0, 0, 0, 0, 0, 0, 0]), vec![1]);
    }

    #[test]
    fn str_key_is_text_over_digest() {
        // "ab" + its 64-byte digest is 66 bytes: 17 words, the top one holding "ab" big-endian ("a" above "b").
        let key = key_from_str("ab");
        assert_eq!(key.len(), 17);
        assert_eq!(key.last(), Some(&u32::from_be_bytes([0, 0, b'a', b'b'])));
    }
}
