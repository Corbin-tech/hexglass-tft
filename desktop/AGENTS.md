# desktop/ Agent Rules
- Thin Tauri v2 Rust shell only. Do not duplicate business logic from Gleam.
- STRICT RIOT COMPLIANCE: Zero process memory APIs, zero DLL/DirectX/Metal injection, zero continuous background capture.
- Only official LCU lockfile phase polling (`EndOfGame`) and user-triggered hotkeys are permitted.
- Run: `cargo check --manifest-path src-tauri/Cargo.toml && cargo test --manifest-path src-tauri/Cargo.toml`
