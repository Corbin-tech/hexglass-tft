import { load_pref, save_pref } from "./storage_ffi.mjs";

export function roundtrip_filters(filters) {
  const key = "hexglass_explorer_filters";
  const originalWindow = globalThis.window;
  const stored = new Map();
  globalThis.window = {
    localStorage: {
      getItem: (key) => stored.get(key) ?? null,
      setItem: (key, value) => stored.set(key, value),
      removeItem: (key) => stored.delete(key),
    },
  };
  try {
    save_pref(key, filters);
    return load_pref(key, "");
  } finally {
    if (originalWindow === undefined) delete globalThis.window;
    else globalThis.window = originalWindow;
  }
}
