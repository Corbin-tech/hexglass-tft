// URL hash sync for Hexglass routes (audit polish item 3).
// Mirrors the active route slug into window.location.hash (#/comps) so the
// browser Back/Forward buttons navigate the app naturally, and reports
// hashchange events back to the Lustre runtime.
// Safe in headless/Node test environments and sandboxed webviews where
// `window` is undefined: all reads are guarded and never throw.

export function current_route_hash() {
  try {
    if (typeof window === "undefined" || !window.location) {
      return "";
    }
    return window.location.hash || "";
  } catch {
    return "";
  }
}

export function sync_route_hash(slug) {
  try {
    if (typeof window === "undefined" || !window.location) {
      return;
    }
    const next = "#/" + String(slug || "home");
    // T-149: `#/explorer?code=…` is already on the explorer route; only the
    // route part decides whether to navigate.
    const current = (window.location.hash || "").split("?")[0];
    if (current !== next) {
      window.location.hash = next;
    }
  } catch {
    // Ignore navigation errors (e.g. sandboxed webview).
  }
}

let registered = false;

export function register_hash_change(on_hash_change) {
  if (
    registered ||
    typeof window === "undefined" ||
    !window.addEventListener
  ) {
    return;
  }
  registered = true;
  window.addEventListener("hashchange", () => {
    try {
      on_hash_change((window.location && window.location.hash) || "");
    } catch {
      // Never let a listener error break the page.
    }
  });
}

// T-149: rewrite the hash for the current view without adding a history
// entry (query changes should not fill Back with every filter click) and
// without firing `hashchange`.
export function replace_route_hash(hash) {
  try {
    if (typeof window === "undefined" || !window.history || !window.location) {
      return;
    }
    if (window.location.hash !== hash) {
      window.history.replaceState(null, "", hash);
    }
  } catch {
    // Ignore (sandboxed webview).
  }
}

// Origin + path of the page, for share links (`""` outside a browser).
export function page_base_url() {
  try {
    if (typeof window === "undefined" || !window.location) {
      return "";
    }
    return window.location.origin + window.location.pathname;
  } catch {
    return "";
  }
}

export function copy_text(text) {
  try {
    if (typeof navigator !== "undefined" && navigator.clipboard) {
      navigator.clipboard.writeText(String(text)).catch(() => {});
    }
  } catch {
    // Clipboard is optional: the code stays visible in the panel.
  }
}
