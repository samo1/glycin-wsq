//! Writes synthetic WSQ test files for scripts/check-glycin.py: `valid/` with `<name>.raw`
//! reference pixels, and `invalid/` with broken or hostile files. See README, step 8.
//!
//! Usage: cargo run --release --example make_test_files -- OUT_DIR

use std::fs;
use std::path::Path;

use wsq_codec::{EncodeOptions, decode, encode};

fn pattern(width: usize, height: usize) -> Vec<u8> {
    (0..height)
        .flat_map(|y| {
            (0..width).map(move |x| {
                let ridges = ((x as f64 * 0.31 + y as f64 * 0.17).sin() * 70.0) as i32;
                (120 + ridges + (x * 50 / width) as i32).clamp(0, 255) as u8
            })
        })
        .collect()
}

fn encode_image(width: usize, height: usize, pixels: &[u8], ppi: Option<u32>) -> Vec<u8> {
    let options = EncodeOptions::default().with_bitrate(0.75).with_ppi(ppi);
    encode(pixels, width, height, &options).unwrap()
}

fn write_valid(dir: &Path, name: &str, wsq: &[u8]) {
    fs::write(dir.join(format!("{name}.wsq")), wsq).unwrap();
    fs::write(dir.join(format!("{name}.wsq.raw")), decode(wsq).unwrap().pixels).unwrap();
}

/// Overwrites the height and width in the SOF segment (FFA2: length, black, white, height, width).
fn patch_dimensions(wsq: &[u8], width: u16, height: u16) -> Vec<u8> {
    let sof = wsq.windows(2).position(|w| w == [0xFF, 0xA2]).unwrap();
    let mut out = wsq.to_vec();
    out[sof + 6..sof + 8].copy_from_slice(&height.to_be_bytes());
    out[sof + 8..sof + 10].copy_from_slice(&width.to_be_bytes());
    out
}

fn main() {
    let out = std::env::args().nth(1).expect("usage: make_test_files OUT_DIR");
    let valid = Path::new(&out).join("valid");
    let invalid = Path::new(&out).join("invalid");
    fs::create_dir_all(&valid).unwrap();
    fs::create_dir_all(&invalid).unwrap();

    let small = encode_image(416, 389, &pattern(416, 389), Some(500));
    write_valid(&valid, "small-500ppi", &small);
    write_valid(&valid, "no-ppi", &encode_image(300, 200, &pattern(300, 200), None));
    write_valid(&valid, "wide-1000ppi", &encode_image(1600, 300, &pattern(1600, 300), Some(1000)));
    write_valid(&valid, "large", &encode_image(2500, 2500, &pattern(2500, 2500), Some(500)));
    // Exactly the loader's 100 million pixel limit; a flat image keeps the file small.
    let max = encode_image(10_000, 10_000, &vec![200; 100_000_000], Some(500));
    write_valid(&valid, "max-pixels", &max);
    fs::write(valid.join("no-extension"), &small).unwrap();
    fs::write(valid.join("no-extension.raw"), decode(&small).unwrap().pixels).unwrap();

    fs::write(invalid.join("truncated-header.wsq"), &small[..40]).unwrap();
    fs::write(invalid.join("truncated-half.wsq"), &small[..small.len() / 2]).unwrap();
    fs::write(invalid.join("truncated-end.wsq"), &small[..small.len() - 8]).unwrap();
    let mut corrupt = small.clone();
    let mut seed = 0x2545F4914F6CDD1Du64;
    for _ in 0..40 {
        seed ^= seed << 13;
        seed ^= seed >> 7;
        seed ^= seed << 17;
        let i = 200 + (seed as usize) % (corrupt.len() - 200);
        corrupt[i] = (seed >> 32) as u8;
    }
    fs::write(invalid.join("corrupt.wsq"), corrupt).unwrap();
    fs::write(invalid.join("huge-dims.wsq"), patch_dimensions(&small, 65535, 65535)).unwrap();
    fs::write(invalid.join("over-limit.wsq"), patch_dimensions(&max, 10_001, 10_000)).unwrap();
    fs::write(invalid.join("zero-width.wsq"), patch_dimensions(&small, 0, 389)).unwrap();
    fs::write(invalid.join("empty.wsq"), b"").unwrap();
    fs::write(invalid.join("soi-only.wsq"), [0xFF, 0xA0]).unwrap();
    fs::write(invalid.join("text.wsq"), b"not a fingerprint\n").unwrap();
    fs::write(invalid.join("random.wsq"), (0..4096u32).map(|i| (i.wrapping_mul(2654435761) >> 13) as u8).collect::<Vec<_>>()).unwrap();

    println!("wrote test files to {out}");
}
