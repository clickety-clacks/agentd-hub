# Shared E2E adapter

Hub contains one Cargo package (`agentd-hub`), with an embedded roster page
and a release packaging script. There are no separate frontend or library
subprojects. The adapter runs the existing suites through Cargo and also
builds, packages twice, verifies, extracts and invokes the release binary.
The same acceptance journey then runs against that extracted binary using
`AGENTD_HUB_TEST_BINARY`, covering its loopback roster, snapshot and SSE
responses, controlled read-only SSH, shutdown and restart.

| Surface | Journey and evidence |
| --- | --- |
| CLI, collection, HTTP/SSE, embedded roster | `tests/acceptance.rs`: starts the ordinary Hub binary, checks snapshot and SSE responses, roster HTML, read-only routes, synthetic SSH command shapes, privacy, loopback enforcement, SIGTERM child cleanup and stateless restart |
| Discovery, watch/reconnect, model and state | Existing Cargo tests supplement acceptance coverage; these are component checks, not independent user journeys |
| Distribution | `tests/release.rs` plus `journey.sh`: version alignment, reproducible archives, checksum verification, extracted binary help/version |

SSH and Tailscale are synthetic fixtures. This suite does not claim a real
remote Agentd deployment or browser-executed roster rendering. It uses no live
credentials or source machines and changes no production defaults.

## Run through the shared harness

Install the Ops shared `org-e2e` executable on `PATH`, or set
`ORG_E2E_RUNNER` to its path (which takes precedence), then run:

```sh
sh org-e2e/run linux
```

During runner setup the wrapper calls the shared runner's idempotent
`init` for this subproject, preserving its existing journey and entry point.
It then prepares a committed source archive and passes it to the shared
runner. Set `ORG_E2E_REVISION` to test another commit. Uncommitted changes are
not included. `org-e2e/prepare DESTINATION [REVISION]` produces the same payload
for automation: `org-e2e/journey.sh`, `inputs/source.tar.gz`, `inputs/revision`,
`inputs/source-date-epoch` and `inputs/vendor.tar.gz`. `prepare` downloads every
crate pinned in that revision's `Cargo.lock` from crates.io, checks it against
the lockfile checksum (`org-e2e/vendor.py`) and packs it as an offline Cargo
source. The journey builds offline from those sources, so the guest needs no
network access. The journey prints the tested commit, toolchain,
native test results and exit code; success ends with `AGENTD_HUB_E2E_OK`.

Ops owns allocation, isolation, reset and cleanup under its `RUNNERS.md`
contract. The Linux runner supplies a fresh disposable guest and work directory,
passes `ORG_E2E_WORK` and `ORG_E2E_INPUTS`, retains stdout/stderr in its evidence,
and destroys guest state afterward. The wrapper removes its own local staging
directory. Hub supplies no VM, pool, scheduling or parallel runner machinery.
Preparing the payload requires Git, Python 3 and HTTPS access to crates.io. The
journey requires Rust 1.97+, rustfmt, Bash and GNU tar/coreutils. It runs Clippy
when it is installed. The standard shared Linux guest ships a minimal Rust
profile without Clippy, so there the journey logs that the lint check was
skipped. The Linux and macOS CI jobs have Clippy and run it. All fixture listeners stay on guest loopback.

Every pull request and main push automatically prepares the exact checked-out
revision on the existing Linux/macOS CI matrix and executes this journey in
job scratch. CI retains its payload and journey log, including on failure.
This hosted CI execution complements the shared disposable guest run; it does
not claim a clean first-install account. A separate journey modifier should
record its tested revision and coverage against each code change.
