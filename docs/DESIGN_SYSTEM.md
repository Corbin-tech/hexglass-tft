# Hexglass design system

The browser and desktop UI share [tokens.css](../client/priv/static/tokens.css), [surface.css](../client/priv/static/surface.css), and [UI primitives](../client/src/ui/primitives.gleam). Edit the source CSS under `client/priv/static/`, not the linked copies in `client/assets/`.

## Foundations

| Token / role | Obsidian / Brass (default) | Nocturne / Violet | Graphite / Verdigris |
| --- | --- | --- | --- |
| `--bg-canvas` | `#090b10` | `#0a0a12` | `#0d0f12` |
| `--bg-panel` | `#111621` | `#131322` | `#161a20` |
| `--bg-elevated` | `#171e2c` | `#1b1b30` | `#1f242d` |
| `--bg-inset` | `#0d1118` | `#0e0e19` | `#101317` |
| `--bg-hud` | `rgba(9, 11, 16, 0.86)` | `rgba(10, 10, 18, 0.86)` | `rgba(13, 15, 18, 0.86)` |
| `--accent-brass` (theme accent, historical token name) | `#d4af5a` | `#a78bfa` | `#2dd4bf` |
| `--tier-c` | `#74879e` | `#74879e` | `#74879e` |

- **Surfaces:** flat fills and hairline borders (`--border-subtle`, `--border-strong`), not gradients or glows. Use the accent and its dim token for focus, selection, primary actions, and the brand mark. Keep cost, tier, and placement-delta colors in their semantic token families; violet also carries TFT's 4-cost convention. Use text or a shape alongside color when it conveys meaning.
- **Type:** `--font-ui` uses Inter with system fallbacks. Body defaults to 12px/1.4. `--font-mono` uses JetBrains Mono, IBM Plex Mono, then system monospace. The `.num` class adds tabular numerals for data; reserve uppercase tracking for short labels. These stacks use local fonts or fallbacks, not remote font requests.
- **Geometry:** `--radius-xs: 2px` for dense tags, inputs, and portraits; `--radius-sm: 4px` maximum. `--row-height: 28px` is the dense row token. Use shared faceted glyphs and cropped portraits with cost hairlines rather than mixing icon families.
- **Implementation:** use semantic `.hg-*` classes and shared primitives. No raw hex in Lustre views, inline view styles, or CSS gradients. The [invariants script](../scripts/check_invariants.sh) catches common violations; it is not a substitute for checking contrast, focus, and layout.

## Motion (M1 and M4 target, not yet shipped)

| Planned token | Value |
| --- | --- |
| `--dur-instant` | `80ms` |
| `--dur-fast` | `140ms` |
| `--dur-med` | `220ms` |
| `--ease-out` | `cubic-bezier(0.16, 1, 0.3, 1)` |
| `--ease-in-out` | `cubic-bezier(0.4, 0, 0.2, 1)` |

Use short, interruptible transitions for intentional interactions; never animate width, height, or position properties. Use opacity or transform for entrances and result changes, not as feedback on each keystroke or scroll. Respect `prefers-reduced-motion`: leave status text and focus cues intact, suppress nonessential motion, and only pulse a loading dot when motion is allowed.

## Shared controls

Use the typed primitives in `client/src/ui/primitives.gleam` before writing a raw `html.button` or `html.input`.

| Need | Primitive | Notes |
| --- | --- | --- |
| One option in a filter or view group | `choice_button` | Sets `aria-pressed`. Wrap the group in `hg-segmented` for a joined control. |
| A button that does something | `action_button` with `QuietAction`, `PrimaryAction`, or `DangerAction` | Never style an action as a selected option. Use at most one primary action per row or card. |
| A form's submit button | `submit_button` | Primary style; the form's `on_submit` handles it. |
| A plain single-line input | `text_field` | The label is the accessible name. Inputs with their own keyboard handling (Explorer query, search, augment logger) stay local. |
| A modal | `dialog` | Focus handling stays with the view that opens it. |

CSS layers are `tokens, base, components`. Every component rule lives in `components`, so conflicts resolve by specificity and source order; scope an override with its page class (for example `.hg-mc-toolbar .hg-scope-group`) instead of adding a layer.

## Request and action states

| State | Pattern |
| --- | --- |
| Loading, no prior response | Show a compact status. M2 replaces the initial Explorer/Comps mascot wait with row/card skeletons that match the layout. Never bring back skeletons on a refresh. |
| Refreshing prior results | Keep results or the previous honest empty state visible. M1 adds `SYNCING…`, a busy state on the result region and subtle dimming; M2 adds cached results. Never present another region's ladder as the selected region. |
| Empty | Use the shared Lumen state. Tell the player what is missing or what no longer matches and offer a relevant next step. Show `LOW` beside a small sample count rather than dimming its entire row. |
| Error | Keep useful prior data visibly marked as stale. Explain what happened and offer retry where available. M3 adds friendlier context, dismissal, and a bounded wait. |
| Undo | The HUD already has an undo pattern. M3 extends it to bookmark deletion: show the pending change and an Undo action inline, then keep or restore the bookmark if deletion fails. |

## Keyboard model

- **Today:** Cmd/Ctrl+K opens search; Escape closes the active overlay or picker. Browser Alt+E toggles the HUD Explorer drawer when Tauri isn't handling it. Keep desktop-only shortcuts scoped to their actual surface. Explorer rows can be opened with Enter as well as click.
- **M5 target:** Up/Down moves the active search result; Enter opens it. Bare `/` opens search, and `1–6` select the six topbar routes outside text entry. Keep Rank, Min, and pivots visible; place secondary controls under **More filters**. Preserve focus, expose selection and disclosure state to assistive technology, and advertise shortcuts only after they work.
