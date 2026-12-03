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
    if (window.location.hash !== next) {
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
