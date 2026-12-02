# Hexglass macOS Support Guide (T-034)

Hexglass runs natively on macOS (Apple Silicon `aarch64-apple-darwin` & Intel) using Tauri v2, transparent frameless floating windows, and Riot TOS-compliant local APIs.

## 1. Recommended TFT Display Mode on macOS
- Set Teamfight Tactics Video Mode to **Borderless** (macOS native exclusive fullscreen spaces isolate third-party floating windows).
- Hexglass sets `visibleOnAllWorkspaces: true` in `desktop/src-tauri/tauri.conf.json` and `window.set_visible_on_all_workspaces(true)` on startup so the HUD follows you cleanly across macOS Spaces.

## 2. macOS Keybindings
| Action | macOS Shortcut | Windows / Linux |
| :--- | :--- | :--- |
| Omnibox Quick Search | `⌘K` (or `Ctrl+K`) | `Ctrl+K` |
| Toggle Overlay Visibility | `Option+T` | `Alt+T` |
| Toggle Click-Through Lock | `Option+X` | `Alt+X` |
| Open 1.5s Augment Logger | `Option+A` | `Alt+A` |
| Toggle In-Overlay Explorer Drawer | `Option+E` | `Alt+E` |
| Opt-In Pixel Augment OCR | `Option+Shift+A` | `Alt+Shift+A` |
| Opt-In Pixel Collab OCR | `Option+Shift+C` | `Alt+Shift+C` |

`client/src/keyboard_ffi.mjs` checks `event.code` (`KeyK`, `KeyE`) in addition to `event.key`, preventing macOS `Option+E` dead-key accent characters (`´`) from swallowing the shortcut.

## 3. macOS Privacy & Security Permissions
1. **Accessibility** (*System Settings -> Privacy & Security -> Accessibility*): Required so global `Option+T/X/A/E` shortcuts work while TFT has window focus.
2. **Screen Recording** (*System Settings -> Privacy & Security -> Screen Recording*): **Optional** — only needed if you explicitly toggle **Pure-pixel OCR: ON** inside the HUD. Zero process-memory reads are ever performed.

## 4. Riot Client Lockfile Path (macOS)
Hexglass's post-game reconciliation reads only the official local LCU lockfile at:
`/Applications/League of Legends.app/Contents/LoL/lockfile`

## 5. Building & Notarizing a macOS `.dmg`
Run:
```bash
bash scripts/build_macos_dmg.sh
```
Export `APPLE_SIGNING_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, and `APPLE_APP_SPECIFIC_PASSWORD` to automatically sign, notarize via `xcrun notarytool`, and staple the `.dmg`.
