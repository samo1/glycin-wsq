// Decoder checks for wsq-codec, independent of glycin. See README, step 2 and step 8.
use std::path::{Path, PathBuf};

use wsq_codec::{DecodeError, DecodeOptions, EncodeOptions, decode, decode_with, encode, read_info};

fn synthetic(width: usize, height: usize) -> Vec<u8> {
    (0..height)
        .flat_map(|y| {
            (0..width).map(move |x| {
                let ridges = ((x as f64 * 0.35 + y as f64 * 0.2).sin() * 60.0) as i32;
                (128 + ridges + (y * 40 / height) as i32).clamp(0, 255) as u8
            })
        })
        .collect()
}

fn psnr(a: &[u8], b: &[u8]) -> f64 {
    let mse = a.iter().zip(b).map(|(&x, &y)| (x as f64 - y as f64).powi(2)).sum::<f64>() / a.len() as f64;
    10.0 * (255.0f64.powi(2) / mse).log10()
}

fn wsq_sample(width: usize, height: usize) -> (Vec<u8>, Vec<u8>) {
    let pixels = synthetic(width, height);
    let options = EncodeOptions::default().with_bitrate(2.25).with_ppi(Some(500));
    (pixels.clone(), encode(&pixels, width, height, &options).unwrap())
}

#[test]
fn roundtrip_synthetic() {
    let (pixels, wsq) = wsq_sample(416, 389);
    assert_eq!(&wsq[..2], &[0xFF, 0xA0], "start-of-image marker");

    let info = read_info(&wsq).unwrap();
    assert_eq!((info.width, info.height, info.ppi), (416, 389, Some(500)));

    let img = decode(&wsq).unwrap();
    assert_eq!((img.width, img.height, img.ppi), (416, 389, Some(500)));
    assert_eq!(img.pixels.len(), 416 * 389);
    let quality = psnr(&pixels, &img.pixels);
    assert!(quality > 30.0, "PSNR {quality:.1} dB");
}

#[test]
fn rejects_non_wsq() {
    assert!(matches!(decode(b"\x89PNG\r\n\x1a\n"), Err(DecodeError::NotWsq)));
    assert!(decode(&[]).is_err());
}

#[test]
fn rejects_truncated() {
    let (_, wsq) = wsq_sample(200, 200);
    for len in [2, 10, wsq.len() / 4, wsq.len() / 2, wsq.len() - 1] {
        assert!(decode(&wsq[..len]).is_err(), "truncated to {len} bytes");
    }
}

#[test]
fn rejects_above_pixel_limit() {
    let (_, wsq) = wsq_sample(200, 200);
    let options = DecodeOptions::default().with_max_pixels(Some(199 * 200));
    assert!(matches!(decode_with(&wsq, &options), Err(DecodeError::TooLarge { .. })));
}

/// Decodes every `*.wsq` in `WSQ_SAMPLES_DIR`. If `WSQ_REFERENCE_DIR` is set, compares the pixels
/// with `<name>.wsq.raw` there (raw 8-bit output of a reference decoder, see
/// `scripts/jnbis-reference.sh`). Does nothing when `WSQ_SAMPLES_DIR` is unset, so real
/// fingerprints never have to be part of the repository.
#[test]
fn sample_corpus() {
    let Some(dir) = std::env::var_os("WSQ_SAMPLES_DIR") else {
        eprintln!("WSQ_SAMPLES_DIR not set, skipping");
        return;
    };
    let reference_dir = std::env::var_os("WSQ_REFERENCE_DIR").map(PathBuf::from);

    let mut files: Vec<PathBuf> = std::fs::read_dir(&dir)
        .unwrap()
        .map(|e| e.unwrap().path())
        .filter(|p| p.extension().is_some_and(|e| e.eq_ignore_ascii_case("wsq")))
        .collect();
    files.sort();
    assert!(!files.is_empty(), "no .wsq files in {}", Path::new(&dir).display());

    let (mut compared, mut failures) = (0, Vec::new());
    for path in &files {
        let name = path.file_name().unwrap().to_string_lossy();
        let img = match decode(&std::fs::read(path).unwrap()) {
            Ok(img) => img,
            Err(e) => {
                failures.push(format!("{name}: {e}"));
                continue;
            }
        };
        eprintln!("{name}: {}x{} ppi={:?} software={}", img.width, img.height, img.ppi, img.software);

        if let Some(reference) = reference_dir.as_ref().map(|d| d.join(format!("{name}.raw")))
            && reference.exists()
        {
            compared += 1;
            if std::fs::read(&reference).unwrap() != img.pixels {
                failures.push(format!("{name}: pixels differ from {}", reference.display()));
            }
        }
    }
    eprintln!("{} files decoded, {compared} compared with reference", files.len());
    assert!(failures.is_empty(), "{failures:#?}");
}
