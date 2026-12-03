// Hardened client preference storage for Hexglass (T-047 / T-069).
// Security invariants:
// 1. Strict key allowlist — only non-sensitive UI preferences (theme, Riot ID,
//    region, HUD toggles, active route, and Explorer query state) are ever read
//    or written. No API keys, tokens, or secrets.
// 2. Input sanitization & length caps (2048 chars for DSL filters, 64 chars for
//    all other keys, control chars stripped).
// 3. Safe try/catch + SSR/Node test environment guard.

const ALLOWED_KEYS = new Set([
  "hexglass_theme",
  "hexglass_profile_id",
  "hexglass_profile_region",
  "hexglass_hud_prefs",
  "hexglass_route",
  "hexglass_explorer_scope",
  "hexglass_explorer_pivot",
  "hexglass_explorer_rank",
  "hexglass_explorer_min",
  "hexglass_explorer_patch",
  "hexglass_explorer_filters",
  "hexglass_explorer_mode",
]);

function maxLenFor(key) {
  return key === "hexglass_explorer_filters" ? 2048 : 64;
}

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
    const limit = maxLenFor(key);
    if (typeof raw !== "string" || raw.length === 0 || raw.length > limit) {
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
    const limit = maxLenFor(key);
    const sanitized = String(value ?? "")
      .replace(/[\u0000-\u001F\u007F]/g, "")
      .trim();
    const clean =
      key === "hexglass_explorer_filters" && sanitized.length > limit
        ? sanitized.slice(0, Math.max(0, sanitized.lastIndexOf(" ", limit)))
        : sanitized.slice(0, limit);
    if (clean.length > 0) {
      window.localStorage.setItem(key, clean);
    } else {
      window.localStorage.removeItem(key);
    }
  } catch {
    // Ignore quota or privacy-mode storage errors cleanly.
  }
  return undefined;
}
