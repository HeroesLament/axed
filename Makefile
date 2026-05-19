# axed — top-level developer Makefile.
#
# Most of these wrap `mix` commands so you don't have to remember the
# right flags. `make deb` is the production-packaging target and runs
# only on Linux.

.PHONY: deps compile test format lint dialyzer clean release deb run patchbay

deps:
	mix deps.get

compile: deps
	mix compile

test:
	mix test

format:
	mix format

lint:
	mix credo --strict

dialyzer:
	mix dialyzer

clean:
	rm -rf _build deps

# Build a production release. Runs on macOS or Linux but the artifact
# is host-OS-specific (the bundled ERTS is the OS's).
release:
	MIX_ENV=prod mix release axed

# Build a .deb. Only meaningful on Linux. Assumes debhelper is installed.
deb: release
	@if [ "$$(uname)" != "Linux" ]; then \
		echo "make deb: only runs on Linux"; \
		exit 1; \
	fi
	dpkg-buildpackage -us -uc -b

# Convenience: start axed in dev with iex attached.
run:
	iex -S mix

# Convenience: launch Patchbay against a running dev node.
patchbay:
	./_build/dev/rel/axed/bin/axed eval 'Patchbay.run()'
