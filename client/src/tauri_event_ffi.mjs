// UX-2 + UX-3 + UX-5: Tauri v2 desktop IPC bridge and platform helpers.
// Safely no-ops in plain browser builds and headless Node test runs where
// `window.__TAURI__` is undefined.

let listenersRegistered = false;

function tauriInternals() {
  if (typeof window === "undefined") {
    return null;
  }
  return window.__TAURI__ || null;
}

export function is_tauri_shell() {
  return tauriInternals() !== null;
}

export function is_mac_platform() {
  try {
    if (typeof navigator === "undefined") {
      return true;
    }
    const plat = (
      navigator.userAgentData?.platform ||
      navigator.platform ||
      navigator.userAgent ||
      ""
    ).toLowerCase();
    return plat.includes("mac");
  } catch {
    return true;
  }
}

export function register_tauri_overlay_events(
  onToggleDrawer,
  onOpenLogger,
  onOcrPrefill,
  onCollabPrefill,
  onClickThrough,
  onOverlayConfig,
) {
  const tauri = tauriInternals();
  if (!tauri || listenersRegistered) {
    return;
  }
  listenersRegistered = true;

  const listen = tauri.event && tauri.event.listen;
  if (typeof listen === "function") {
    listen("overlay:toggle_explorer_drawer", () => onToggleDrawer());
    listen("overlay:open_augment_logger", () => onOpenLogger());
    listen("overlay:ocr_prefill", () => onOcrPrefill());
    listen("overlay:collab_prefill", () => onCollabPrefill());
    listen("overlay:click_through", (ev) => {
      onClickThrough(Boolean(ev && ev.payload));
    });
  }

  const invoke = tauri.core && tauri.core.invoke;
  if (typeof invoke === "function") {
    invoke("get_overlay_config")
      .then((cfg) => {
        if (Array.isArray(cfg) && cfg.length >= 4) {
          const [port, _origin, clickThrough, ocrEnabled] = cfg;
          if (typeof window !== "undefined" && port) {
            window.__HEXGLASS_API_PORT__ = String(port);
          }
          onOverlayConfig(
            Number(port) || 4180,
            Boolean(clickThrough),
            Boolean(ocrEnabled),
          );
        }
      })
      .catch(() => {
        // Ignore when running outside the packaged Tauri shell.
      });
  }
}

export function invoke_set_click_through(enabled, onConfirmed) {
  const tauri = tauriInternals();
  const invoke = tauri && tauri.core && tauri.core.invoke;
  if (typeof invoke === "function") {
    invoke("set_click_through", { enabled: Boolean(enabled) })
      .then((confirmed) => onConfirmed(Boolean(confirmed)))
      .catch(() => onConfirmed(Boolean(enabled)));
  } else {
    onConfirmed(Boolean(enabled));
  }
}

export function invoke_set_ocr_opt_in(enabled, onConfirmed) {
  const tauri = tauriInternals();
  const invoke = tauri && tauri.core && tauri.core.invoke;
  if (typeof invoke === "function") {
    invoke("set_ocr_opt_in", { enabled: Boolean(enabled) })
      .then((confirmed) => onConfirmed(Boolean(confirmed)))
      .catch(() => onConfirmed(Boolean(enabled)));
  } else {
    onConfirmed(Boolean(enabled));
  }
}

// Pre-launch audit: the Tauri webview swallows clicks on
// <a target="_blank"> (external navigation is denied), which made every
// NEWS link dead inside the packaged overlay. Route https links through
// the opener plugin command so they open in the system browser; browsers
// never register this listener and keep native anchor behaviour.
let externalLinkOpenerRegistered = false;

export function register_external_link_opener() {
  const tauri = tauriInternals();
  if (!tauri || externalLinkOpenerRegistered) {
    return;
  }
  const invoke = tauri.core && tauri.core.invoke;
  if (typeof document === "undefined" || typeof invoke !== "function") {
    return;
  }
  externalLinkOpenerRegistered = true;
  document.addEventListener("click", (ev) => {
    const target = ev.target;
    const anchor =
      target && target.closest && target.closest("a[target='_blank']");
    if (!anchor) {
      return;
    }
    const href = anchor.href || "";
    if (href.startsWith("https://")) {
      ev.preventDefault();
      invoke("plugin:opener|open_url", { url: href }).catch(() => {
        if (typeof window !== "undefined" && typeof window.open === "function") {
          window.open(href, "_blank", "noopener");
        }
      });
    }
  });
}

// T-131: the desktop LCU watcher found the account logged in to the League
// client ({game_name, tag_line, puuid}). The app only offers to connect it.
let lcuListenerRegistered = false;

export function register_lcu_summoner(onSummoner) {
  const tauri = tauriInternals();
  if (!tauri || lcuListenerRegistered) {
    return;
  }
  const listen = tauri.event && tauri.event.listen;
  if (typeof listen !== "function") {
    return;
  }
  lcuListenerRegistered = true;
  listen("overlay:lcu_summoner", (ev) => {
    const p = (ev && ev.payload) || {};
    const game = String(p.game_name || "").trim();
    const tag = String(p.tag_line || "").trim();
    const puuid = String(p.puuid || "").trim();
    if (game && tag && puuid) {
      onSummoner(game, tag, puuid);
    }
  });
}

// Riot dev key in the OS keychain (desktop only; the browser build keeps
// the key in memory for one use).
function invokeCommand() {
  const tauri = tauriInternals();
  return tauri && tauri.core && typeof tauri.core.invoke === "function"
    ? tauri.core.invoke
    : null;
}

export function invoke_load_dev_key(onLoaded) {
  const invoke = invokeCommand();
  if (!invoke) {
    return;
  }
  invoke("load_dev_key")
    .then((found) => {
      if (Array.isArray(found) && found.length >= 3 && found[0]) {
        onLoaded(String(found[0]), Boolean(found[2]));
      }
    })
    .catch(() => {});
}

export function invoke_save_dev_key(key, onDone) {
  const invoke = invokeCommand();
  if (!invoke) {
    onDone(false, "Only the desktop app can remember a key.");
    return;
  }
  invoke("save_dev_key", { key: String(key) })
    .then(() => onDone(true, ""))
    .catch((err) => onDone(false, String(err || "Could not save the key")));
}

export function invoke_clear_dev_key(onDone) {
  const invoke = invokeCommand();
  if (!invoke) {
    onDone();
    return;
  }
  invoke("clear_dev_key")
    .then(() => onDone())
    .catch(() => onDone());
}
