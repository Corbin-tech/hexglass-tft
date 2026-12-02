//! Optional, user-triggered screen-region augment OCR (pure pixels only).
//! Disabled by default; never runs continuous background capture and never
//! reads or hooks Riot/League/TFT process memory.

use std::sync::atomic::{AtomicBool, Ordering};

static OCR_OPT_IN_ENABLED: AtomicBool = AtomicBool::new(false);

pub fn is_enabled() -> bool {
    OCR_OPT_IN_ENABLED.load(Ordering::Relaxed)
}

pub fn set_enabled(enabled: bool) {
    OCR_OPT_IN_ENABLED.store(enabled, Ordering::Relaxed);
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ScreenRect {
    pub x: u32,
    pub y: u32,
    pub width: u32,
    pub height: u32,
}

#[derive(Debug, Clone, PartialEq)]
pub struct OcrAugmentCandidate {
    pub api_name: String,
    pub display_name: String,
    pub confidence: f32,
}

/// Computes the 3 normalized TFT augment title bounding boxes for any 16:9 or
/// ultrawide display resolution (pure screen-space geometry).
pub fn compute_augment_title_rects(screen_w: u32, screen_h: u32) -> [ScreenRect; 3] {
    let w = screen_w as f32;
    let h = screen_h as f32;
    // Standard TFT augment cards sit centered horizontally around y = 39%..44%
    let box_w = (w * 0.145).round() as u32;
    let box_h = (h * 0.048).round() as u32;
    let y = (h * 0.392).round() as u32;
    let xs = [
        (w * 0.195).round() as u32,
        (w * 0.4275).round() as u32,
        (w * 0.660).round() as u32,
    ];
    [
        ScreenRect {
            x: xs[0],
            y,
            width: box_w,
            height: box_h,
        },
        ScreenRect {
            x: xs[1],
            y,
            width: box_w,
            height: box_h,
        },
        ScreenRect {
            x: xs[2],
            y,
            width: box_w,
            height: box_h,
        },
    ]
}

/// Preprocesses an RGBA pixel crop into a high-contrast binary luma mask
/// (255 = bright title text pixel, 0 = dark card background).
pub fn binarize_rgba_crop(rgba: &[u8], threshold: u8) -> Vec<u8> {
    rgba.chunks_exact(4)
        .map(|px| {
            let luma =
                ((px[0] as u32 * 299 + px[1] as u32 * 587 + px[2] as u32 * 114) / 1000) as u8;
            if luma >= threshold {
                255
            } else {
                0
            }
        })
        .collect()
}

/// Normalizes noisy OCR output (e.g. "Pandora s ltems" -> "pandorasitems")
/// and finds the closest canonical augment from the CommunityDragon catalog.
pub fn match_ocr_text_to_catalog(
    raw_ocr: &str,
    catalog: &[(&str, &str)],
) -> Option<OcrAugmentCandidate> {
    let normalized_query = normalize_ocr_string(raw_ocr);
    if normalized_query.is_empty() {
        return None;
    }

    let mut best: Option<OcrAugmentCandidate> = None;
    for &(api_name, display_name) in catalog {
        let target = normalize_ocr_string(display_name);
        if target.is_empty() {
            continue;
        }
        let dist = levenshtein(&normalized_query, &target);
        let max_len = normalized_query.len().max(target.len()) as f32;
        let confidence = (1.0 - (dist as f32 / max_len)).clamp(0.0, 1.0);
        if confidence >= 0.55 {
            let replace = match &best {
                None => true,
                Some(prev) => confidence > prev.confidence,
            };
            if replace {
                best = Some(OcrAugmentCandidate {
                    api_name: api_name.to_string(),
                    display_name: display_name.to_string(),
                    confidence,
                });
            }
        }
    }
    best
}

fn normalize_ocr_string(s: &str) -> String {
    s.chars()
        .filter(|c| c.is_ascii_alphanumeric())
        .map(|c| match c.to_ascii_lowercase() {
            '1' | 'l' => 'i',
            '0' => 'o',
            '5' => 's',
            other => other,
        })
        .collect()
}

fn levenshtein(a: &str, b: &str) -> usize {
    let a_bytes = a.as_bytes();
    let b_bytes = b.as_bytes();
    let mut prev: Vec<usize> = (0..=b_bytes.len()).collect();
    let mut curr = vec![0; b_bytes.len() + 1];

    for (i, &ca) in a_bytes.iter().enumerate() {
        curr[0] = i + 1;
        for (j, &cb) in b_bytes.iter().enumerate() {
            let cost = usize::from(ca != cb);
            curr[j + 1] = (prev[j + 1] + 1)
                .min(curr[j] + 1)
                .min(prev[j] + cost);
        }
        std::mem::swap(&mut prev, &mut curr);
    }
    prev[b_bytes.len()]
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ocr_disabled_by_default() {
        assert!(!is_enabled());
    }

    #[test]
    fn computes_three_scaled_augment_rects() {
        let rects = compute_augment_title_rects(1920, 1080);
        assert_eq!(rects.len(), 3);
        assert!(rects[0].x < rects[1].x && rects[1].x < rects[2].x);
        assert_eq!(rects[0].y, rects[1].y);
        assert_eq!(rects[1].width, rects[2].width);
    }

    #[test]
    fn binarizes_rgba_crop_cleanly() {
        // 2 pixels: bright text (240,240,240,255) and dark bg (12,14,18,255)
        let crop = [240u8, 240, 240, 255, 12, 14, 18, 255];
        let mask = binarize_rgba_crop(&crop, 160);
        assert_eq!(mask, vec![255, 0]);
    }

    #[test]
    fn fuzzy_matches_noisy_ocr_strings() {
        let catalog = [
            ("tft19_augment_pandorasitems", "Pandora's Items"),
            ("tft19_augment_cyberneticuplinkiii", "Cybernetic Uplink III"),
            ("tft19_augment_healingorbsii", "Healing Orbs II"),
        ];

        let m1 = match_ocr_text_to_catalog("Pandora s ltems", &catalog).unwrap();
        assert_eq!(m1.api_name, "tft19_augment_pandorasitems");
        assert!(m1.confidence >= 0.85);

        let m2 = match_ocr_text_to_catalog("Cybernet1c Uplink lll", &catalog).unwrap();
        assert_eq!(m2.api_name, "tft19_augment_cyberneticuplinkiii");

        let m3 = match_ocr_text_to_catalog("Hea1ing Orbs II", &catalog).unwrap();
        assert_eq!(m3.api_name, "tft19_augment_healingorbsii");
    }

    #[test]
    fn fixture_png_crops_exist_and_have_valid_png_signature() {
        let png_sig = [0x89u8, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
        for name in ["slot_1.png", "slot_2.png", "slot_3.png"] {
            let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("tests/fixtures")
                .join(name);
            let bytes = std::fs::read(&path).expect("fixture PNG crop missing");
            assert!(bytes.starts_with(&png_sig));
        }
    }
}
