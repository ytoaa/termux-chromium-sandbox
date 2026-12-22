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

* `main` includes the R44 docs merges `10b6278` (PR #75) and `8a67f85`
  (PR #76); the **build source commit for `159.0.8154.112-2` is `40abb4e`**
  (merge of PR #74 audit wording fix; PR #73 `be6baaf` is the R13 code
  merge); branch protection requires `selftest`. Remote branches 2 (`main`, `maintenance-state`); 0 open
  PRs. Open issues: #12 (operational tracker), #62 (cache warning; latest
  comment 2026-12-20: pool 9 GB / 7 entries, 8 GB warning, 10 GB hard limit),
  #72 (R13 incident; closed 2026-12-22 with fix/build/install/post-fix
  verification evidence). Issue
  #68 closed as superseded (2026-12-21).
* **Validated baseline = 159.0.8154.112-2** (`maintenance-state:state.json`,
  auto-promoted **2026-12-21T20:52:11Z**), signature `cfdec91b9ed0e1ed`, deb
  sha256 `4da6bd8a490940f7d8ae239aebba22727e99648a841321e0d2df53f8b31ecd81`,
  ci run `50887788032`; the auto-promotion note states no device test was
  executed.
* **Published pre-release**: `chromium-sandboxed-v159.0.8154.112-2`
  (published **2026-12-21T20:53:43Z**, run `50896427998`), assets deb
  (163,552,568 B, sha `4da6bd8a…`) + `SHA256SUMS.txt` (200 B) +
  `build-manifest.json` (1,058 B; source commit
  `40abb4ec8eb7faaa65afdb7617b4514d0e399fef`, termux sha `eccc43a0…`,
  signature `cfdec91b9ed0e1ed`); deb sha matches the validated state; body
  CI VERIFIED — DEVICE NOT VERIFIED.
* **APT repository**: signed repo at
  `https://ytoaa.github.io/termux-chromium-sandbox/` (key
  `319FA67829EC72F866C1FFE2B16502EAD105DD3C`). Automatic sync chain:
  `publish-apt.yml` triggers on the publisher's `workflow_run`; the freshness
  check compares the generated `Packages` byte-for-byte with the live site, and
  `Packages` carries the deb control's apt VersionHash fields (Round 41). Live
  site now serves **159.0.8154.112-2**: `Packages` 564 B sha256
  `8368f32ac2c05a9049896b3f51883fc90708693de7480a3567138257779fbccc`,
  `Packages.gz` 400 B sha `badedf65…`, `InRelease` Date
  **2026-12-21T20:54:25Z** (deploy run `50896709369`), `Installed-Size:
  668900`, deb sha `4da6bd8a…`. A follow-up skip run `50897923227` (21:00:21Z)
  logged `site matches local Packages -> skip` (Publish APT `50898093421`
  no-op) and Publish Pre-release `50897999057` no-op (`SKIP_REMAIN=true`).
  The **main device** has the repo key/source and **159.0.8154.112-2**
  installed (2026-12-22 05:57 KST; `apt-cache policy` single
  `*** 159.0.8154.112-2 500` node, `apt list --upgradable` has no chromium
  entry, `chromium-sandboxed --version` → `Chromium 159.0.8154.112`, binary
  contains `Termux seccomp-only r13-gpu-rlimit: getrlimit allow active`); the
  old live browser (pid 20795, old mapping) was closed gracefully at 14:14 KST
  and the real-profile browser was relaunched on `-2` (normal-mode browser
  28997, exe inode 2184720; Bitwarden popup restored).
* **Post-fix isolated-profile verification (R44, 2026-12-22 06:05 KST):** fast
  RUN=5-style run in `gpu-repro/postfix/`: initial GPU child **32711**
  (`Seccomp_filters: 2`, single-threaded) stayed alive with unchanged PID
  through the last-alive sample 06:11:23 el=379 s / **274,950 page frames**
  (pre-fix RUN=5 died at +48.77 s / ~29–33k frames; ≈7.8× death time, ≈8×
  page frames); **0** `seccomp-sigsys`/`nr=0xa3 arg1=0x7`/
  `sigsys_handlers.cc:**CRASHING**`/`GPU process exited unexpectedly`/
  `GPU process isn't usable` lines; 0 pending dumps; R13 VLOG marker captured
  in the GPU child (`bpf_gpu_policy_linux.cc:144`, 2 lines at 06:05:05, plus 2
  from the on-device-model utility child which also evaluates
  `GpuProcessPolicy`); window crops at 06:09:06 differ by 23,759/159,874 px
  (14.9%, `compare -metric AE`=10,910.2) while the title counter advanced
  161,070→178,740. Evidence: `chromium-evidence/r44/postfix-verify/` +
  `postfix-natural/` (natural RUN=6-style: launch 06:12:48 KST; initial GPU
  **425** filters=2 alive through acceptance 06:24:57 el=729 s / 21,810 page
  frames and stop 06:25:12 el=744 s / 22,290, vs pre-fix +601.3 s death; 0
  dumps, 0 forbidden lines, end-crop AE=6,973.87, threshold diff 10.7%);
  report
  [REPORT-R44-GPU-GETRLIMIT.md](reports/REPORT-R44-GPU-GETRLIMIT.md).
