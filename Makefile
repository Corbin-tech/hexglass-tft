.PHONY: check fmt fmt-check test dev-server dev-client dev-desktop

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

dev-server:
	cd server && gleam run -- --seed

dev-client:
	cd client && gleam run -m lustre/dev start

dev-desktop:
	cd desktop && cargo tauri dev
