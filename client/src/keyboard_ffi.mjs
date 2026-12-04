// Global keyboard shortcuts for Hexglass:
// - Cmd+K / Ctrl+K: Open Omnibox
// - Alt+E (Option+E on macOS): Toggle In-Overlay Explorer Drawer
// - Escape: Close active modal, filter picker, or HUD drawer
// - Tab inside [data-test-id="dsl-input"]: prevent focus from leaving input (UX-4)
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
  window.addEventListener("keydown", (event) => {
    const key = (event.key || "").toLowerCase();
    const code = event.code || "";
    if (
      key === "tab" &&
      event.target &&
      event.target.getAttribute &&
      event.target.getAttribute("data-test-id") === "dsl-input"
    ) {
      event.preventDefault();
      return;
    }
    if ((event.metaKey || event.ctrlKey) && (key === "k" || code === "KeyK")) {
      event.preventDefault();
      onOpenOmnibox();
    } else if (
      event.altKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      (key === "e" || code === "KeyE")
    ) {
      if (typeof window.__TAURI__?.event?.listen !== "function") {
        event.preventDefault();
        onToggleHudExplorer();
      }
    } else if (key === "escape") {
      onEscape();
    }
  });
}

export function focus_test_id(testId) {
  try {
    if (typeof document === "undefined") {
      return;
    }
    const schedule =
      typeof requestAnimationFrame === "function"
        ? requestAnimationFrame
        : (fn) => setTimeout(fn, 0);
    schedule(() => {
      const el = document.querySelector(`[data-test-id="${testId}"]`);
      if (el && typeof el.focus === "function") {
        el.focus();
      }
    });
  } catch {
    // Ignore in headless test environments.
  }
}

export function explorer_row_focus() {
  let priorRow;
  return [
    () => {
      const active = globalThis.document?.activeElement;
      priorRow = active?.matches(".hg-table tr.hg-row--clickable") ? active : null;
    },
    () => {
      if (!priorRow || priorRow.isConnected || document.activeElement !== document.body) {
        return;
      }
      const replacement = document.querySelector(
        `.hg-table tr.hg-row--clickable[data-test-id="${CSS.escape(priorRow.dataset.testId)}"]`,
      );
      replacement?.focus({ preventScroll: true });
    },
  ];
}
