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
    register_global_keys(
      () => {},
      () => { state = toggle(state); },
      () => {},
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
    return [opened, afterKeydown, state];
  } finally {
    if (originalWindow === undefined) delete globalThis.window;
    else globalThis.window = originalWindow;
  }
}
