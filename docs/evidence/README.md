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

## Latest state snapshot (as of Round 35)

* `main` = `c22be78`, branch protection requires `selftest`.
* Latest GREEN producer build: **158.0.8127.107** (run `47241534867`,
  `SCCACHE_PROFILE_BUILD_RC=0`, `PORT GATES PASS`); state records it as
  BUILD_VERIFIED_CANDIDATE. Release baseline (`validated`) is still
  `156.0.8078.47-4` — promotion is a separate, human-approved step.
* Daily Maintenance: 8 consecutive successes; recent runs decide
  `skip / identical-inputs-already-built` because the current upstream version
  is already built.
* Cache warm producer: `warm=yes` on 2026-12-05 (producer age 473 h) built
  158.0.8127.107 successfully — the previously unverified build path is now
  validated. `download-artifact` v7 validated in run `47241534867`.
* Cache pool: **5 entries / 5.35 GB** (newest sccache + two L4/depcache pins).
  `port/cache_prune.sh` now auto-prunes superseded generations and closes the
  `cache-budget` issue below 8 GB (ran and closed #46 in run `47623781956`).
* Open PR 0, open issue 1 (#12 operational tracker), **remote branches 2**:
  `main` (code, protected) and `maintenance-state` (bot-owned pipeline state).
  `r12-artifacts` was archived as tag `r34-archive/r12-artifacts-e70801a`.
* **158.0.8127.107 device-tested on 2026-12-06**: dpkg install PASS,
  device_gate PASS, bpf_evidence PASS (P2 proxy), 2-minute GUI smoke
  566 → 3,610 frames (~30 fps), 0 crash lines. See
  [reports/REPORT-R35-DEVICE-158.md](reports/REPORT-R35-DEVICE-158.md).
* Known limits: the Android 13 testbed kernel hides `Seccomp_filters`, so device
  gating uses the documented presence+mode proxy; the filter-count census and
  P2b causality remain deferred to the main device (kernel ≥ 6.1). Release
  promotion is still a human decision (validated baseline 156.0.8078.47-4).
