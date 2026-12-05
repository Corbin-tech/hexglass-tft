import { register_global_keys } from "./keyboard_ffi.mjs";
import { register_tauri_overlay_events } from "./tauri_event_ffi.mjs";

export function simulate_native_shortcut(initial, toggle) {
  const listeners = new Map();
  const keys = new Map();
  const originalWindow = globalThis.window;
  globalThis.window = {
    __TAURI__: {
      event: {
        async listen(name, handler) {
          listeners.set(name, handler);
          return () => listeners.delete(name);
        },
      },
    },
    addEventListener: (name, handler) => keys.set(name, handler),
  };
  try {
    let state = initial;
    const shortcuts = [];
    register_global_keys(
      () => {},
      () => { state = toggle(state); },
      () => {},
      () => {},
      () => {},
      () => {},
      () => { shortcuts.push("/"); },
      (digit) => { shortcuts.push(digit); },
    );
    register_tauri_overlay_events(
      () => { state = toggle(state); },
      () => {},
      () => {},
      () => {},
      () => {},
      () => {},
    );
    const native = listeners.get("overlay:toggle_explorer_drawer");
    native({ payload: true });
    const opened = state;
    keys.get("keydown")({
      altKey: true,
      key: "e",
      code: "KeyE",
      preventDefault() {},
    });
    const afterKeydown = state;
    native({ payload: true });
    const press = (key, options = {}) => {
      let prevented = false;
      keys.get("keydown")({
        key,
        preventDefault() { prevented = true; },
        ...options,
      });
      return prevented;
    };
    const bare = ["/", "1", "2", "3", "4", "5", "6"].every((key) => press(key));
    const shifted = press("/", { code: "Digit7", shiftKey: true }) &&
      press("1", { code: "Digit1", shiftKey: true }) &&
      !press("!", { code: "Digit1", shiftKey: true });
    const blocked = [
      { target: { closest: () => ({}) } },
      { target: { isContentEditable: true } },
      { ctrlKey: true },
      { altKey: true },
      { metaKey: true },
      { repeat: true },
      { isComposing: true },
      { defaultPrevented: true },
    ].every((options) => !press("/", options) && !press("1", options));
    window.document = { activeElement: { closest: () => ({}) } };
    const activeInput = !press("/") && !press("1");
    const guardWorked = bare && shifted && blocked && activeInput &&
      !press("7") && shortcuts.join(",") === "/,1,2,3,4,5,6,/,1";
    return [opened, afterKeydown, state, guardWorked];
  } finally {
    if (originalWindow === undefined) delete globalThis.window;
    else globalThis.window = originalWindow;
  }
}
