//! Policy-safe Riot LCU lockfile parser and post-game phase tracker.
//! Zero process memory access; monitors only the official local lockfile and
//! EndOfGame transitions to trigger POST /api/reconcile/latest on the configured
//! local Hexglass API port.

use std::fmt;

#[derive(Clone, PartialEq, Eq)]
pub struct Lockfile {
    pub process_name: String,
    pub pid: u32,
    pub port: u16,
    pub auth_token: String,
    pub protocol: String,
}

/// UX-6(c): Redact auth_token in Debug output so diagnostic logs never leak it.
impl fmt::Debug for Lockfile {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Lockfile")
            .field("process_name", &self.process_name)
            .field("pid", &self.pid)
            .field("port", &self.port)
            .field("auth_token", &"[REDACTED]")
            .field("protocol", &self.protocol)
            .finish()
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GameflowPhase {
    None,
    Lobby,
    InProgress,
    WaitingForStats,
    PreEndOfGame,
    EndOfGame,
    Other,
}

impl GameflowPhase {
    pub fn from_lcu_str(raw: &str) -> Self {
        match raw.trim().trim_matches('"') {
            "None" => Self::None,
            "Lobby" => Self::Lobby,
            "InProgress" => Self::InProgress,
            "WaitingForStats" => Self::WaitingForStats,
            "PreEndOfGame" => Self::PreEndOfGame,
            "EndOfGame" => Self::EndOfGame,
            _ => Self::Other,
        }
    }

    pub fn is_post_game(self) -> bool {
        matches!(
            self,
            Self::WaitingForStats | Self::PreEndOfGame | Self::EndOfGame
        )
    }
}

pub fn parse_lockfile(contents: &str) -> Option<Lockfile> {
    let parts: Vec<&str> = contents.trim().split(':').collect();
    if parts.len() != 5 {
        return None;
    }
    let pid = parts[1].parse::<u32>().ok()?;
    let port = parts[2].parse::<u16>().ok()?;
    Some(Lockfile {
        process_name: parts[0].to_string(),
        pid,
        port,
        auth_token: parts[3].to_string(),
        protocol: parts[4].to_string(),
    })
}

/// Consecutive failed/missing LCU polls required before clearing `saw_in_progress`.
pub const UNKNOWN_POLL_RESET_THRESHOLD: u8 = 3;

#[derive(Debug, Default)]
pub struct PhaseTracker {
    saw_in_progress: bool,
    reconciled_current_match: bool,
    consecutive_unknown_polls: u8,
}

impl PhaseTracker {
    pub fn new() -> Self {
        Self::default()
    }

    /// UX-6(a): Observe a poll result where `None` means a transient LCU poll
    /// error or missing lockfile rather than a confirmed lobby reset.
    pub fn observe_poll(&mut self, poll: Option<GameflowPhase>) -> bool {
        match poll {
            Some(phase) => {
                self.consecutive_unknown_polls = 0;
                self.observe(phase)
            }
            None => {
                self.consecutive_unknown_polls = self.consecutive_unknown_polls.saturating_add(1);
                if self.consecutive_unknown_polls >= UNKNOWN_POLL_RESET_THRESHOLD {
                    self.saw_in_progress = false;
                    self.reconciled_current_match = false;
                }
                false
            }
        }
    }

