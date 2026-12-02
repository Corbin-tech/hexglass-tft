//! macOS-native overlay helpers: keybinding labels, default LCU lockfile path,
//! Spaces/fullscreen guidance, and Privacy permission checklist.
//! Zero process-memory or hook APIs; fully Riot TOS compliant.

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PlatformShortcut {
    pub action: &'static str,
    pub macos_keys: &'static str,
    pub windows_keys: &'static str,
}

/// Canonical macOS League/TFT Client lockfile path (official LCU local file).
pub const MACOS_DEFAULT_LOCKFILE_PATH: &str =
    "/Applications/League of Legends.app/Contents/LoL/lockfile";

/// Returns the active OS identifier ("macos", "windows", or "linux").
pub fn current_os() -> &'static str {
    if cfg!(target_os = "macos") {
        "macos"
    } else if cfg!(target_os = "windows") {
        "windows"
    } else {
        "linux"
    }
}

/// Returns the user-facing modifier label for the current OS.
pub fn primary_overlay_modifier() -> &'static str {
    if cfg!(target_os = "macos") {
        "Option"
    } else {
        "Alt"
    }
}

/// Returns the full cross-platform shortcut mapping table.
pub fn overlay_shortcuts() -> Vec<PlatformShortcut> {
    vec![
        PlatformShortcut {
            action: "Omnibox Quick Search",
            macos_keys: "Cmd+K",
            windows_keys: "Ctrl+K",
        },
        PlatformShortcut {
            action: "Toggle Overlay Visibility",
            macos_keys: "Option+T",
            windows_keys: "Alt+T",
        },
        PlatformShortcut {
            action: "Toggle Click-Through Lock",
            macos_keys: "Option+X",
            windows_keys: "Alt+X",
        },
        PlatformShortcut {
            action: "Open 1.5s Augment Logger",
            macos_keys: "Option+A",
            windows_keys: "Alt+A",
        },
        PlatformShortcut {
            action: "Toggle In-Overlay Explorer Drawer",
            macos_keys: "Option+E",
            windows_keys: "Alt+E",
        },
        PlatformShortcut {
            action: "Opt-In Pixel Augment OCR",
            macos_keys: "Option+Shift+A",
            windows_keys: "Alt+Shift+A",
        },
        PlatformShortcut {
            action: "Opt-In Pixel Collab OCR",
            macos_keys: "Option+Shift+C",
            windows_keys: "Alt+Shift+C",
        },
    ]
}

/// Returns the required macOS System Settings permissions for Hexglass.
/// Screen Recording is only needed if the user opts in to pixel OCR.
pub fn required_macos_permissions(ocr_opt_in: bool) -> Vec<&'static str> {
    if ocr_opt_in {
        vec![
            "Accessibility (Global Option+T/X/A/E hotkeys)",
            "Screen Recording (Opt-in user-triggered pixel OCR only)",
        ]
    } else {
        vec!["Accessibility (Global Option+T/X/A/E hotkeys)"]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shortcuts_cover_all_seven_bindings() {
        let sc = overlay_shortcuts();
        assert_eq!(sc.len(), 7);
        assert_eq!(sc[0].macos_keys, "Cmd+K");
        assert!(sc.iter().any(|s| s.macos_keys == "Option+E"));
    }

    #[test]
    fn screen_recording_only_required_when_ocr_enabled() {
        assert_eq!(required_macos_permissions(false).len(), 1);
        assert_eq!(required_macos_permissions(true).len(), 2);
    }

    #[test]
    fn macos_lockfile_path_points_to_official_lol_bundle() {
        assert!(MACOS_DEFAULT_LOCKFILE_PATH.ends_with("/Contents/LoL/lockfile"));
    }
}
