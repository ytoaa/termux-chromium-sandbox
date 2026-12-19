# Evidence index (recent)

Full raw logs and device screenshots stay in the maintainer workspace
(`~/Project/chromium-evidence/`); the durable, reviewable parts are kept here so
the repository is self-explanatory without that workspace.

| file | content |
|---|---|
| [EVIDENCE-LEDGER.md](EVIDENCE-LEDGER.md) | round-by-round evidence ledger (R12 → R42) |
| [reports/REPORT-R32-DEVICE-MATRIX.md](reports/REPORT-R32-DEVICE-MATRIX.md) | 157 device matrix: root causes, fixes, testbed PASS with measurement limits |
| [reports/REPORT-R33-UPSTREAM157-R8.md](reports/REPORT-R33-UPSTREAM157-R8.md) | upstream-157 R8 shape fix, cold/warm measured builds, artifact identity |
| [reports/REPORT-R34-CLEANUP.md](reports/REPORT-R34-CLEANUP.md) | branch/PR/issue/cache cleanup execution |
| [reports/REPORT-R34-MAINTAINABILITY.md](reports/REPORT-R34-MAINTAINABILITY.md) | maintainability audit and P0 application |
| [reports/REPORT-R34-SOAK.md](reports/REPORT-R34-SOAK.md) | 60-minute device soak (stability, timers, canvas) |
| [reports/REPORT-R35-DEVICE-158.md](reports/REPORT-R35-DEVICE-158.md) | testbed validation of 158.0.8127.107 (install, gates, 2-min GUI smoke) |
| [reports/REPORT-R36-AUTOAPPROVE.md](reports/REPORT-R36-AUTOAPPROVE.md) | policy change (approval without device-test gate), auto-promotion, first auto-published pre-release |
| [reports/REPORT-R37-APT.md](reports/REPORT-R37-APT.md) | signed APT repo on GitHub Pages; `pkg install` verified on the testbed |
| [reports/REPORT-R39-APT-SYNC.md](reports/REPORT-R39-APT-SYNC.md) | APT auto-sync via `workflow_run` + idempotent skip; automatic path verified; testbed retired |
| [reports/REPORT-R40-PRIVACY.md](reports/REPORT-R40-PRIVACY.md) | sensitive-content audit: no tokens/keys; device serial/model redacted; maintenance-state branch cleaned |
| [reports/REPORT-R41-APT-METADATA.md](reports/REPORT-R41-APT-METADATA.md) | `pkg up` diagnosis: per-device repo setup + Packages VersionHash metadata fix (same-version upgrade loop) |
| [reports/REPORT-R42-AUTORETRY.md](reports/REPORT-R42-AUTORETRY.md) | blocked 159.0.8154.107 build: timeout root cause, refused retry while upstream mid-bump, escaped-log + timeout auto-retry fix |

## Latest state snapshot (as of Round 42, 2026-12-19)

* `main` = `02d16bd` (PR #69), branch protection requires `selftest`. Remote
  branches 2 (`main`, `maintenance-state`); 0 open PRs. Open issues: #12
  (operational tracker), #62 (cache warning: pool 8.4 GB, below the 9 GB prune
  threshold and 10 GB hard limit).
* **Validated baseline = 159.0.8154.58** (`maintenance-state:state.json`,
  auto-promoted 2026-12-13T17:20:13Z), signature `c0e778dd03ab56cf`, deb sha256
  `ac28bafe94a4f0b1958256bff492605e1db06e8c8868b63e015f698d68eaca42`, ci run
  `49116447493`; the auto-promotion note states no device test was executed.
* **Published pre-release**: `chromium-sandboxed-v159.0.8154.58`
  (2026-12-13T17:20:42Z), assets deb + SHA256SUMS + build-manifest; deb sha
  matches the validated state.
* **APT repository**: signed repo at
  `https://ytoaa.github.io/termux-chromium-sandbox/` (key
  `319FA67829EC72F866C1FFE2B16502EAD105DD3C`). Round 39 fixed auto-sync:
  `publish-apt.yml` triggers on the publisher's `workflow_run` (`release:
  published` from `GITHUB_TOKEN` is suppressed), only for a successful
  default-branch publisher run. Round 41 made the freshness check compare the
  generated `Packages` byte-for-byte with the live site and made `Packages`
  carry the deb control's apt VersionHash fields (`Installed-Size`, `Depends`,
  …); live `Packages` (558 B, sha `b0a2dbe1…`) is served for **159.0.8154.58**
  (`InRelease` sha `e93273d4…`, verifies with the repo key; isolated apt
  resolves Candidate 159.0.8154.58). The **main device** now has the repo
  key/source + 159 installed; `pkg update` merges the repo and installed
  version into one `*** 159.0.8154.58 500` node, `apt list --upgradable` is
  empty, and `pkg up` exits 0 with `0 upgraded`. No-op publish run
  `49644908607` skipped deploy after `site matches local Packages -> skip`.
* **Approval policy (2026-12-06)**: releases no longer wait for a manual device
  test; `port/auto_promote.py` promotes each verified build and
  `Publish Pre-release` publishes the pre-release after its ledger/artifact/
  integrity gates.
* **Testbed retired (2026-12-16)**: device tests are no longer part of the
  routine. Verification is the automated build/port gates. The last
  device-tested baseline is 158.0.8127.107
  ([REPORT-R35-DEVICE-158.md](reports/REPORT-R35-DEVICE-158.md), optional
  evidence, never a gate); `port/remote_gate.sh` stays optional tooling with
  coordinates only via `RG_*` env.
* **Privacy audit (2026-12-16, Round 40)**: no tokens/credentials/private-key
  bodies in HEAD, refs, history, messages, issues/PRs, releases or GitHub
  settings. A device serial and model names in docs were redacted; the
  `maintenance-state` branch tip was cleaned to only `maintenance/state.json`
  (blob unchanged). Residual old serial/coordinates remain in history, older
  release/archive tags and GitHub PR refs (non-credential; testbed retired).
  One generic model name stays in the T15-pinned `port/port.toml` audit string.
* **Auto-build status (2026-12-19, Round 42)**: issue #68 is open for
  `159.0.8154.107` (sig `dbd3636`), blocked after the 12-17 build hit the
  240-minute guard (RC=124) on a cold cache; the outcome job could not fetch the
  ANSI-escaped log and classified it `unknown`. An approved retry dispatch
  (`50445041917`) was refused with `upstream-recipe-not-ready`: upstream
  official stable and `chromium-host-tools` are **159.0.8154.112** (host bump
  `9f1df886`, 2026-12-18) while the `chromium` recipe is still
  **159.0.8154.107** (`07e117cc`, 2026-12-16). PR #69 fixed the log fetch
  (`--allow-escape-sequences`, ANSI strip, error-anchored excerpt) and added
  `exit code 124`/`maximum execution time` to the transient list so timeouts
  get the one-shot automatic retry. 12-18 warm run `50284615790` built
  159.0.8154.107 in ~100 min and warmed caches. Once upstream bumps the
  `chromium` recipe to 159.0.8154.112, the new signature is unblocked and the
  next daily maintenance run (or a dispatch) builds; after success the normal
  chain promotes/publishes and #68 can be closed as superseded.
* Known limits: historical-commit release targets require a
  `TCS_RELEASE_WORKFLOWS_TOKEN` secret (the stale one was deleted on
  2026-12-06); the 12/12 cold cache-warm build hit the 240-minute guard
  (RC=124) and self-recovered on the next build.
