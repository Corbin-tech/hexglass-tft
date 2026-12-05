export function bookmark_id() {
  const entropy = crypto.getRandomValues(new Uint32Array(4));
  return "bm_" + Date.now().toString(36) + "_" + [...entropy].map(
    (value) => value.toString(16).padStart(8, "0"),
  ).join("");
}

export function delay(milliseconds, callback) {
  setTimeout(callback, milliseconds)?.unref?.();
}
