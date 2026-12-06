# Evidence index (recent)

Full raw logs and device screenshots stay in the maintainer workspace
(`~/Project/chromium-evidence/`); the durable, reviewable parts are kept here so
the repository is self-explanatory without that workspace.

| file | content |
|---|---|
| [EVIDENCE-LEDGER.md](EVIDENCE-LEDGER.md) | round-by-round evidence ledger (R12 → R34) |
| [reports/REPORT-R32-DEVICE-MATRIX.md](reports/REPORT-R32-DEVICE-MATRIX.md) | 157 device matrix: root causes, fixes, testbed PASS with measurement limits |
| [reports/REPORT-R33-UPSTREAM157-R8.md](reports/REPORT-R33-UPSTREAM157-R8.md) | upstream-157 R8 shape fix, cold/warm measured builds, artifact identity |
| [reports/REPORT-R34-CLEANUP.md](reports/REPORT-R34-CLEANUP.md) | branch/PR/issue/cache cleanup execution |
| [reports/REPORT-R34-MAINTAINABILITY.md](reports/REPORT-R34-MAINTAINABILITY.md) | maintainability audit and P0 application |
| [reports/REPORT-R34-SOAK.md](reports/REPORT-R34-SOAK.md) | 60-minute device soak (stability, timers, canvas) |
| [reports/REPORT-R35-DEVICE-158.md](reports/REPORT-R35-DEVICE-158.md) | testbed validation of 158.0.8127.107 (install, gates, 2-min GUI smoke) |
| [reports/REPORT-R36-AUTOAPPROVE.md](reports/REPORT-R36-AUTOAPPROVE.md) | policy change (approval without device-test gate), auto-promotion, first auto-published pre-release |
| [reports/REPORT-R37-APT.md](reports/REPORT-R37-APT.md) | signed APT repo on GitHub Pages; `pkg install` verified on the testbed |

## Latest state snapshot (as of Round 36)

* `main` = `9cfeaf9`, branch protection requires `selftest`. Remote branches 2
  (`main`, `maintenance-state`).
* **Validated baseline = 158.0.8127.107** (`maintenance-state:state.json`),
  signature `9f848a6bc2478890`, deb sha256
  `0d3150debcb80b01fb2de4ff7c9af41a906453cd1204487a5d178fe9955328ee`.
* **Published pre-release**: `chromium-sandboxed-v158.0.8127.107`
  (2026-12-06T09:54:21Z), assets deb + SHA256SUMS + build-manifest; deb is
  byte-identical to the R35 device-tested artifact.
* **APT repository (2026-12-07)**: signed repo on GitHub Pages
  (`https://ytoaa.github.io/termux-chromium-sandbox/`, key
  `319FA67829EC72F866C1FFE2B16502EAD105DD3C`), deployed from an Actions artifact
  because the 164 MB deb exceeds the 100 MB git limit. Testbed verified:
  `pkg update` → `pkg install chromium-sandboxed` (158.0.8127.107) →
  `chromium-sandboxed --version` → `BPF EVIDENCE GATE: PASS`. Refreshed
  automatically on every published release.
* **Approval policy (2026-12-06)**: releases no longer wait for a manual device
  test. `port/auto_promote.py` promotes each verified build automatically, and
  the `Publish Pre-release` workflow is enabled — every successful build on
  `main` publishes a pre-release after ledger/artifact/integrity gates.
  Device tests are optional evidence, never a gate; the auto-promotion note
  states explicitly when no device test was executed.
* Device evidence for 158 remains available (install PASS, gates PASS,
  2-min GUI smoke 566 → 3,610 frames) — optional, not a gate.
* Known limits: testbed kernel hides `Seccomp_filters` (proxy criteria);
  historical-commit release targets require a `TCS_RELEASE_WORKFLOWS_TOKEN`
  secret (the stale one was deleted on 2026-12-06).
