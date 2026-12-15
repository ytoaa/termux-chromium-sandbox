# Evidence index (recent)

Full raw logs and device screenshots stay in the maintainer workspace
(`~/Project/chromium-evidence/`); the durable, reviewable parts are kept here so
the repository is self-explanatory without that workspace.

| file | content |
|---|---|
| [EVIDENCE-LEDGER.md](EVIDENCE-LEDGER.md) | round-by-round evidence ledger (R12 → R39) |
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

## Latest state snapshot (as of Round 39, 2026-12-16)

* `main` = `f9c1c25` (PR #63), branch protection requires `selftest`. Remote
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
  default-branch publisher run, and skips when the live site already serves the
  release (Version+SHA256 match). Live site serves **159.0.8154.58**
  (`Packages` sha `8ebd67fd…` matches `InRelease`), `InRelease`/`Release.gpg`
  verify with the repo key, and an isolated local `apt-get update` resolves
  Candidate 159.0.8154.58.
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
* Known limits: historical-commit release targets require a
  `TCS_RELEASE_WORKFLOWS_TOKEN` secret (the stale one was deleted on
  2026-12-06); the 12/12 cold cache-warm build hit the 240-minute guard
  (RC=124) and self-recovered on the next build.
