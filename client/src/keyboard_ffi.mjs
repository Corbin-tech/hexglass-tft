// Global keyboard shortcuts for Hexglass:
// - Cmd+K / Ctrl+K: Open Omnibox
// - Alt+E (Option+E on macOS): Toggle In-Overlay Explorer Drawer
// - Escape: Close active modal or HUD drawer
// Safe in headless/Node test environments where `window` is undefined.
let registered = false;

export function register_global_keys(
  onOpenOmnibox,
  onToggleHudExplorer,
  onEscape,
) {
  if (registered || typeof window === "undefined") {
    return;
  }
  registered = true;
  const tauriEvents = window.__TAURI__?.event;
  let nativeExplorer = typeof tauriEvents?.listen === "function";
  if (nativeExplorer) {
    tauriEvents
      .listen("overlay:toggle_explorer_drawer", () => onToggleHudExplorer())
      .catch(() => {
        nativeExplorer = false;
      });
  }
  window.addEventListener("keydown", (event) => {
    const key = (event.key || "").toLowerCase();
    const code = event.code || "";
    if ((event.metaKey || event.ctrlKey) && (key === "k" || code === "KeyK")) {
      event.preventDefault();
      onOpenOmnibox();
    } else if (
      event.altKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      (key === "e" || code === "KeyE")
    ) {
      event.preventDefault();
      if (!nativeExplorer) onToggleHudExplorer();
    } else if (key === "escape") {
      onEscape();
    }
  });
}
