// Hardened client preference storage for Hexglass (T-047 / T-069).
// Security invariants:
// 1. Strict key allowlist — only UI preferences and local drafts are read or
//    written. No API keys, tokens, or secrets.
// 2. Input sanitization & per-key length caps, control chars stripped.
// 3. Safe try/catch + SSR/Node test environment guard.

// Drafts are JSON-encoded, so quotes and newlines take extra characters. The
// caps must sit well above anything a person types, or the newest edits are
// never written and a reload restores an older draft. Together they stay far
// below the ~5 MB per-origin localStorage quota (UTF-16, so ~2 bytes a char).
const DRAFT_LIMITS = new Map([
  ["hexglass_logger_draft", 16384],
  ["hexglass_playbook_draft", 262144],
  ["hexglass_review_draft", 262144],
]);

const KEY_LIMITS = new Map([
  ...DRAFT_LIMITS,
  ["hexglass_explorer_filters", 2048],
  // Space-separated ids of bookmark deletions not yet confirmed by the server.
  ["hexglass_bookmark_deletes", 4096],
]);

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
  ...KEY_LIMITS.keys(),
]);

function maxLenFor(key) {
  return KEY_LIMITS.get(key) ?? 64;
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
  write_pref(key, value);
  return undefined;
}

// Writes a draft and reports whether it landed, so the client can tell the
// user instead of silently keeping an older copy.
export function save_draft(key, value) {
  return DRAFT_LIMITS.has(key) && write_pref(key, value);
}

function write_pref(key, value) {
  if (!ALLOWED_KEYS.has(key) || !hasStorage()) {
    return false;
  }
  try {
    const limit = maxLenFor(key);
    const sanitized = String(value ?? "")
      .replace(/[\u0000-\u001F\u007F]/g, "")
      .trim();
    if (DRAFT_LIMITS.has(key) && sanitized.length > limit) {
      return false;
    }
    const clean =
      key === "hexglass_explorer_filters" && sanitized.length > limit
        ? sanitized.slice(0, Math.max(0, sanitized.lastIndexOf(" ", limit)))
        : sanitized.slice(0, limit);
    if (clean.length > 0) {
      window.localStorage.setItem(key, clean);
    } else {
      window.localStorage.removeItem(key);
    }
    return true;
  } catch {
    // Quota or privacy-mode storage errors: the value was not written.
    return false;
  }
}
