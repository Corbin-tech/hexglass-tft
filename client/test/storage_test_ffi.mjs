import { load_pref, save_pref } from "./storage_ffi.mjs";

export function roundtrip_filters(filters) {
  return with_storage(() => {
    const key = "hexglass_explorer_filters";
    save_pref(key, filters);
    return load_pref(key, "");
  });
}

export function roundtrip_pref(key, value) {
  return with_storage(() => {
    save_pref(key, value);
    return load_pref(key, "");
  });
}

export function with_storage(run) {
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
    return run();
  } finally {
    if (originalWindow === undefined) delete globalThis.window;
    else globalThis.window = originalWindow;
  }
}

export function capture_explorer_request(run) {
  const { fetch, location, Request } = globalThis;
  let body = "";
  globalThis.location = { href: "http://localhost/" };
  globalThis.Request = class {
    constructor(url, options) {
      this.url = url;
      this.options = options;
    }
  };
  globalThis.fetch = (request) => {
    if (new URL(request.url).pathname === "/api/explorer" && request.options.method === "POST") {
      body = request.options.body;
    }
    return new Promise(() => {});
  };
  try {
    run();
    return body;
  } finally {
    globalThis.fetch = fetch;
    globalThis.Request = Request;
    if (location === undefined) delete globalThis.location;
    else globalThis.location = location;
  }
}
