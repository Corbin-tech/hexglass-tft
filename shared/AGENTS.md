# shared/ Agent Rules
- Must compile and pass tests on BOTH `--target erlang` and `--target javascript`.
- Zero I/O, zero FFI, zero runtime imports (`lustre`, `wisp`, `mist`, `sqlight`).
- Every new type added to `domain.gleam` MUST have a round-trip test in `test/hexglass_shared_test.gleam`.
- Run: `gleam format --check && gleam test --target erlang && gleam test --target javascript`