    pub fn observe(&mut self, phase: GameflowPhase) -> bool {
        match phase {
            GameflowPhase::InProgress => {
                self.saw_in_progress = true;
                self.reconciled_current_match = false;
                false
            }
            p if p.is_post_game() => {
                if self.saw_in_progress && !self.reconciled_current_match {
                    self.reconciled_current_match = true;
                    true
                } else {
                    false
                }
            }
            GameflowPhase::Lobby | GameflowPhase::None => {
                self.saw_in_progress = false;
                self.reconciled_current_match = false;
                false
            }
            _ => false,
        }
    }
}

pub mod augment_ocr;
pub mod collab_ocr;
pub mod dev_key_store;
pub mod lcu_watcher;
pub mod macos_support;
pub use lcu_watcher::{api_origin, api_port};

use std::sync::atomic::{AtomicBool, Ordering};
use tauri::{AppHandle, Emitter, Manager};
use tauri_plugin_global_shortcut::{Code, GlobalShortcutExt, Modifiers, Shortcut, ShortcutState};

static CLICK_THROUGH: AtomicBool = AtomicBool::new(false);

/// UX-2(b): Single-owner shell command for overlay click-through state.
#[tauri::command]
fn set_click_through(app: AppHandle, enabled: bool) -> bool {
    CLICK_THROUGH.store(enabled, Ordering::Relaxed);
    if let Some(window) = app.get_webview_window("overlay") {
        let _ = window.set_ignore_cursor_events(enabled);
        let _ = window.emit("overlay:click_through", enabled);
    }
    CLICK_THROUGH.load(Ordering::Relaxed)
}

#[tauri::command]
fn set_ocr_opt_in(enabled: bool) -> bool {
    augment_ocr::set_enabled(enabled);
    augment_ocr::is_enabled()
}

/// UX-3: Report the active local Hexglass API port and origin to the webview.
#[tauri::command]
fn get_overlay_config() -> (u16, String, bool, bool) {
    let port = lcu_watcher::api_port();
    (
        port,
        lcu_watcher::api_origin(port),
        CLICK_THROUGH.load(Ordering::Relaxed),
        augment_ocr::is_enabled(),
    )
}

fn unix_now() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

/// Saves the Riot dev key in the OS keychain; returns when it was saved.
#[tauri::command]
fn save_dev_key(key: String) -> Result<u64, String> {
    dev_key_store::save(&key, unix_now()).map(|s| s.saved_at)
}

/// The saved key and when it was saved, if any.
#[tauri::command]
fn load_dev_key() -> Option<(String, u64, bool)> {
    dev_key_store::load().map(|s| {
        let expired = dev_key_store::probably_expired(s.saved_at, unix_now());
        (s.key, s.saved_at, expired)
    })
}

#[tauri::command]
fn clear_dev_key() -> Result<(), String> {
    dev_key_store::clear()
}

#[tauri::command]
fn get_platform_info() -> (String, String, String) {
    (
        macos_support::current_os().to_string(),
        macos_support::primary_overlay_modifier().to_string(),
        macos_support::MACOS_DEFAULT_LOCKFILE_PATH.to_string(),
    )
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .plugin(tauri_plugin_opener::init())
        .invoke_handler(tauri::generate_handler![
            set_click_through,
            set_ocr_opt_in,
            get_overlay_config,
            get_platform_info,
            save_dev_key,
            load_dev_key,
            clear_dev_key
        ])
        .setup(|app| {
            // T-102: official lockfile + LCU gameflow polling only.
            // T-131: offer the client's logged-in account to the overlay; the
            // user decides whether to connect it.
            let summoner_handle = app.handle().clone();
            lcu_watcher::spawn(move |found| {
                if let Some(win) = summoner_handle.get_webview_window("overlay") {
                    let _ = win.emit(
                        "overlay:lcu_summoner",
                        serde_json::json!({
                            "game_name": found.game_name,
                            "tag_line": found.tag_line,
                            "puuid": found.puuid,
                        }),
                    );
                }
            });
            let window = app
                .get_webview_window("overlay")
                .ok_or("Hexglass overlay webview window 'overlay' missing from tauri.conf.json")?;
            #[cfg(target_os = "macos")]
            {
                let _ = window.set_visible_on_all_workspaces(true);
            }

            // Alt+T: Toggle overlay visibility
            let toggle_shortcut = Shortcut::new(Some(Modifiers::ALT), Code::KeyT);
            let win_toggle = window.clone();
            app.global_shortcut()
                .on_shortcut(toggle_shortcut, move |_app, _sc, ev| {
                    if ev.state != ShortcutState::Pressed {
                        return;
                    }
                    if win_toggle.is_visible().unwrap_or(false) {
                        let _ = win_toggle.hide();
                    } else {
                        let _ = win_toggle.show();
                        let _ = win_toggle.set_focus();
                    }
                })?;

            // Alt+X: Toggle click-through
            let pass_shortcut = Shortcut::new(Some(Modifiers::ALT), Code::KeyX);
            let win_pass = window.clone();
            app.global_shortcut()
                .on_shortcut(pass_shortcut, move |_app, _sc, ev| {
                    if ev.state != ShortcutState::Pressed {
                        return;
                    }
                    let next = !CLICK_THROUGH.load(Ordering::Relaxed);
                    CLICK_THROUGH.store(next, Ordering::Relaxed);
                    let _ = win_pass.set_ignore_cursor_events(next);
                    let _ = win_pass.emit("overlay:click_through", next);
                })?;

            // Alt+A: Open 1.5s Augment Logger
            let aug_shortcut = Shortcut::new(Some(Modifiers::ALT), Code::KeyA);
            let win_aug = window.clone();
            app.global_shortcut()
                .on_shortcut(aug_shortcut, move |_app, _sc, ev| {
                    if ev.state != ShortcutState::Pressed {
                        return;
                    }
                    CLICK_THROUGH.store(false, Ordering::Relaxed);
                    let _ = win_aug.set_ignore_cursor_events(false);
                    let _ = win_aug.show();
                    let _ = win_aug.set_focus();
                    let _ = win_aug.emit("overlay:open_augment_logger", true);
                })?;

            // Alt+E: Toggle In-Overlay Data Explorer Drawer
            let explorer_shortcut = Shortcut::new(Some(Modifiers::ALT), Code::KeyE);
            let win_exp = window.clone();
            app.global_shortcut()
                .on_shortcut(explorer_shortcut, move |_app, _sc, ev| {
                    if ev.state != ShortcutState::Pressed {
                        return;
                    }
                    CLICK_THROUGH.store(false, Ordering::Relaxed);
                    let _ = win_exp.set_ignore_cursor_events(false);
                    let _ = win_exp.show();
                    let _ = win_exp.set_focus();
                    let _ = win_exp.emit("overlay:toggle_explorer_drawer", true);
                })?;

            // Alt+Shift+A: Opt-in user-triggered pure-pixel augment OCR pre-fill
            let ocr_shortcut =
                Shortcut::new(Some(Modifiers::ALT | Modifiers::SHIFT), Code::KeyA);
            let win_ocr = window.clone();
            app.global_shortcut()
                .on_shortcut(ocr_shortcut, move |_app, _sc, ev| {
                    if ev.state != ShortcutState::Pressed || !augment_ocr::is_enabled() {
                        return;
                    }
                    let (screen_w, screen_h) = win_ocr
                        .current_monitor()
                        .ok()
                        .flatten()
                        .map(|m| {
                            let sz = m.size();
                            (sz.width, sz.height)
                        })
                        .unwrap_or((1920, 1080));
                    let rects: Vec<[u32; 4]> =
                        augment_ocr::compute_augment_title_rects(screen_w, screen_h)
                            .iter()
                            .map(|r| [r.x, r.y, r.width, r.height])
                            .collect();
                    CLICK_THROUGH.store(false, Ordering::Relaxed);
                    let _ = win_ocr.set_ignore_cursor_events(false);
                    let _ = win_ocr.show();
                    let _ = win_ocr.set_focus();
                    let _ = win_ocr.emit("overlay:ocr_prefill", rects);
                })?;

            // Alt+Shift+C: Opt-in pure-pixel Set 19 Collab champion tooltip capture
            let collab_shortcut =
                Shortcut::new(Some(Modifiers::ALT | Modifiers::SHIFT), Code::KeyC);
            let win_collab = window.clone();
            app.global_shortcut()
                .on_shortcut(collab_shortcut, move |_app, _sc, ev| {
                    if ev.state != ShortcutState::Pressed || !augment_ocr::is_enabled() {
                        return;
                    }
                    let (screen_w, screen_h) = win_collab
                        .current_monitor()
                        .ok()
                        .flatten()
                        .map(|m| {
                            let sz = m.size();
                            (sz.width, sz.height)
                        })
                        .unwrap_or((1920, 1080));
                    let r = collab_ocr::compute_collab_panel_rect(screen_w, screen_h);
                    CLICK_THROUGH.store(false, Ordering::Relaxed);
                    let _ = win_collab.set_ignore_cursor_events(false);
                    let _ = win_collab.show();
                    let _ = win_collab.set_focus();
                    let _ = win_collab.emit("overlay:collab_prefill", [r.x, r.y, r.width, r.height]);
                })?;

            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error running Hexglass overlay");
}
