#!/usr/bin/env bash
set -euo pipefail
: "${ORG_E2E_WORK:?Shared harness must provide a fresh writable work directory}"
: "${ORG_E2E_INPUTS:?Shared harness must provide prepared inputs}"
if [[ -f "$HOME/.config/tightbeam-test/env.sh" ]]; then
  source "$HOME/.config/tightbeam-test/env.sh"
fi
export PATH="$HOME/.cargo/bin:$PATH"
export CARGO_BUILD_JOBS=2
mkdir -p "$ORG_E2E_WORK/source"
tar -xzf "$ORG_E2E_INPUTS/source.tar.gz" -C "$ORG_E2E_WORK/source"
if [[ -f "$ORG_E2E_INPUTS/vendor.tar.gz" ]]; then
  tar -xzf "$ORG_E2E_INPUTS/vendor.tar.gz" -C "$ORG_E2E_WORK"
  mkdir -p "$ORG_E2E_WORK/source/.cargo"
  cat > "$ORG_E2E_WORK/source/.cargo/config.toml" <<CONFIG
[source.crates-io]
replace-with = "vendored-sources"

[source.vendored-sources]
directory = "$ORG_E2E_WORK/vendor"

[net]
offline = true
CONFIG
  echo 'Using prepared offline crate sources'
fi
cd "$ORG_E2E_WORK/source"
printf 'agentd-hub revision=%s platform=%s\n' "$(cat "$ORG_E2E_INPUTS/revision")" "${ORG_E2E_PLATFORM:-unknown}"
trap 'result=$?; printf "agentd-hub journey exit=%s\n" "$result"' EXIT
rustc --version
cargo --version
cargo fmt --all -- --check
if cargo clippy --version >/dev/null 2>&1; then
  cargo clippy --locked --all-targets --all-features -- -D warnings
else
  echo 'Clippy is not installed in this environment; lint check skipped (CI runs it)'
fi
cargo test --locked --all-targets
cargo build --release --locked
epoch=$(cat "$ORG_E2E_INPUTS/source-date-epoch")
scripts/package-release.sh --source-date-epoch "$epoch" --output-dir target/package-a
scripts/package-release.sh --source-date-epoch "$epoch" --output-dir target/package-b
cmp target/package-a/*.tar.gz target/package-b/*.tar.gz
(cd target/package-a && sha256sum -c SHA256SUMS)
mkdir target/installed
tar -xzf target/package-a/*.tar.gz -C target/installed
target/installed/*/agentd-hub --help
target/installed/*/agentd-hub --version
installed=("$PWD"/target/installed/*/agentd-hub)
printf 'Packaged acceptance binary=%s\n' "${installed[0]}"
AGENTD_HUB_TEST_BINARY="${installed[0]}" cargo test --locked --test acceptance
echo AGENTD_HUB_E2E_OK
