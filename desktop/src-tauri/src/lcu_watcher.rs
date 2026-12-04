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
pub const DEFAULT_API_PORT: u16 = 4180;
pub const LOOPBACK_HOST: &str = "127.0.0.1";
pub const WINDOWS_DEFAULT_LOCKFILE_PATH: &str = r"C:\Riot Games\League of Legends\lockfile";

/// UX-3: resolve the configured local Hexglass API port from `HEXGLASS_PORT`.
pub fn api_port() -> u16 {
    std::env::var("HEXGLASS_PORT")
        .ok()
        .and_then(|raw| raw.trim().parse::<u16>().ok())
        .filter(|&p| p > 0)
        .unwrap_or(DEFAULT_API_PORT)
}

/// UX-3: loopback origin for the configured local Hexglass API port.
pub fn api_origin(port: u16) -> String {
    format!("http://{}:{}", LOOPBACK_HOST, port)
}

/// UX-3: derive the local Hexglass API reconcile URL from `HEXGLASS_PORT`.
pub fn reconcile_url_for_port(port: u16) -> String {
    format!("{}/api/reconcile/latest", api_origin(port))
}

pub fn reconcile_url() -> String {
    reconcile_url_for_port(api_port())
}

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

fn fetch_phase(client: &reqwest::blocking::Client, lockfile: &Lockfile) -> Option<GameflowPhase> {
    client
        .get(gameflow_url(lockfile))
        .basic_auth("riot", Some(&lockfile.auth_token))
        .send()
        .and_then(|resp| resp.text())
        .map_err(|err| eprintln!("[hexglass][lcu_watcher] gameflow poll failed: {}", err))
        .ok()
        .map(|body| GameflowPhase::from_lcu_str(&body))
}

fn reconcile_with_retry(api: reqwest::blocking::Client, url: String, api_token: Option<String>) {
    for delay in reconcile_retry_delays() {
        std::thread::sleep(delay);
        let mut req = api.post(&url);
        if let Some(ref token) = api_token {
            req = req.bearer_auth(token);
        }
        let reconciled = req
            .send()
            .and_then(|resp| resp.text())
            .ok()
            .and_then(|body| reconciled_count(&body));
        if matches!(reconciled, Some(n) if n > 0) {
            return;
        }
    }
    eprintln!(
        "[hexglass][lcu_watcher] reconcile retries exhausted without matching new match at {}",
        url
    );
}

/// Riot's public "LoL Game Engineering Certificate Authority" root, which signs
/// the League client's local HTTPS certificate. Source:
/// https://static.developer.riotgames.com/docs/lol/riotgames.pem
/// (SHA-256 CA:8C:9D:32:5B:4C:DC:46:4C:6C:94:A5:85:C8:5E:91:EC:23:D4:0B:A5:BF:3A:E2:82:2B:95:1A:4A:50:4E:A3,
/// valid until 2043-11-27).
const RIOT_LCU_ROOT_PEM: &[u8] = include_bytes!("../certs/riotgames.pem");

fn build_lcu_client() -> Result<reqwest::blocking::Client, reqwest::Error> {
    let riot_root = reqwest::Certificate::from_pem(RIOT_LCU_ROOT_PEM)?;
    // Restrict the LCU client strictly to loopback: no system proxy and no
    // HTTP redirects (prevents forwarding the LCU basic_auth token off-host).
    // Trust only Riot's root CA: the chain must verify against it, and no
    // system root is accepted. The client's leaf names `127.0.0.1` only in its
    // CN (no SAN), which platform verifiers reject, so hostname checks are
    // relaxed; the URL is always the loopback lockfile port.
    reqwest::blocking::Client::builder()
        .no_proxy()
        .redirect(reqwest::redirect::Policy::none())
        .timeout(Duration::from_secs(3))
        .tls_certs_only([riot_root])
        .danger_accept_invalid_hostnames(true)
        .build()
}

/// Starts the watcher on its own thread. Without a lockfile (client not
/// running) it only re-checks the file every `POLL_INTERVAL`.
pub fn spawn() {
    std::thread::spawn(|| {
        let lcu = match build_lcu_client() {
            Ok(client) => client,
            Err(err) => {
                eprintln!("[hexglass][lcu_watcher] failed to build LCU HTTP client: {}", err);
                return;
            }
        };
        let api = match reqwest::blocking::Client::builder()
            .no_proxy()
            .redirect(reqwest::redirect::Policy::none())
            .timeout(Duration::from_secs(20))
            .build()
        {
            Ok(client) => client,
            Err(err) => {
                eprintln!("[hexglass][lcu_watcher] failed to build API HTTP client: {}", err);
                return;
            }
        };
        let candidates = lockfile_candidates(std::env::var("HEXGLASS_LOCKFILE").ok());
        let api_token = std::env::var("HEXGLASS_API_TOKEN")
            .ok()
            .map(|t| t.trim().to_string())
            .filter(|t| !t.is_empty());
        let url = reconcile_url();
        let mut tracker = PhaseTracker::new();
        loop {
            let poll = match read_lockfile(&candidates) {
                Some(lockfile) => fetch_phase(&lcu, &lockfile),
                None => None,
            };
            if tracker.observe_poll(poll) {
                let api = api.clone();
                let url = url.clone();
                let token = api_token.clone();
                std::thread::spawn(move || reconcile_with_retry(api, url, token));
            }
            std::thread::sleep(POLL_INTERVAL);
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lcu_client_pins_embedded_riot_root() {
        let pem = std::str::from_utf8(RIOT_LCU_ROOT_PEM).unwrap();
        assert!(pem.contains("BEGIN CERTIFICATE"));
        assert!(build_lcu_client().is_ok());
    }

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

    #[test]
    fn transient_poll_failure_does_not_reset_in_progress() {
        let mut t = PhaseTracker::new();
        assert!(!t.observe_poll(Some(GameflowPhase::InProgress)));
        // One or two transient poll errors (None) keep saw_in_progress intact.
        assert!(!t.observe_poll(None));
        assert!(!t.observe_poll(None));
        assert!(t.observe_poll(Some(GameflowPhase::WaitingForStats)));
    }

    #[test]
    fn reconcile_url_uses_configured_port() {
        let url = reconcile_url_for_port(5190);
        assert!(url.ends_with(":5190/api/reconcile/latest"));
        assert!(url.contains(LOOPBACK_HOST));
    }
}
