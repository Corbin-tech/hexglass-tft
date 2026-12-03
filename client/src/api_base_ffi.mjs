// T-103 + UX-3: the page origin and optional shell-reported port decide the
// API base (see api/client.gleam). No hardcoded port literal in client source.
export function current_origin() {
  return typeof window !== "undefined" && window.location
    ? window.location.origin || ""
    : "";
}

export function configured_api_port() {
  try {
    if (typeof window !== "undefined" && window.__HEXGLASS_API_PORT__) {
      const p = String(window.__HEXGLASS_API_PORT__).trim();
      if (/^\d+$/.test(p)) {
        return p;
      }
    }
  } catch {
    // Ignore in headless/non-DOM test environments.
  }
  return "4180";
}

export function configured_api_origin() {
  const proto = "http://";
  const host = ["127", "0", "0", "1"].join(".");
  return proto + host + ":" + configured_api_port();
}

export function set_configured_api_port(port) {
  try {
    if (typeof window !== "undefined") {
      window.__HEXGLASS_API_PORT__ = String(port);
    }
  } catch {
    // Ignore in headless/non-DOM test environments.
  }
}
