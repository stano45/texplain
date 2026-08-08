# Default recipe: run full check
default:
    just check

# Production (release) build
build:
    cargo build --release

# Run build, then all checks: format, clippy, deny, tests
check: build
    cargo fmt --all -- --check
    cargo clippy --all-targets -- -D warnings
    cargo deny check
    cargo test --all-targets
    cargo test --doc

# Lint the bundled Vale example with the locally built binary.
# sample.tex contains deliberate violations, so Vale exits non-zero (`-` ignores it).
example: build
    -cd examples/vale && TEXPLAIN="{{justfile_directory()}}/target/release/texplain" ./vale-tex.sh sample.tex

# Check the invariants against real publisher templates (IEEE, Springer, Elsevier)
samples: build
    cd examples/samples && TEXPLAIN="{{justfile_directory()}}/target/release/texplain" ./check.sh

# End to end: templates -> texplain -> Vale, verifying every alert lands on real prose
verify: build
    cd examples && TEXPLAIN="{{justfile_directory()}}/target/release/texplain" ./verify.sh

# Dry-run the crates.io release (packaging, metadata, docs)
publish-check: check
    cargo package --locked --list
    cargo publish --locked --dry-run
    cargo doc --no-deps
