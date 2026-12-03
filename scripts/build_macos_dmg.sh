#!/usr/bin/env bash
set -euo pipefail

# Build an Apple Silicon (aarch64-apple-darwin) Hexglass macOS .app + .dmg bundle.
# Optional notarization runs when APPLE_SIGNING_IDENTITY and APPLE_NOTARY_PROFILE
# (a Keychain profile stored via `xcrun notarytool store-credentials`) are exported.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "[1/3] Building Lustre client bundle..."
(cd client && gleam run -m lustre/dev build --minify)

echo "[2/3] Building Tauri macOS bundle (aarch64-apple-darwin)..."
(cd desktop && cargo tauri build --target aarch64-apple-darwin --bundles dmg,app)

DMG_PATH="$(find desktop/src-tauri/target/aarch64-apple-darwin/release/bundle/dmg -name '*.dmg' | head -n 1 || true)"
if [[ -z "$DMG_PATH" ]]; then
  echo "ERROR: Expected .dmg artifact not found."
  exit 1
fi
echo "Built DMG: $DMG_PATH"

if [[ -n "${APPLE_SIGNING_IDENTITY:-}" && -n "${APPLE_NOTARY_PROFILE:-}" ]]; then
  echo "[3/3] Signing and submitting DMG for Apple notarization..."
  codesign --force --options runtime --sign "$APPLE_SIGNING_IDENTITY" "$DMG_PATH"
  xcrun notarytool submit "$DMG_PATH" \
    --keychain-profile "$APPLE_NOTARY_PROFILE" \
    --wait
  xcrun stapler staple "$DMG_PATH"
  echo "Notarized and stapled: $DMG_PATH"
else
  echo "[3/3] Skipping Apple notarization (set APPLE_SIGNING_IDENTITY and APPLE_NOTARY_PROFILE to enable)."
fi