* **추가 post-fix 테스트 (사용자 요청, 2026-12-22 06:47–07:09 KST)**: 업그레이드
  멱등성(`apt-get update` + `--only-upgrade chromium-sandboxed` → 0 upgraded/0
  newly installed; dpkg/apt-cache/upgradable 불변); default-GL smoke(초기 GPU
  30808 `filters=1`, 2,280 page frames@121 s, EGL 오류 2,692줄(정상 GL 경로),
  0 dump; 크롭 AE=9,591.7 / 14.5% diff); 인시던트형 2창 자연 모드(단일 browser
  22115, 30 fps 창 2개, 초기 GPU 22152 `filters=2` 생존, acceptance el=953 s
  A=28,470/B=28,320 합계 56,790 > 3×18,000, 0 dump/금지 로그; 크롭 A diff
  13.4% AE=10,018.8, B diff 12.5% AE=7,996.08). 증거:
  `chromium-evidence/r44/postfix-verify/default-gl-smoke/`, `two-window-incident/`.
* **Actual-profile restart verification (사용자 요청, 2026-12-22 14:14–14:22 KST)**:
  old live browser 20795 closed with SIGTERM (exited 2 s; pending stayed 22; no
  dump); incident-mode real-profile run (browser 8403, `--use-gl=disabled` +
  unthrottled; initial GPU 8454 `Seccomp_filters: 2`; R13 VLOG 2 lines at
  14:14:26; Bitwarden Profile 21 popup rendered (vault-locked); `GPU-REPRO-RESTART`
  101,790 page frames@el=175 s; 0 forbidden lines/dumps; anim crop AE=10,629.5
  (0.0217089)/diff 23,629/489,636 px (4.8%); Bitwarden crop diff 0); normal-mode
  relaunch (browser 28997, exe inode 2184720; GPU 29036 `filters=1`; Bitwarden
  restored at 191,105 609×804; 0 forbidden/dumps; pending 22; settings mtime
  1797916894) left running for the user. Evidence:
  `chromium-evidence/r44/actual-profile-restart/`.
* **Login-window re-test (사용자 요청, 2026-12-22 14:48–14:56 KST)**: normal browser
  28997 closed (SIGTERM; 2 s; pending 22; no dump); incident-mode real-profile
  run: browser 25838 (`-2`, inode 2184720, `--use-gl=disabled` + unthrottled),
  one browser process with three windows — Bitwarden popup (15,40 609×804),
  **Profile 18 login window** (`--profile-directory=Profile 18 --new-window
  https://accounts.google.com/` → `Google 계정 - Chromium`, 1255,40 650×860,
  `myaccount.google.com`; restore bubble dismissed), `GPU-REPRO-RESTART` anim
  window (640,40 609×804); initial GPU 25886 `Seccomp_filters: 2`; R13 VLOG 2
  lines (14:48:50.140817/141757); anim 51,600@14:51:05 → 91,290@14:52:20 →
  111,210@14:52:58 → **131,340@14:53:36** (monitor el=150 s; browser el≈286 s) →
  180,540→184,200@14:54; 0 forbidden/pending dump, pending 22; 3 s crops: anim
  AE=10,036.2 (0.0204973)/diff 23,597/489,636 px (4.8%)/bbox 252×317+18+9,
  Bitwarden diff 0, login window diff 0. Normal-mode relaunch: browser 15904
  (`-2`), 16 Chromium procs, Bitwarden (15,40) + Profile 18 login window
  (1255,40, `Google 계정 - Chromium`, no restore bubble) restored, GPU 15938
  `Seccomp_filters: 1` (default GL; R13 not applicable), 0 forbidden/dumps,
  pending 22, settings mtime 1797918940; Bitwarden still locked; auto-login
  (`auto-login.py`/`login-one.sh`) not run (state stayed `blocked` Profile 18,
  02:41:41); both windows left open, browser running. Evidence:
  `chromium-evidence/r44/actual-profile-restart/login-window-test/` (account
  name/email/avatar and Bitwarden email/vault host redacted).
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
  **20:08:08→20:51:57Z = 43 min 49 s**, auto-promotion **20:52:11Z**, release
  **20:53:43Z**, APT deploy **20:54:25Z** (`InRelease` Date), idempotent skip
  run `50897923227` (21:00:21Z) with Publish Pre-release/APT no-ops. R44 repro
  evidence: `chromium-evidence/r44/`. Current open issues: #62 (cache pool
  9 GB / 7 entries), #12 (plus #72 until post-fix verification).
* Known limits: historical-commit release targets require a
  `TCS_RELEASE_WORKFLOWS_TOKEN` secret (the stale one was deleted on
  2026-12-06); the 12/12 cold cache-warm build hit the 240-minute guard
  (RC=124) and self-recovered on the next build; the R42 timeout auto-retry fix
  (`--allow-escape-sequences` + error-anchored excerpt + `exit code 124` as
  transient) is in place but was not exercised by the 112 build (completed in
  77 min). The release body/manifest line `Validated Promotion: NOT APPLICABLE`
  is build-time publisher metadata; the `AUTO-PROMOTED` state note is
  authoritative.
