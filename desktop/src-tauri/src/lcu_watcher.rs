//! T-102: runtime for the policy-safe LCU watcher.
//!
//! Reads only the official League client lockfile and polls the client's own
//! local `/lol-gameflow/v1/gameflow-phase` endpoint. There is no process
//! memory access, no injection and no capture. When `PhaseTracker` sees the
//! post-game edge, it asks the local Hexglass API to reconcile the newest
//! match (`POST /api/reconcile/latest`), with retries because Riot publishes
//! Match-v1 data about a minute after the game ends.

use crate::{macos_support, parse_lockfile, GameflowPhase, Lockfile, PhaseTracker};
use std::path::PathBuf;
use std::time::Duration;

pub const POLL_INTERVAL: Duration = Duration::from_secs(5);
pub const RECONCILE_URL: &str = "http://127.0.0.1:4180/api/reconcile/latest";
pub const WINDOWS_DEFAULT_LOCKFILE_PATH: &str = r"C:\Riot Games\League of Legends\lockfile";

/// Where to look for the lockfile. `HEXGLASS_LOCKFILE` overrides the
/// platform default (for custom install folders).
pub fn lockfile_candidates(env_override: Option<String>) -> Vec<PathBuf> {
    match env_override.filter(|p| !p.trim().is_empty()) {
        Some(path) => vec![PathBuf::from(path)],
        None => vec![
            PathBuf::from(WINDOWS_DEFAULT_LOCKFILE_PATH),
            PathBuf::from(macos_support::MACOS_DEFAULT_LOCKFILE_PATH),
        ],
    }
}

/// The LCU gameflow endpoint for a parsed lockfile (always loopback).
pub fn gameflow_url(lockfile: &Lockfile) -> String {
    format!(
        "https://127.0.0.1:{}/lol-gameflow/v1/gameflow-phase",
        lockfile.port
    )
}

/// Waits before each reconcile attempt. The first wait covers Riot's publish
/// delay; the total stays under 8 minutes.
pub fn reconcile_retry_delays() -> [Duration; 4] {
    [
        Duration::from_secs(45),
        Duration::from_secs(60),
        Duration::from_secs(120),
        Duration::from_secs(240),
    ]
}

/// `{"reconciled": n}` from the API, or `None` for any other body.
pub fn reconciled_count(body: &str) -> Option<i64> {
    serde_json::from_str::<serde_json::Value>(body)
        .ok()?
        .get("reconciled")?
        .as_i64()
}

fn read_lockfile(candidates: &[PathBuf]) -> Option<Lockfile> {
    candidates
        .iter()
        .find_map(|path| std::fs::read_to_string(path).ok())
        .and_then(|contents| parse_lockfile(&contents))
}

fn fetch_phase(client: &reqwest::blocking::Client, lockfile: &Lockfile) -> GameflowPhase {
    client
        .get(gameflow_url(lockfile))
        .basic_auth("riot", Some(&lockfile.auth_token))
        .send()
        .and_then(|resp| resp.text())
        .map(|body| GameflowPhase::from_lcu_str(&body))
        .unwrap_or(GameflowPhase::None)
}

fn reconcile_with_retry(api: reqwest::blocking::Client) {
    for delay in reconcile_retry_delays() {
        std::thread::sleep(delay);
        let reconciled = api
            .post(RECONCILE_URL)
            .send()
            .and_then(|resp| resp.text())
            .ok()
            .and_then(|body| reconciled_count(&body));
        if matches!(reconciled, Some(n) if n > 0) {
            return;
        }
    }
}

/// Starts the watcher on its own thread. Without a lockfile (client not
/// running) it only re-checks the file every `POLL_INTERVAL`.
pub fn spawn() {
    std::thread::spawn(|| {
        // The LCU serves HTTPS with a self-signed certificate on loopback, so
        // this client accepts it. It only ever connects to 127.0.0.1.
        let lcu = match reqwest::blocking::Client::builder()
            .danger_accept_invalid_certs(true)
            .timeout(Duration::from_secs(3))
            .build()
        {
            Ok(client) => client,
            Err(_) => return,
        };
        let api = match reqwest::blocking::Client::builder()
            .timeout(Duration::from_secs(20))
            .build()
        {
            Ok(client) => client,
            Err(_) => return,
        };
        let candidates = lockfile_candidates(std::env::var("HEXGLASS_LOCKFILE").ok());
        let mut tracker = PhaseTracker::new();
        loop {
            let phase = match read_lockfile(&candidates) {
                Some(lockfile) => fetch_phase(&lcu, &lockfile),
                None => GameflowPhase::None,
            };
            if tracker.observe(phase) {
                let api = api.clone();
                std::thread::spawn(move || reconcile_with_retry(api));
            }
            std::thread::sleep(POLL_INTERVAL);
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn gameflow_url_targets_loopback_lockfile_port() {
        let lf = parse_lockfile("LeagueClient:1234:52731:secretToken:https").unwrap();
        assert_eq!(
            gameflow_url(&lf),
            "https://127.0.0.1:52731/lol-gameflow/v1/gameflow-phase"
        );
    }

    #[test]
    fn lockfile_override_wins_and_blank_override_is_ignored() {
        assert_eq!(
            lockfile_candidates(Some("/custom/lockfile".into())),
            vec![PathBuf::from("/custom/lockfile")]
        );
        assert_eq!(lockfile_candidates(Some("  ".into())).len(), 2);
        assert_eq!(lockfile_candidates(None).len(), 2);
    }

    #[test]
    fn retry_delays_grow_and_stay_bounded() {
        let delays = reconcile_retry_delays();
        assert!(delays.windows(2).all(|w| w[0] < w[1]));
        let total: u64 = delays.iter().map(|d| d.as_secs()).sum();
        assert!(total < 8 * 60);
    }

    #[test]
    fn parses_reconciled_count_from_api_body() {
        assert_eq!(reconciled_count("{\"reconciled\":1}"), Some(1));
        assert_eq!(reconciled_count("{\"error\":\"no recent matches\"}"), None);
        assert_eq!(reconciled_count("not json"), None);
    }

    #[test]
    fn post_game_edge_fires_once_per_match() {
        let mut t = PhaseTracker::new();
        assert!(!t.observe(GameflowPhase::InProgress));
        assert!(t.observe(GameflowPhase::WaitingForStats));
        assert!(!t.observe(GameflowPhase::EndOfGame));
        assert!(!t.observe(GameflowPhase::Lobby));
        assert!(!t.observe(GameflowPhase::EndOfGame));
    }
}
