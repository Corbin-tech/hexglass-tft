.PHONY: check fmt fmt-check test dev dev-server dev-client dev-desktop smoke

check:
	bash scripts/check_invariants.sh
	@if [ -f shared/gleam.toml ]; then (cd shared && gleam test --target erlang && gleam test --target javascript); fi
	@if [ -f server/gleam.toml ]; then (cd server && gleam test); fi
	@if [ -f client/gleam.toml ]; then (cd client && gleam test); fi
	@if [ -f desktop/src-tauri/Cargo.toml ]; then cargo check --manifest-path desktop/src-tauri/Cargo.toml; fi

fmt:
	@for pkg in shared server client; do [ -f $$pkg/gleam.toml ] && (cd $$pkg && gleam format); done

fmt-check:
	@for pkg in shared server client; do [ -f $$pkg/gleam.toml ] && (cd $$pkg && gleam format --check); done

test:
	@if [ -f shared/gleam.toml ]; then (cd shared && gleam test --target erlang && gleam test --target javascript); fi
	@if [ -f server/gleam.toml ]; then (cd server && gleam test); fi
	@if [ -f client/gleam.toml ]; then (cd client && gleam test); fi

# Local-first workflow: sources .env, starts API (:4180) + dev client (:1234).
dev:
	bash scripts/dev.sh

dev-server:
	cd server && gleam run -- --seed

dev-client:
	cd client && gleam run -m lustre/dev start

dev-desktop:
	cd desktop && cargo tauri dev

# End-to-end API smoke test against a running local server.
smoke:
	bash scripts/smoke_test.sh
