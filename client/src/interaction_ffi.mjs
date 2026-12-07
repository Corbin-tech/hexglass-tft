export function bookmark_id() {
  const entropy = crypto.getRandomValues(new Uint32Array(4));
  return "bm_" + Date.now().toString(36) + "_" + [...entropy].map(
    (value) => value.toString(16).padStart(8, "0"),
  ).join("");
}

export function delay(milliseconds, callback) {
  setTimeout(callback, milliseconds)?.unref?.();
}

// Opens the sign-in page in the system browser. Only https pages are opened.
// The desktop webview blocks window.open, so it goes through the opener
// plugin there (same route as external links).
export function open_external(url) {
  try {
    const href = String(url);
    if (typeof window === "undefined" || !href.startsWith("https://")) {
      return;
    }
    const open = () => window.open(href, "_blank", "noopener,noreferrer");
    const tauri = window.__TAURI_INTERNALS__ || (window.__TAURI__ && window.__TAURI__);
    const invoke = tauri && (tauri.invoke || (tauri.core && tauri.core.invoke));
    if (typeof invoke === "function") {
      invoke("plugin:opener|open_url", { url: href }).catch(open);
      return;
    }
    open();
  } catch {
    // Ignore in headless/non-DOM test environments.
  }
}

export function now_unix() {
  return Math.floor(Date.now() / 1000);
}

export function augment_session_id() {
  const entropy = crypto.getRandomValues(new Uint32Array(2));
  return "aug_" + Date.now().toString(36) + "_" + [...entropy].map(
    (value) => value.toString(16).padStart(8, "0"),
  ).join("");
}
