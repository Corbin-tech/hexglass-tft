// Hardened client preference storage for Hexglass (T-047).
// Security invariants:
// 1. Strict key allowlist — only non-sensitive UI preferences (theme, Riot ID,
//    region, HUD toggles) are ever read or written. No API keys, tokens, or secrets.
// 2. Input sanitization & length cap (64 chars max, control chars stripped).
// 3. Safe try/catch + SSR/Node test environment guard.

const ALLOWED_KEYS = new Set([
  "hexglass_theme",
  "hexglass_profile_id",
  "hexglass_profile_region",
  "hexglass_hud_prefs",
]);

function hasStorage() {
  try {
    return typeof window !== "undefined" && typeof window.localStorage !== "undefined";
  } catch {
    return false;
  }
}

export function load_pref(key, fallback) {
  if (!ALLOWED_KEYS.has(key) || !hasStorage()) {
    return fallback;
  }
  try {
    const raw = window.localStorage.getItem(key);
    if (typeof raw !== "string" || raw.length === 0 || raw.length > 64) {
      return fallback;
    }
    const clean = raw.replace(/[\u0000-\u001F\u007F]/g, "").trim();
    return clean.length > 0 ? clean : fallback;
  } catch {
    return fallback;
  }
}

export function save_pref(key, value) {
  if (!ALLOWED_KEYS.has(key) || !hasStorage()) {
    return undefined;
  }
  try {
    const clean = String(value ?? "")
      .replace(/[\u0000-\u001F\u007F]/g, "")
      .trim()
      .slice(0, 64);
    if (clean.length > 0) {
      window.localStorage.setItem(key, clean);
    }
  } catch {
    // Ignore quota or privacy-mode storage errors cleanly.
  }
  return undefined;
}
