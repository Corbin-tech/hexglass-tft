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
export function open_external(url) {
  try {
    if (typeof window === "undefined" || !/^https:\/\//.test(String(url))) {
      return;
    }
    window.open(String(url), "_blank", "noopener,noreferrer");
  } catch {
    // Ignore in headless/non-DOM test environments.
  }
}
