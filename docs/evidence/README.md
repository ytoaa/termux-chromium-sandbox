# Evidence index (recent)

Full raw logs and device screenshots stay in the maintainer workspace
(`~/Project/chromium-evidence/`); the durable, reviewable parts are kept here so
the repository is self-explanatory without that workspace.

| file | content |
|---|---|
| [EVIDENCE-LEDGER.md](EVIDENCE-LEDGER.md) | round-by-round evidence ledger (R12 → R44) |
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
| [reports/REPORT-R44-GPU-GETRLIMIT.md](reports/REPORT-R44-GPU-GETRLIMIT.md) | GPU-process seccomp SIGSYS on raw `getrlimit(RLIMIT_NOFILE)` (`nr=0xa3 arg1=0x7`) incident, R13 allow in `GpuProcessPolicy`, isolated-profile repro RUN=3/4/5/6/7, 159.0.8154.112-2 build/release/APT and post-fix verification |

## Latest state snapshot (as of Round 44, 2026-12-22)

* `main` = `40abb4e` (merge of PR #74 audit wording fix; PR #73 `be6baaf` is
  the R13 code merge; build source for `159.0.8154.112-2`), branch protection
  requires `selftest`. Remote branches 2 (`main`, `maintenance-state`); 0 open
  PRs. Open issues: #12 (operational tracker), #62 (cache warning; latest
  comment 2026-12-20: pool 9 GB / 7 entries, 8 GB warning, 10 GB hard limit),
  #72 (R13 incident; `[PENDING: closed after post-fix verification]`). Issue
  #68 closed as superseded (2026-12-21).
* **Validated baseline = 159.0.8154.112-2** (`maintenance-state:state.json`,
  auto-promoted `[PENDING]`), signature `cfdec91b9ed0e1ed`, deb sha256
  `[PENDING]`, ci run `50887788032`; the auto-promotion note states no device
  test was executed.
* **Published pre-release**: `chromium-sandboxed-v159.0.8154.112-2`
  (`[PENDING: published time]`), assets deb (`[PENDING: size]`, sha
  `[PENDING]`) + SHA256SUMS + build-manifest (source commit `[PENDING]`,
  termux sha `eccc43a0…`, signature `cfdec91b9ed0e1ed`); deb sha matches the
  validated state.
* **APT repository**: signed repo at
  `https://ytoaa.github.io/termux-chromium-sandbox/` (key
  `319FA67829EC72F866C1FFE2B16502EAD105DD3C`). Automatic sync chain:
  `publish-apt.yml` triggers on the publisher's `workflow_run`; the freshness
  check compares the generated `Packages` byte-for-byte with the live site, and
  `Packages` carries the deb control's apt VersionHash fields (Round 41). Live
  site now serves **159.0.8154.112**: `Packages` 560 B sha256
  `52db4f92ff7172aba28094c68e00f775d9961b7bfb1246ded8d5a05173726899`,
  `InRelease` Date `[PENDING]` (deploy run `[PENDING]`), deb sha `[PENDING]`.
  The **main device** has the repo key/source and **159.0.8154.112-2**
  installed (`[PENDING: apt-cache policy / --version]`); `apt list
  --upgradable` is empty.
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
* **Auto-build status (2026-12-22, Round 44)**: the GPU getrlimit incident
  (#72) is fixed by R13 (PR #73 `be6baaf`) + audit wording correction (PR #74
  `40abb4e`). Build attempt 1 run `50882995791` (19:40:37Z on `be6baaf`,
  target `159.0.8154.112-2`, signature `cd56c809…`) was intentionally
  cancelled at 19:54:50Z so the validated build matches corrected main; state
  stayed at `159.0.8154.112` and no candidate/issue was created. Attempt 2 run
  **`50887788032`** (dispatched 20:06:32Z on `40abb4e`): decide
  `inputs-changed-revision-build`, signature `cfdec91b9ed0e1ed`, build
  `[PENDING: 20:08:08→end]`, outcome/auto-promotion `[PENDING]`, release
  `[PENDING]`, APT `[PENDING]`. R44 repro evidence: `chromium-evidence/r44/`.
  Current open issues: #62 (cache pool 9 GB / 7 entries), #12 (plus #72 until
  post-fix verification).
* Known limits: historical-commit release targets require a
  `TCS_RELEASE_WORKFLOWS_TOKEN` secret (the stale one was deleted on
  2026-12-06); the 12/12 cold cache-warm build hit the 240-minute guard
  (RC=124) and self-recovered on the next build; the R42 timeout auto-retry fix
  (`--allow-escape-sequences` + error-anchored excerpt + `exit code 124` as
  transient) is in place but was not exercised by the 112 build (completed in
  77 min). The release body/manifest line `Validated Promotion: NOT APPLICABLE`
  is build-time publisher metadata; the `AUTO-PROMOTED` state note is
  authoritative.
