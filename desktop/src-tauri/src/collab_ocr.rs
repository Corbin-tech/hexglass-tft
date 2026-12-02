//! Opt-in pure-pixel screen-region helper for Set 19's randomized Collab trait
//! champion list. Zero process-memory reads; only active when user opts into OCR
//! and explicitly triggers `Alt+Shift+C`.

use crate::augment_ocr::{match_ocr_text_to_catalog, ScreenRect};

/// Computes the screen-space crop region covering the left-hand TFT trait panel
/// tooltip where Set 19's active Collab champions are listed.
pub fn compute_collab_panel_rect(screen_w: u32, screen_h: u32) -> ScreenRect {
    let w = screen_w as f32;
    let h = screen_h as f32;
    ScreenRect {
        x: (w * 0.015).round() as u32,
        y: (h * 0.220).round() as u32,
        width: (w * 0.210).round() as u32,
        height: (h * 0.360).round() as u32,
    }
}

/// Fuzzy-matches OCR text lines read from a Collab trait tooltip against the
/// active Set 19 champion catalog, returning deduplicated canonical unit IDs.
pub fn match_collab_champions(
    ocr_lines: &[&str],
    catalog: &[(&str, &str)],
) -> Vec<String> {
    let mut matched = Vec::new();
    for &line in ocr_lines {
        if let Some(cand) = match_ocr_text_to_catalog(line, catalog) {
            if cand.confidence >= 0.70 && !matched.contains(&cand.api_name) {
                matched.push(cand.api_name);
            }
        }
    }
    matched
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn computes_valid_collab_tooltip_rect() {
        let rect = compute_collab_panel_rect(1920, 1080);
        assert!(rect.width > 200 && rect.height > 200);
        assert!(rect.x < 100);
    }

    #[test]
    fn matches_noisy_collab_champion_names_deduplicated() {
        let catalog = [
            ("TFT19_Ahri", "Ahri"),
            ("TFT19_Neeko", "Neeko"),
            ("TFT19_Ezreal", "Ezreal"),
            ("TFT19_Vladimir", "Vladimir"),
        ];
        let lines = ["Ahr1", "Neeko", "Ezrea1", "Neeko"];
        let ids = match_collab_champions(&lines, &catalog);
        assert_eq!(ids, vec!["TFT19_Ahri", "TFT19_Neeko", "TFT19_Ezreal"]);
    }
}
