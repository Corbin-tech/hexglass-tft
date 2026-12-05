// Global keyboard shortcuts for Hexglass (T-144):
// - Cmd+K / Ctrl+K: Open Omnibox
// - Alt+T (Option+T on macOS): Toggle HUD / Full workspace view
// - Alt+E (Option+E on macOS): Toggle In-Overlay Explorer Drawer (browser)
// - Alt+A (Option+A on macOS): Open Augment Logger (browser)
// - Alt+Shift+A: Open Augment Popup (browser)
// - / (outside text inputs): Focus Explorer DSL input
// - Escape: Close active modal, filter picker, or HUD drawer
// - Tab inside [data-test-id="dsl-input"]: prevent focus from leaving input (UX-4)
// Safe in headless/Node test environments where `window` is undefined.
let registered = false;

export const BOUND_BROWSER_HOTKEYS = [
  "Cmd+K",
  "Ctrl+K",
  "Alt+T",
  "Alt+E",
  "Alt+A",
  "Alt+Shift+A",
  "/",
  "Escape",
  "Tab",
];

function isTypingTarget(target) {
  if (!target || !target.tagName) return false;
  const tag = target.tagName.toUpperCase();
  return (
    tag === "INPUT" ||
    tag === "TEXTAREA" ||
    tag === "SELECT" ||
    Boolean(target.isContentEditable)
  );
}

export function register_global_keys(
  onOpenOmnibox,
  onToggleHudExplorer,
  onToggleViewMode,
  onOpenAugmentLogger,
  onOpenAugmentPopup,
  onEscape,
) {
  if (registered || typeof window === "undefined") {
    return;
  }
  registered = true;
  window.addEventListener("keydown", (event) => {
    const key = (event.key || "").toLowerCase();
    const code = event.code || "";
    const inTauri = typeof window.__TAURI__?.event?.listen === "function";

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
      !event.shiftKey &&
      (key === "t" || code === "KeyT")
    ) {
      if (!inTauri) {
        event.preventDefault();
        onToggleViewMode();
      }
    } else if (
      event.altKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      !event.shiftKey &&
      (key === "e" || code === "KeyE")
    ) {
      if (!inTauri) {
        event.preventDefault();
        onToggleHudExplorer();
      }
    } else if (
      event.altKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      !event.shiftKey &&
      (key === "a" || code === "KeyA")
    ) {
      if (!inTauri) {
        event.preventDefault();
        onOpenAugmentLogger();
      }
    } else if (
      event.altKey &&
      event.shiftKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      (key === "a" || code === "KeyA")
    ) {
      if (!inTauri) {
        event.preventDefault();
        onOpenAugmentPopup();
      }
    } else if (
      !event.altKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      event.key === "/" &&
      !isTypingTarget(event.target)
    ) {
      const dsl =
        typeof document !== "undefined"
          ? document.querySelector('[data-test-id="dsl-input"]')
          : null;
      if (dsl && typeof dsl.focus === "function") {
        event.preventDefault();
        dsl.focus();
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
