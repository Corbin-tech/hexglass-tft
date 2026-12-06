//// `/api/comps` response memoization. `list_comps_for_mode` scans four
//// tables into memory per request and the SPA calls it at boot plus every
//// patch/mode/scope change, so encoded payloads are cached in ETS keyed by
//// the parsed request parameters. A single generation counter is bumped after
//// every successful write transaction (and after seeding), invalidating all
//// entries at once — no key tracking, no stale reads.

import gleam/option.{type Option}
import hexglass/domain.{type DataScope, type GameMode, type RankTier}

pub opaque type Key {
  Key(Option(String), RankTier, DataScope, GameMode)
}

@external(erlang, "hexglass_cache_ffi", "generation")
fn ffi_generation() -> Int

/// Invalidates every cached payload. Called after each successful write
/// transaction and after demo seeding.
@external(erlang, "hexglass_cache_ffi", "bump_generation")
pub fn bump() -> Nil

/// Drops every cached payload without touching the generation. Test helper.
@external(erlang, "hexglass_cache_ffi", "cache_reset")
pub fn reset() -> Nil

@external(erlang, "hexglass_cache_ffi", "cache_put")
fn ffi_put(key: Key, generation: Int, value: a) -> Nil

@external(erlang, "hexglass_cache_ffi", "cache_get")
fn ffi_get(key: Key) -> Result(#(Int, a), Nil)

/// Cache key for one parsed comps request, preserving the exact optional patch.
pub fn key(
  patch: Option(String),
  rank_floor: RankTier,
  scope: DataScope,
  mode: GameMode,
) -> Key {
  Key(patch, rank_floor, scope, mode)
}

/// Returns the cached value for `key` when it was stored under the current
/// data generation, otherwise runs `compute` and stores its `Ok` value.
/// Failures are never cached: an erroring aggregation stays a live error.
pub fn memoize_ok(key: Key, compute: fn() -> Result(a, b)) -> Result(a, b) {
  let generation = ffi_generation()
  case ffi_get(key) {
    Ok(#(stored_generation, value)) if stored_generation == generation ->
      Ok(value)
    _ ->
      case compute() {
        Ok(value) -> {
          ffi_put(key, generation, value)
          Ok(value)
        }
        Error(error) -> Error(error)
      }
  }
}
