# client/ Agent Rules
- Target: `javascript` (Lustre v5).
- Read `../docs/DESIGN_SYSTEM.md` before modifying any view.
- NEVER place raw hex colors, gradients, inline `attribute.style(...)` in views, or `border-radius` > `4px` in `client/src/**`.
- Use `lustre/dev/simulate` + `lustre/dev/query` for UI state and DOM tests.
- Run: `gleam format --check && gleam test`
