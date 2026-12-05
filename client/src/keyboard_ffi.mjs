// Global keyboard shortcuts for Hexglass (T-144):
// - Cmd+K / Ctrl+K: Open Omnibox
// - Alt+T (Option+T on macOS): Toggle HUD / Full workspace view (browser)
// - Alt+E (Option+E on macOS): Toggle In-Overlay Explorer Drawer (browser)
// - Alt+A (Option+A on macOS): Open Augment Logger (browser)
// - Alt+Shift+A: Open Augment Popup (browser)
// - / (outside input fields): Focus Explorer DSL input when present, otherwise open Omnibox
// - 1–6 (outside input fields): Navigate primary routes
// - Escape: Close active modal, filter picker, or HUD drawer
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
  "1-6",
  "Escape",
];

export function register_global_keys(
  onOpenOmnibox,
  onToggleHudExplorer,
  onToggleViewMode,
  onOpenAugmentLogger,
  onOpenAugmentPopup,
  onEscape,
  onSlash,
  onDigit,
) {
  if (registered || typeof window === "undefined") {
    return;
  }
  registered = true;
  window.addEventListener("keydown", (event) => {
    const key = (event.key || "").toLowerCase();
    const code = event.code || "";
    const inTauri = typeof window.__TAURI__?.event?.listen === "function";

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
    } else if (key === "escape") {
      onEscape();
    } else if (
      !event.defaultPrevented &&
      !event.repeat &&
      !event.isComposing &&
      !event.altKey &&
      !event.ctrlKey &&
      !event.metaKey &&
      !is_editing(event.target) &&
      !is_editing(window.document?.activeElement)
    ) {
      if (key === "/") {
        const dsl =
          typeof document !== "undefined"
            ? document.querySelector('[data-test-id="dsl-input"]')
            : null;
        event.preventDefault();
        if (dsl && typeof dsl.focus === "function") {
          dsl.focus();
        } else {
          onSlash();
        }
      } else if (/^[1-6]$/.test(key)) {
        event.preventDefault();
        onDigit(Number(key));
      }
    }
  });
}

function is_editing(target) {
  return (
    target?.isContentEditable ||
    !!target?.closest?.("input, textarea, select, [role='textbox']")
  );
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

export function omnibox_return_focus(fallbackId, useActive) {
  const doc = globalThis.document;
  const active = useActive ? doc?.activeElement : null;
  return () => {
    if (
      active?.isConnected &&
      active !== doc.body &&
      active !== doc.documentElement &&
      typeof active.focus === "function"
    ) {
      active.focus({ preventScroll: true });
      if (doc.activeElement === active) return;
    }
    focus_test_id(fallbackId);
  };
}

export function explorer_row_focus() {
  let priorRow;
  return [
    () => {
      const active = globalThis.document?.activeElement;
      priorRow = active?.matches(".hg-table tr.hg-row--clickable")
        ? active
        : null;
    },
    () => {
      if (
        !priorRow ||
        priorRow.isConnected ||
        document.activeElement !== document.body
      ) {
        return;
      }
      const replacement = document.querySelector(
        `.hg-table tr.hg-row--clickable[data-test-id="${CSS.escape(priorRow.dataset.testId)}"]`,
      );
      replacement?.focus({ preventScroll: true });
    },
  ];
}

export function scroll_omnibox_option() {
  const input = globalThis.document?.activeElement;
  if (input?.getAttribute("data-test-id") !== "omnibox-input") return;
  document
    .getElementById(input.getAttribute("aria-activedescendant"))
    ?.scrollIntoView({ block: "nearest" });
}
