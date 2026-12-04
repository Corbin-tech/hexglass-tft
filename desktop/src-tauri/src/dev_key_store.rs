//! Riot dev key in the OS keychain (T-131 follow-up).
//!
//! The key never touches SQLite, logs or the binary. It is stored with the
//! time it was saved, because Riot dev keys expire 24 hours after they are
//! issued: the app can then say "probably expired" instead of failing quietly.

use serde::{Deserialize, Serialize};

const SERVICE: &str = "gg.hexglass.desktop";
const ACCOUNT: &str = "riot-dev-key";

/// Riot dev keys expire 24 hours after they are issued.
pub const DEV_KEY_LIFETIME_SECS: u64 = 24 * 60 * 60;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct StoredKey {
    pub key: String,
    pub saved_at: u64,
}

/// A Riot API key looks like `RGAPI-` followed by a UUID.
pub fn validate_dev_key(raw: &str) -> Result<String, String> {
    let key = raw.trim();
    let uuid = key.strip_prefix("RGAPI-").ok_or("A Riot key starts with RGAPI-")?;
    let ok_len = uuid.len() == 36;
    let ok_chars = uuid.chars().all(|c| c.is_ascii_hexdigit() || c == '-');
    if ok_len && ok_chars {
        Ok(key.to_string())
    } else {
        Err("That does not look like a Riot key (RGAPI-xxxxxxxx-...)".into())
    }
}

/// True once the saved key is older than a dev key can live.
pub fn probably_expired(saved_at: u64, now: u64) -> bool {
    now.saturating_sub(saved_at) >= DEV_KEY_LIFETIME_SECS
}

fn entry() -> Result<keyring::Entry, String> {
    keyring::Entry::new(SERVICE, ACCOUNT).map_err(|e| e.to_string())
}

pub fn save(raw: &str, now: u64) -> Result<StoredKey, String> {
    let stored = StoredKey {
        key: validate_dev_key(raw)?,
        saved_at: now,
    };
    let json = serde_json::to_string(&stored).map_err(|e| e.to_string())?;
    entry()?.set_password(&json).map_err(|e| e.to_string())?;
    Ok(stored)
}

pub fn load() -> Option<StoredKey> {
    let json = entry().ok()?.get_password().ok()?;
    serde_json::from_str(&json).ok()
}

pub fn clear() -> Result<(), String> {
    match entry()?.delete_credential() {
        Ok(()) | Err(keyring::Error::NoEntry) => Ok(()),
        Err(e) => Err(e.to_string()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const KEY: &str = "RGAPI-12345678-abcd-ef01-2345-6789abcdef01";

    #[test]
    fn accepts_only_riot_shaped_keys() {
        assert_eq!(validate_dev_key(&format!("  {}  ", KEY)).unwrap(), KEY);
        assert!(validate_dev_key("hello").is_err());
        assert!(validate_dev_key("RGAPI-short").is_err());
        assert!(validate_dev_key("RGAPI-12345678-abcd-ef01-2345-6789abcdefZZ").is_err());
    }

    #[test]
    fn saved_keys_expire_after_a_day() {
        assert!(!probably_expired(1_000, 1_000 + DEV_KEY_LIFETIME_SECS - 1));
        assert!(probably_expired(1_000, 1_000 + DEV_KEY_LIFETIME_SECS));
    }

    // Uses keyring's in-memory mock store, never the real OS keychain. The
    // mock keeps nothing between entries, so this checks the stored payload,
    // that bad keys are refused before any write, and that clear succeeds.
    #[test]
    fn stored_payload_round_trips_and_bad_keys_are_refused() {
        keyring::set_default_credential_builder(keyring::mock::default_credential_builder());
        let stored = StoredKey { key: KEY.into(), saved_at: 42 };
        let json = serde_json::to_string(&stored).unwrap();
        assert!(!json.contains("saved_at\":0"));
        assert_eq!(serde_json::from_str::<StoredKey>(&json).unwrap(), stored);
        assert!(save("not a key", 1).is_err());
        assert!(clear().is_ok());
    }
}
