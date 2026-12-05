# Hexglass brand identity

**Hexglass is a local-first Teamfight Tactics companion for studying comps and reviewing your games.** The Explorer, match review, and study tools help players make sense of results rather than tell them what to play.

## Personality and voice

- **Precise, not technical for its own sake.** Lead with what the player can see or do: “Compare comps,” “Review your matches,” or “Try a broader filter.” Explain how a number is calculated where it helps someone interpret it.
- **Honest, not absolute.** Show the sample count with the result and label small samples explicitly. Distinguish observed results from adjusted estimates. Say when data is unavailable rather than implying a zero or a guarantee.
- **Calm, not cold.** Use short, direct sentences and give one useful next step. Keep the clipped, uppercase mono treatment for short navigation labels, badges, and kickers; use sentence case for instructions and explanations.
- **Helpful, not prescriptive.** Explain tradeoffs and conditions. Avoid hype, put-downs, and build orders presented as commands. In-game boundaries are defined by [AGENTS.md](../AGENTS.md); don't make promises about game data or capabilities that the product doesn't support.

Use **Hexglass** in prose. The compact lockup uses `HEXGLASS // VIEW` with the Lumen mark; Home uses the flat two-tone `HEX` / `GLASS` wordmark. Home's hero is a product introduction, not a template for dense working views.

## Lumen, the Prism Owl

Lumen brings a little warmth to the instrument-panel aesthetic. Keep the faceted silhouette and hexagonal monocle from [the shared SVG](../client/src/ui/mascot.gleam), and let its accent follow the selected theme. No glow, extra ornament, or new mascot variants are needed.

Use the compact mark beside the wordmark. Use the expressive companion where it helps set context: Home, the Field Manual, search, the HUD, and shared loading or empty states. Choose a pose to match the state (e.g. focused in search, sleeping in click-through mode). Keep the actual status and next step in text; Lumen never has to communicate them alone.

See [Brand research](BRAND_RESEARCH.md) for the rationale and [Design system](DESIGN_SYSTEM.md) for implementation.
