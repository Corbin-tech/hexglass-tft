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

/// T-131: the logged-in player's summoner on the local League client.
pub fn current_summoner_url(lockfile: &Lockfile) -> String {
    format!(
        "https://127.0.0.1:{}/lol-summoner/v1/current-summoner",
        lockfile.port
    )
}

/// The account the League client is logged in to (from the client itself,
/// so it proves the person at this machine controls it).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CurrentSummoner {
    pub game_name: String,
    pub tag_line: String,
    pub puuid: String,
}

/// `/lol-summoner/v1/current-summoner` JSON, or `None` when it is not a
/// logged-in summoner (missing PUUID or Riot ID).
pub fn parse_current_summoner(body: &str) -> Option<CurrentSummoner> {
    let v: serde_json::Value = serde_json::from_str(body).ok()?;
    let field = |k: &str| {
        v.get(k)
            .and_then(|x| x.as_str())
            .map(|s| s.trim().to_string())
            .filter(|s| !s.is_empty())
    };
    Some(CurrentSummoner {
        game_name: field("gameName")?,
        tag_line: field("tagLine")?,
        puuid: field("puuid")?,
    })
}

/// Offers each newly logged-in account once ("Hexglass found X — connect?").
/// Logging out (no lockfile) resets it, so the next login is offered again.
#[derive(Debug, Default)]
pub struct SummonerTracker {
    last_puuid: Option<String>,
}

impl SummonerTracker {
    pub fn new() -> Self {
        Self::default()
    }

    /// Returns the summoner to offer, if it is new.
    pub fn observe(&mut self, seen: Option<CurrentSummoner>) -> Option<CurrentSummoner> {
        match seen {
            None => {
                self.last_puuid = None;
                None
            }
            Some(s) if self.last_puuid.as_deref() == Some(s.puuid.as_str()) => None,
            Some(s) => {
                self.last_puuid = Some(s.puuid.clone());
                Some(s)
            }
        }
    }

    pub fn known(&self) -> bool {
        self.last_puuid.is_some()
    }
}

fn fetch_current_summoner(
    client: &reqwest::blocking::Client,
    lockfile: &Lockfile,
) -> Option<CurrentSummoner> {
    client
        .get(current_summoner_url(lockfile))
        .basic_auth("riot", Some(&lockfile.auth_token))
        .send()
        .and_then(|resp| resp.text())
        .ok()
        .and_then(|body| parse_current_summoner(&body))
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
/// `on_summoner` is called once per newly logged-in client account (T-131);
/// the app shows a connect offer and connects only if the user agrees.
pub fn spawn<F, G>(on_summoner: F, on_game_end: G)
where
    F: Fn(CurrentSummoner) + Send + 'static,
    G: Fn() + Send + 'static,
{
    std::thread::spawn(move || {
        let lcu = match build_lcu_client() {
            Ok(client) => client,
            Err(err) => {
                eprintln!(
                    "[hexglass][lcu_watcher] failed to build LCU HTTP client: {}",
                    err
                );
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
                eprintln!(
                    "[hexglass][lcu_watcher] failed to build API HTTP client: {}",
                    err
                );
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
        let mut summoners = SummonerTracker::new();
        loop {
            let lockfile = read_lockfile(&candidates);
            let poll = match &lockfile {
                Some(lf) => fetch_phase(&lcu, lf),
                None => None,
            };
            match &lockfile {
                None => {
                    let _ = summoners.observe(None);
                }
                Some(lf) if !summoners.known() => {
                    if let Some(found) = summoners.observe(fetch_current_summoner(&lcu, lf)) {
                        on_summoner(found);
                    }
                }
                Some(_) => {}
            }
            if tracker.observe_poll(poll) {
                on_game_end();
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
    fn current_summoner_url_targets_loopback() {
        let lf = parse_lockfile("LeagueClient:1234:52731:secretToken:https").unwrap();
        assert_eq!(
            current_summoner_url(&lf),
            "https://127.0.0.1:52731/lol-summoner/v1/current-summoner"
        );
    }

    #[test]
    fn parses_logged_in_summoner_and_rejects_partial_bodies() {
        let s = parse_current_summoner(
            r#"{"gameName":"Hex","tagLine":"NA1","puuid":"abc","summonerLevel":30}"#,
        )
        .unwrap();
        assert_eq!(s.game_name, "Hex");
        assert_eq!(s.tag_line, "NA1");
        assert_eq!(s.puuid, "abc");
        assert!(parse_current_summoner(r#"{"gameName":"Hex","tagLine":"NA1"}"#).is_none());
        assert!(
            parse_current_summoner(r#"{"puuid":"abc","gameName":"","tagLine":"NA1"}"#).is_none()
        );
        assert!(parse_current_summoner("not json").is_none());
    }

    #[test]
    fn each_login_is_offered_once() {
        let hex = CurrentSummoner {
            game_name: "Hex".into(),
            tag_line: "NA1".into(),
            puuid: "abc".into(),
        };
        let mut t = SummonerTracker::new();
        assert_eq!(t.observe(Some(hex.clone())), Some(hex.clone()));
        assert_eq!(t.observe(Some(hex.clone())), None);
        assert_eq!(t.observe(None), None);
        assert_eq!(t.observe(Some(hex.clone())), Some(hex));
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
