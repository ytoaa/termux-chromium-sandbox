# Evidence index (recent)

Full raw logs and device screenshots stay in the maintainer workspace
(`~/Project/chromium-evidence/`); the durable, reviewable parts are kept here so
the repository is self-explanatory without that workspace.

| file | content |
|---|---|
| [EVIDENCE-LEDGER.md](EVIDENCE-LEDGER.md) | round-by-round evidence ledger (R12 → R43) |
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
| [reports/REPORT-R43-112.md](reports/REPORT-R43-112.md) | 159.0.8154.112 auto-built (77 min), auto-promoted, pre-release published, APT deployed; main device on 112; #68 closed as superseded |

## Latest state snapshot (as of Round 43, 2026-12-21)

* `main` = `eb74c1d` (build source commit for 112; PR #69 `02d16bd` + PR #70
  docs), branch protection requires `selftest`. Remote branches 2 (`main`,
  `maintenance-state`); 0 open PRs. Open issues: #12 (operational tracker), #62
  (cache warning; latest comment 2026-12-20: pool 9 GB / 7 entries, 8 GB
  warning, 10 GB hard limit). Issue #68 closed as superseded (2026-12-21).
* **Validated baseline = 159.0.8154.112** (`maintenance-state:state.json`,
  auto-promoted 2026-12-20T06:39:12Z), signature `3a6260af1a6495ca`, deb sha256
  `6fd2eacf8309571998839345a82159522b4b2a6688347b02c5edb51137cf541a`, ci run
  `50585401444`; the auto-promotion note states no device test was executed.
* **Published pre-release**: `chromium-sandboxed-v159.0.8154.112`
  (2026-12-20T06:39:59Z), assets deb (163,563,172 B) + SHA256SUMS +
  build-manifest (source commit `eb74c1d`, termux sha `6fdeea4a…`, signature
  `3a6260af1a6495ca`); deb sha matches the validated state.
* **APT repository**: signed repo at
  `https://ytoaa.github.io/termux-chromium-sandbox/` (key
  `319FA67829EC72F866C1FFE2B16502EAD105DD3C`). Automatic sync chain:
  `publish-apt.yml` triggers on the publisher's `workflow_run`; the freshness
  check compares the generated `Packages` byte-for-byte with the live site, and
  `Packages` carries the deb control's apt VersionHash fields (Round 41). Live
  site now serves **159.0.8154.112**: `Packages` 560 B sha256
  `52db4f92ff7172aba28094c68e00f775d9961b7bfb1246ded8d5a05173726899`,
  `InRelease` Date 2026-12-20T06:40:23Z (deploy run `50592309077`), deb sha
  `6fd2eacf…`. A no-op run `50738961056` (12-21) logged `site matches local
  Packages -> skip` and skipped deploy. The **main device** has the repo
  key/source and **159.0.8154.112** installed; `apt-cache policy` shows one
  `*** 159.0.8154.112 500` node (repo 500 + dpkg status 100),
  `apt list --upgradable` is empty, `chromium-sandboxed --version` →
  `Chromium 159.0.8154.112`.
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
* **Auto-build status (2026-12-21, Round 43)**: the 107 block (#68) is closed as
  superseded. Upstream Termux PR #34404 merged 2026-12-19T18:27:32Z and the
  12-20 daily run `50585401444` built **159.0.8154.112** automatically
  (`new-upstream-version`, 05:21:50→06:38:56Z = 77 min), auto-promoted at
  06:39:12Z, published as `chromium-sandboxed-v159.0.8154.112` at 06:39:59Z and
  deployed to the APT site (InRelease 06:40:23Z). 12-21 daily
  `50738880753` skipped `identical-inputs-already-built`; Publish Pre-release
  and Publish APT were no-ops (`site matches`, deploy skipped). Cache warm
  12-20 `50615622627` ran `warm=yes`. The old blocked entry `dbd3636` stays in
  `maintenance/state.json` as history only and is inert for the new signature
  `3a6260af1a6495ca`. Current open issues: #62 (cache pool 9 GB / 7 entries),
  #12.
* Known limits: historical-commit release targets require a
  `TCS_RELEASE_WORKFLOWS_TOKEN` secret (the stale one was deleted on
  2026-12-06); the 12/12 cold cache-warm build hit the 240-minute guard
  (RC=124) and self-recovered on the next build; the R42 timeout auto-retry fix
  (`--allow-escape-sequences` + error-anchored excerpt + `exit code 124` as
  transient) is in place but was not exercised by the 112 build (completed in
  77 min). The release body/manifest line `Validated Promotion: NOT APPLICABLE`
  is build-time publisher metadata; the `AUTO-PROMOTED` state note is
  authoritative.
