# termux-chromium-sandbox

Revive Chromium's Linux sandbox on Termux/Android (aarch64) with the smallest
possible, **fail-closed** compatibility layer — the Chromium sibling of
[ytoaa/termux-firefox-sandbox](https://github.com/ytoaa/termux-firefox-sandbox).

Termux's `x11-packages/chromium` ships with the sandbox unusable; its own
maintainer note (build.sh) says the seccomp-bpf path needs "lots of patches"
and invites a PR. This project is that attempt.

## Use it on another device (fresh Termux, aarch64)

`chromium-sandboxed` is a **separate package** from stock `chromium`, so it can
coexist with it. Requirements: Termux (install from F-Droid or the GitHub
releases — the Play Store build is outdated), an **arm64/aarch64** Android
device, and the Termux:X11 app for display.

### 1. Prerequisites
```bash
pkg update && pkg upgrade
pkg install x11-repo          # needed for gtk3/mesa/libx11/…
pkg install termux-x11-nightly
# optional audio: pkg install pulseaudio
```
Install the **Termux:X11** app from F-Droid/GitHub (matching the nightly package).

### 2. Add the signed repository (one time)
Key fingerprint: `319F A678 29EC 72F8 66C1 FFE2 B165 02EA D105 DD3C`
```bash
curl -fsSL https://ytoaa.github.io/termux-chromium-sandbox/chromium-sandboxed.gpg \
  -o $PREFIX/etc/apt/trusted.gpg.d/chromium-sandboxed.gpg
echo "deb [signed-by=$PREFIX/etc/apt/trusted.gpg.d/chromium-sandboxed.gpg] \
https://ytoaa.github.io/termux-chromium-sandbox/ stable main" \
  > $PREFIX/etc/apt/sources.list.d/chromium-sandboxed.list
```

### 3. Install / update
```bash
pkg update
pkg install chromium-sandboxed
pkg upgrade chromium-sandboxed      # when a new release is published
pkg up                              # = apt update + full upgrade of all packages
```
The repository and key are **per device**: run §2 once on each device. Without
it, `pkg up` only sees the installed version in dpkg status and never offers a
`chromium-sandboxed` update (`apt-cache policy chromium-sandboxed` shows only
`100 /var/lib/dpkg/status`). With §2 applied, the policy shows a `500` line from
`https://ytoaa.github.io/termux-chromium-sandbox` and `pkg upgrade`/`pkg up`
updates it.

The repository is refreshed automatically after every pre-release: the
`Publish APT repository` workflow is triggered by the publisher's `workflow_run`
(GitHub suppresses `release: published` events raised by `GITHUB_TOKEN`). It
regenerates the `Packages` index from the deb control (including the apt
`VersionHash` fields `Installed-Size`/`Depends`/…) and deploys only when the
generated index differs from the live site byte-for-byte, so a new deb or a
metadata fix deploys and a no-op run skips Pages build/deploy. It is deployed to
GitHub Pages from an Actions artifact; the latest release is served (newest 3
versions retained).

### 4. Run (X11)
```bash
termux-x11 :0 &                     # then open the Termux:X11 app
DISPLAY=:0 chromium-sandboxed       # product launcher (shield preload included)
```
Use the launcher, **not** the raw `chrome` binary — the launcher preloads
`libtermux-gnp-fix.so`, which the sandbox needs on Android.

### Manual alternative (no third-party repo)
Download `chromium-sandboxed_<version>_aarch64.deb` from
[Releases](https://github.com/ytoaa/termux-chromium-sandbox/releases), install
its dependencies (`pkg install x11-repo` first), then `dpkg -i <deb>`.

Releases are published with the automated gates as verification. Device tests
are no longer part of the routine — the dedicated testbed was retired on
2026-12-16; the last device-tested baseline was 158.0.8127.107 (optional
evidence, never a gate). Only `aarch64` Termux is supported.

## License

Released under the **BSD 3-Clause License** — see [LICENSE](LICENSE).
Chromium source snippets and test fixtures under `port/` remain under
Chromium's BSD 3-Clause license, and the Termux packaging/recipes remain under
their upstream terms; those notices are retained.

## Security and privacy

* **No credentials or private keys are stored in this repository.** The APT
  signing key's private half exists only as the GitHub Actions secret
  `APT_SIGNING_KEY`; only the public key is published on the site.
* Testbed coordinates (host/port/user/key path) and the session D-Bus address
  are **not** part of the repo: `port/remote_gate.sh` requires `RG_HOST`,
  `RG_PORT`, `RG_USER`, `RG_KEY` from the environment and keeps your key outside
  the tree (`.remote-test/` is gitignored). The dedicated testbed was retired on
  2026-12-16; the script remains optional tooling.
* **Device serial numbers are not recorded in the repository**; audit records
  reference only platform/kernel versions. One generic device model name remains
  in the pinned `port/port.toml` device-gate audit string (not a unique
  identifier; changing that file would rotate the port-input hash/signature).
* Commit authors use GitHub `noreply` addresses.
* Please report security issues privately via GitHub Security Advisories
  (Security → Advisories) rather than a public issue.

## Status



- **Current (Round 39, 2026-12-16): validated baseline
  `159.0.8154.58`** (signature `c0e778dd03ab56cf`, deb sha256 `ac28bafe…`,
  ci run `49116447493`, auto-promoted 2026-12-13 without a device-test gate);
  pre-release `chromium-sandboxed-v159.0.8154.58` published and served through
  the signed APT repository above (auto-synced via `workflow_run`, verified
  2026-12-16). Previous baseline `158.0.8127.107` (signature
  `9f848a6bc2478890`, deb `0d3150de…`) was the last device-tested one.
  Every successful build now auto-promotes and publishes a pre-release after
  its ledger/artifact/integrity gates.
- **Historical validated baseline (Round 13, 2026-10-24): run #31 / Chromium
  `156.0.8078.47`** (port `403274f`, termux-packages `64e02760`, deb sha256
  `29c4080d…9395b27c`) — fully-green gated build (CI self-test 42/42 + build
  + package gates incl. R9a grep), then A/B/C/D device gates on both devices
  and Round-12/12.1 soak: on kernel 6.1, 635 ACT-scoped rows
  `Seccomp_filters=2`+`NoNewPrivs=1` with zero violations; AudioServiceSandbox
  stream owner pid is the sandboxed utility (no browser-side fallback);
  60-min D + 10/10 relaunches; browser download manager A+D sha-match;
  zombie rows 0 with full reap; testbed dpkg install->purge residual 0.
  Network/Audio sandbox features remain **default-OFF** (enable via
  `--enable-features=NetworkServiceSandbox,AudioServiceSandbox`); default-on,
  apt/Release publishing are separate approvals. LMK observability is
  **NOT_VERIFIED** on non-root (not claimed absent). Prior baseline run #28
  (`155.0.8059.84`, sha256 `4e7dce52…dbe820a`, X11 DEVICE GATE PASS
  2026-10-22, 6 renderer activations, codecs 5/5, 7 children filters=2) is
  preserved in `port/port.toml gates.device_gate_history`.
- **Maintenance automation (Round 15, PR #1 — pending merge, currently
  inert):** daily probe (Chromium Stable vs Termux recipe pins) -> build
  decision engine (`port/maintenance.py`, offline/mock-tested) -> reuses the
  existing build workflow via `workflow_call` (all invariants preserved) ->
  candidate ledger on the `maintenance-state` branch (status
  BUILD_VERIFIED_CANDIDATE) -> fail-closed GitHub Issues with dedup and
  retry-gating. Automation NEVER widens policy, NEVER mutates validated,
  NEVER publishes. Schedule fires only after PR merge (default-branch
  cron) — merge and activation are separate approvals.

- **Maintenance automation (LIVE — AUTOMATED MAINTENANCE / AUTO PRE-RELEASE
  / MANUAL PROMOTION):** the daily workflow runs on schedule at **09:23 KST**
  (00:23 UTC; GitHub may delay — timing is an expectation, not a gate).
  Automated per run: upstream/recipe detection, validated/state compare,
  changed-input detection, build-signature computation (schema v2: the four
  raw port contract files by content fingerprint + `port.toml` SEMANTICALLY
  — human audit records `[port].last_validated_*` and
  `[gates].device_gate(_history)` are excluded as provably build-irrelevant;
  every other key, including new/unclassified ones, is hashed, so real
  contract edits always trigger rebuilds; v1 history is never rewritten —
  equivalence for the validated rev-2 baseline is re-proven every run from
  the audited `maintenance/signature-migrations.json`), duplicate skip,
  R1~R9b security gate, conditional CANDIDATE CI build, artifact capture,
  failure classification, deduplicated block Issues, candidate recording.
  NEVER automated: device installation/gates, validated promotion,
  port.toml writes, policy changes, STABLE releases, apt publishing,
  product-code merges.

- **Pre-release publishing (Round 17 — AUTO PRE-RELEASE):** a standalone
  `workflow_run`-triggered workflow (`Publish Pre-release`) watches
  SUCCESSFUL default-branch completions of the nightly maintenance run and
  direct manual build runs, re-executes the ledger gate from
  maintenance-state (only a `BUILD_VERIFIED_CANDIDATE` recorded for that
  exact run publishes; dry-run/skip/blocked/failed runs no-op), re-verifies
  the artifact fail-closed (provenance, exactly one DEB, SHA256,
  `dpkg-deb` identity, shield members, pins; signature required on the
  maintenance path, never fabricated on manual). The ledger lookup scans
  BOTH `last_successful_build` and `candidates[]` for a verified record
  claiming the triggering run (late publishers after consecutive builds
  miss nothing); contradictory/malformed claims and currently blocked
  signatures refuse RED instead of hiding behind a no-op. The Execute
  step propagates the publisher's exact exit code (0/1/2/3) — bash
  negation masking is test-enforced. Then publishes a GitHub
  **Pre-release** `chromium-sandboxed-v<version>` (draft-first: DEB +
  `SHA256SUMS.txt` + `build-manifest.json` + secret-scanned logs; flipped
  public only after byte-level asset re-verification and a post-publish API
  re-read). Same version+sha = idempotent skip; same tag different sha =
  collision stop for human review; tags/releases/assets are NEVER
  clobbered. Publishing is SEPARATE from building: a publish failure never
  reclassifies the build or touches the ledger — recovery is
  `gh run rerun <publish-run>` (never a rebuild). Emergency stop of
  publishing only: `gh workflow disable publish-release.yml`. Releases
  state **CI VERIFIED — DEVICE NOT VERIFIED**: installing users verify on
  their own devices (Seccomp_filters/NoNewPrivs, GUI/X11, GPU/WebGL,
  downloads, audio, restart); a CI-green build is no device promise and
  `--no-sandbox` is never the fix. No back-publishing: builds completed
  before activation (incl. validated `156.0.8078.47-2`) are not released
  by this automation; stable conversion/apt remain separate human
  approvals.
  **Emergency stop:** `gh workflow disable daily-maintenance.yml` (runtime
  kill-switch) or revert the schedule trigger via PR. **Resume:**
  `gh workflow enable daily-maintenance.yml`. Blocked signatures retry
  only via human `retry-approved` label (consumed once) or
  `approve_retry=true` dispatch; recovery runs are idempotent (signature
  dedup + serial concurrency). Manual entry points remain:
  `gh workflow run daily-maintenance.yml -f dry_run=true|false`.
  **Manual dispatch is fail-closed:** omitting `dry_run` (or passing any
  value other than explicit `false`) runs DRY-ONLY; a real candidate build
  from dispatch requires the explicit `-f dry_run=false` go-ahead, and
  unsupported events can never reach the build path.
  Device-gate procedure and validated promotion policy: docs/design/ARCHITECTURE.md, docs/design/ROUNDS.md.

- **Current validated baseline (2026-10-25):** `chromium-sandboxed
  156.0.8078.47-2` (upstream 156.0.8078.47 + packaging revision 2),
  DEB sha256 `cf2cb2a88e15ab42b1510140f4e41c34b751d4368b82f94172c06abd4151ba8d`,
  CI run 40104615699, termux pin `de1dd3d18e...`, build signature
  `ad5b0fdb8c7a9777`, port provenance `554da59a...`. Device-verified on
  Android 17/kernel 6.1 (BPF census filters=2/NNP=1 with P2b causality,
  broker inodes=80, official shield-wrapper launches only, GUI/X11 9/9 +
  cold starts 10/10, hardware WebGL2 via ANGLE zink Vulkan Turnip Adreno
  750, WS 20/20, downloads sha-verified incl. chrome://downloads pierced
  item proof, GTK file chooser, audio sink input, 540 concurrent-tab
  checks) and Android 13/kernel 4.19 testbed (install/purge/residual 0).
  First baseline run #31 (plain 156.0.8078.47) preserved as history.

- **Phase 0 — feasibility: PASS** (2026-10-19, device: Android 17 / kernel 6.1 GKI / aarch64)
  - `poc/seccomp_probe.c`: a plain Termux process CAN install its own
    seccomp-bpf filter (`prctl PR_SET_SECCOMP` → `PR_GET_SECCOMP=2`), ALLOW
    rules pass through, and `SECCOMP_RET_TRAP` delivers SIGSYS
    (`si_code=SYS_SECCOMP`). Exit 42 = expected.
  - Unprivileged **user namespaces are unavailable** (`unshare(CLONE_NEWUSER)`
    → EINVAL; Android blocks them since 12+). Therefore the port targets
    **seccomp-only (non-namespace) mode**: BPF policy filters without the
    namespace pivot layer. Isolation is weaker than desktop Linux and is
    documented as such — it is still a large step up from today's no-sandbox.

## Design principles (carried over from the Firefox port)

- Fail-closed: a new upstream source shape never silently gets broader access.
- Single sources of truth: `port/port.toml` (version/validation contracts),
  `port/chromium_sandbox_port.py` (semantic source changes), recipe changes
  isolated to `prepare_recipe.py` (workflow = orchestration only).
- Explicit over-grant guards in a verifier; device regression gate before any
  `validated` mark.
- Package-version lead so `pkg upgrade` can never replace the sandboxed build
  with Termux's sandbox-off build (exact scheme to be re-derived for chromium).
- apt channel via gh-pages after a fully-green gated build.

## Layout

- `docs/design/ARCHITECTURE.md` + `docs/design/ROUNDS.md` — architecture/decision record and round log (split from DESIGN.md in R35)
- `port/port.toml` — contract/state ledger
- `poc/seccomp_probe.c` — reproducible Phase-0 evidence

## Not yet

No CI workflows are defined yet; they will be introduced (already-hardened
patterns, exact bot-identity gate) in Phase 2 behind a review before enabling.
