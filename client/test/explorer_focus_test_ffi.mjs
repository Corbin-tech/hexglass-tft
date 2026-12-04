import { explorer_row_focus } from "./keyboard_ffi.mjs";

export function restored_explorer_row_focus(userMovedFocus) {
  const { document, CSS } = globalThis;
  const row = {
    dataset: { testId: "row-TFT19_Ahri" },
    isConnected: true,
    matches: (selector) => selector === ".hg-table tr.hg-row--clickable",
  };
  let restored = false;
  const body = {};
  const selector = '.hg-table tr.hg-row--clickable[data-test-id="row-TFT19_Ahri"]';
  globalThis.CSS = { escape: (value) => value };
  globalThis.document = {
    body,
    activeElement: row,
    querySelector: (query) =>
      query === selector ? { focus: () => { restored = true; } } : null,
  };
  try {
    const [capture, restore] = explorer_row_focus();
    capture();
    row.isConnected = false;
    globalThis.document.activeElement = userMovedFocus ? {} : body;
    restore();
    return restored;
  } finally {
    globalThis.document = document;
    globalThis.CSS = CSS;
  }
}
