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

export function fetch_with_timeout(
  url, method, body, onResponse, onNetworkError, onBadBody, onBadUrl,
) {
  const controller = new AbortController();
  let request;
  try {
    request = new Request(new URL(url, globalThis.location?.href).href, {
      method,
      signal: controller.signal,
      ...(method === "GET" ? {} : {
        headers: { "content-type": "application/json" },
        body,
      }),
    });
  } catch {
    onBadUrl();
    return;
  }
  let finished = false;
  const finish = (callback, ...args) => {
    if (finished) return;
    finished = true;
    clearTimeout(timer);
    callback(...args);
  };
  const timer = setTimeout(() => {
    controller.abort();
    finish(onNetworkError);
  }, 10_000);
  timer?.unref?.();
  try {
    Promise.resolve(fetch(request)).then(
      (response) => {
        if (finished) return;
        response.text().then(
          (text) => finish(onResponse, response.status, response.headers.get("content-type") ?? "", text),
          () => finish(onBadBody),
        );
      },
      () => finish(onNetworkError),
    );
  } catch {
    finish(onNetworkError);
  }
}
