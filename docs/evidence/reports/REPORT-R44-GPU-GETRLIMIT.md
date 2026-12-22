# REPORT-R44 — GPU process seccomp SIGSYS on getrlimit(RLIMIT_NOFILE): R13 fix, 159.0.8154.112-2 (2026-12-22)

## Trigger

Main-device incident on **2026-12-22 01:57–02:39 KST** with Chromium
`159.0.8154.112` (Termux X11 `:0`). The GPU process repeatedly died with a
crashpad `seccomp-sigsys` annotation:

```
ptype=gpu-process (GpuMain, crash thread VizCompositorThread)
seccomp-sigsys nr=0xa3 arg1=0x7 arg2=0x... arg3=0x18 arg4=0x...
--use-gl=disabled
--gpu-recent-crash-count=1|2|3
```

`0xa3` (163) is raw `getrlimit` on aarch64 and `arg1=0x7` is
`RLIMIT_NOFILE`. After the 02:39 GPU-process death the browser emitted its own
fallback fatal:

```
FATAL:./../src/content/browser/gpu/gpu_data_manager_impl_private.cc:387]
GPU process isn't usable. Goodbye.
```

at 02:39:48.780 and exited, closing the Profile 18 login window and the
Profile 21 Bitwarden popout; the automation logged `window disappeared`
(02:39:52) and `blocked` (02:41:41, exit code 4). It was not an
application-level close or kill.

Evidence: incident report + five minidumps copied to `chromium-evidence/r44/`
(`REPORT-INCIDENT-GPU-CRASH.md`, four GPU dumps and one browser dump). GPU
dumps are at 01:57 (`a8147080…`, count 3), 02:30 (`ee00800e…`, count 1),
02:35 (`f6c17162…`, count 1) and 02:39 (`c9689ae0…`, count 2); browser dump
`a45186f8…` (pid 32031) is `LOG_FATAL` at `gpu_data_manager_impl_private.cc:387`.
An independent read-only audit (2026-12-22) decoded the minidump exception
codes and confirmed the filter/policy identity (verdict **CONFIRMED**; see
below).

## Root cause

* **Syscall / filter.** `seccomp-sigsys` is Chromium's crash key
  (`sandbox/linux/seccomp-bpf-helpers/sigsys_handlers.cc`
  `PrintAndSetSeccompCrashKey`: `nr=0x%x arg1=…arg4=…`). The GPU dump exception
  is the deliberate SIGSEGV at the generic `CrashSIGSYS_Handler` fault address
  `nr | (args[0]&0xff)<<12 | (args[1]&0xff)<<20` (`0x30070a3` /
  `0xc0070a3`), so the trap is the generic `CrashSIGSYS` path, not prlimit64
  (nr 0x105), not a specialized handler, and not the Android app seccomp
  allowlist (bionic `SYSCALLS.TXT` includes `getrlimit` and it is not in the
  app blocklist).
* **Which policy.** Chromium 159 `sandbox/policy/linux/bpf_gpu_policy_linux.cc`
  (`GpuProcessPolicy`) handles `__NR_prlimit64` (`RestrictPrlimit64`) but has
  **no `getrlimit` arm**. `getrlimit` falls through to `BPFBasePolicy` →
  Linux `BaselinePolicy`, where `SyscallSets::IsGlobalProcessEnvironment`
  (`syscall_sets.cc:834 case __NR_getrlimit`) is in `IsBaselinePolicyWatched`
  → `CrashSIGSYS()`. `--gpu-recent-crash-count` is appended only for
  `GPU_PROCESS_KIND_SANDBOXED` (`gpu_process_host.cc:1375-1377`); the dumps have
  no `--disable-gpu-sandbox`/`--no-sandbox`.
* **Why bionic only.** On glibc Linux `getrlimit()` is routed through
  `prlimit64` (allowed by `RestrictPrlimit64`), so upstream Linux GPU processes
  do not hit this. On **bionic lp64** `getrlimit` is a raw syscall stub
  (AOSP `libc/SYSCALLS.TXT`: `getrlimit|getrlimit64(int, struct rlimit*) lp64`),
  i.e. raw `__NR_getrlimit` = 163 = `0xa3`.
* **Post-BPF caller.** `components/viz/service/display/display.cc`
  `Display::DrawAndSwap` calls `RecordFDUsageUMA()`; every
  `60*60*5 = 18,000` DrawAndSwap calls it runs `GatherFDStats`
  (`components/viz/common/viz_utils.cc`) → `getrlimit(RLIMIT_NOFILE)` (then
  `poll`, which on bionic aarch64 is `__ppoll` — allowed). `content/gpu/gpu_main.cc`
  lines ~579-591 `base::GetMaxFds()` / `base::IncreaseFdLimitTo()` run **before**
  `InitializeSandbox` at line 593, so those are pre-BPF and not the crash site.
  No other post-BPF `RLIMIT_NOFILE` caller exists in the GPU process.
* **Frame-driven, not wall-clock.** Incident GPU-process lifetimes from
  minidump `MiscInfo` (`process_create_time` → crash): 01:57 dump launched
  00:44:05 (**4376 s**, `--gpu-recent-crash-count=3` stale from the prior GL
  mode; first counted crash in `DISPLAY_COMPOSITOR` mode), 02:30 dump launched
  01:57:01 (**2030 s**), 02:35 launched 02:30:51 (**268 s**), 02:39 launched
  02:35:19 (**269 s**). Only the last two match 18,000 DrawAndSwap calls at
  ~67 fps; earlier averages were 4.1/8.9 DrawAndSwap/s (sparse/throttled frame
  production). The counter advances only when `DrawAndSwap` actually runs.
* **Browser fatal = 3rd counted crash, not "two deaths".** Linux
  `GpuProcessHost::GetFallbackCrashLimit()` is **3**
  (`gpu_process_host.cc:1450-1474`; Android 3/6, ChromeOS 6). The 02:39 dump
  was launched with `--gpu-recent-crash-count=2` (two prior crashes): the 02:30
  crash was forgiven under the 10-minute `DISPLAY_COMPOSITOR` window (count
  trace: 02:30 forgiven; 02:35 1→2; 02:39 2→3). Its death incremented to
  **3 == limit** → `FallBackToNextGpuModeDueToCrash()` →
  `FallBackToNextGpuMode()`; `DISPLAY_COMPOSITOR` is the last fallback mode →
  empty fallback → `IntentionallyCrashBrowserForUnusableGpuProcess()`
  (`gpu_data_manager_impl_private.cc:1643`, `386-387`) → `LOG(FATAL)`
  `GPU process isn't usable. Goodbye.`
* **Why the incident GPU process had BPF while normal runs do not.**
  `SandboxLinux::InitializeSandbox()` (`sandbox_linux.cc:347-407`) skips
  seccomp-BPF **non-fatally** for the GPU process when init is multi-threaded
  (GL driver threads; no `--gpu-sandbox-failures-fatal`), returning before
  `StartSeccompBPF`: default-GL GPU children have `Seccomp_filters: 1` (Android
  app baseline only) and never hit this trap. `--use-gl=disabled` is
  `gl::kGLImplementationDisabledName`, emitted by
  `GpuDataManagerImplPrivate::AppendGpuCommandLine`
  (`gpu_data_manager_impl_private.cc:1255-1278`) when `gpu_mode_` is disabled /
  software compositing (`DISPLAY_COMPOSITOR`); it is a Chromium fallback mode,
  not an automation flag (the browser dump cmdline has no `--use-gl` /
  `--disable-gpu`). With GL disabled there is no GL/Vulkan driver init, so
  `StartSandboxLinux` stops watchdog/trace threads and the init is
  single-threaded → `GpuProcessPolicy` is installed (`Seccomp_filters: 2`) and
  the R13 trap fires. R12's "GPU never engages BPF on device" note was true
  only for the multi-threaded default-GL init observed then; it is false for
  the `DISPLAY_COMPOSITOR` incident mode (corrected in `ROUNDS.md` R12 and
  `port/REGRESSION.md`).
* **Policy comparison.** Upstream `BaselinePolicyAndroid` allows `getrlimit`
  unconditionally; `GpuProcessPolicyAndroid` defaults to Allow; the Linux
  renderer/utility/service/cdm/print-compositor policies explicitly allow
  `__NR_getrlimit`; audio/network/hardware-video policies have no arm and fall
  through to baseline; only `GpuProcessPolicy` lacked it for the incident
  mode — the same `os=linux`-on-bionic blind-spot class as R3 (prctl PAC), R9a
  (SO_DOMAIN) and R12 (set_tid_address).

## Reproduction on the main device (isolated profile)

All runs used a dedicated `--user-data-dir` + `BREAKPAD_DUMP_LOCATION` under
`gpu-repro/` (never the user's `~/.config/chromium-sandboxed` profile, never the
live user browser pid 20795), a local `anim.html` (rAF canvas animation), and
`DISPLAY=:0`. Evidence: `chromium-evidence/r44/REPRO-FILTER-CENSUS.md` and
`repro-*` copies; raw runs under `gpu-repro/`.

| run | flags | GPU child (`Seccomp_filters`) | frames / duration | outcome |
|---|---|---|---|---|
| RUN=3 | default GL | 11484 (**1**) | 29,070 page frames / 25.5 min (~16-22 fps) | no dump, no fatal |
| RUN=4 | default GL + `--disable-frame-rate-limit --disable-gpu-vsync` | 829 (**1**) | 256,590 page frames / 600 s (~380-590 fps) | no dump, no fatal |
| RUN=5 | `--use-gl=disabled --disable-frame-rate-limit --disable-gpu-vsync` | 25743 (**2**) | crash #1 at +48.77 s; relaunch 28876 (**2**) alive 44 min | **getrlimit SIGSYS #1**; no fatal (window stopped compositing → no further DrawAndSwap → 18,000 unreachable) |
| RUN=6 | `--use-gl=disabled` (natural, 30.0 fps) | 26860 (**2**) | crash #1 at +601.3 s (≈18,000th DrawAndSwap); crash #2 +600.98 s later (launch count=1); relaunch 22445 (**2**) | **two getrlimit SIGSYS dumps** (`3defb9f3…`, `7dae2388…`); no fatal (601 s ≈ 10-min `DISPLAY_COMPOSITOR` forgive window resets the count) |
| RUN=7 | `--disable-gpu --disable-software-rasterizer --disable-frame-rate-limit --disable-gpu-vsync` | 15021 (**2**) | crash #1 at +79.96 s; relaunch 19072 (**2**) alive >12 min | **getrlimit SIGSYS #1**; window pixel-frozen after crash; no fatal |

RUN=5 detail: launch 04:38:12 KST; GPU child 25743 had `Seccomp_filters: 2`;
crash at 04:39:00.766 (+48.77 s) — dump
`gpu-repro/run5/breakpad/pending/fb8a2aca-9de5-4067-b74e-711ef53fce03.dmp`
(96,576 B): `ptype=gpu-process`, `GpuMain`,
`seccomp-sigsys nr=0xa3 arg1=0x7 arg2=0x70f3b37c50 arg3=0x18 arg4=0xb27ad723b9`,
`--use-gl=disabled`, `--gpu-recent-crash-count=0`; log lines
`sigsys_handlers.cc:**CRASHING**:seccomp-bpf failure in syscall nr=0xa3
arg1=0x7 …` and `gpu_process_host.cc:1034 GPU process exited unexpectedly:
exit_code=11` at 04:39:00.785821. After the crash the browser relaunched GPU
child 28876 (`Seccomp_filters: 2`, `VizCompositorTh`) and the browser stayed
alive; the window **stopped compositing** (last HUD frame count 33,316; root
crops pixel-identical) although rAF kept running to f≈1.49M — the relaunched
GPU still issues BeginFrames but no further `DrawAndSwap` happens, so the
18,000 counter is unreachable and no 2nd/3rd crash or fatal can occur with the
unthrottled flags.

RUN=6 detail (`--use-gl=disabled`, natural 30 fps): launch 04:59:37.150,
browser 26816, GPU 26860 (`Seccomp_filters: 2`); crash #1 at 05:09:38.458
(+601.3 s, ≈18,000 page frames) with count=0 —
`repro-run6-7/run6/3defb9f3-5c79-47b5-a1c0-10a6549518dd.dmp`; the window
recovered (HUD frames 22,033, 30 fps) and the relaunched GPU 16269
(`filters=2`) crashed **again** 600.976 s later at 05:19:39.434 with count=1 —
`7dae2388-5719-428c-b9c3-d00dd07431d8.dmp` (`nr=0xa3 arg1=0x7`). No fatal:
the 601 s gap is ≈ the 10-minute `DISPLAY_COMPOSITOR` forgive window, so the
count is forgiven back to 1 instead of reaching 3; at 30 fps the 3-counted-crash
window is unreachable. RUN=7 (`--disable-gpu --disable-software-rasterizer`,
forced `DISPLAY_COMPOSITOR`): launch 05:09:16, GPU 15021 (`filters=2`), crash
#1 at 05:10:35.962 (+79.96 s, count=0, dump `4a921b58…`); relaunched GPU 19072
alive >12 min; window pixel-frozen (rAF f=425,610), same post-crash stop.

RUN=5/RUN=6/RUN=7 therefore reproduce the GPU-process getrlimit SIGSYS twice
independently (RUN=5/7 fast, RUN=6 natural) and RUN=6 confirms the
18,000-DrawAndSwap trigger with a second crash at the same ~601 s cadence. The
browser fatal was **not captured in isolation** — unthrottled runs freeze
compositing after crash #1, and natural 30 fps runs have every crash forgiven
by the 10-min window; the incident's ~268 s spacing (≈67/s, possibly two
animating windows or a higher refresh) kept 3 counted crashes inside the
window. The fatal mechanism is established from Chromium source + the
incident's count trace above.

The negative controls (RUN=3/RUN=4) and RUN=5 together pin the mechanism:
default-GL GPU init is multi-threaded → BPF skipped (`filters=1`) → no trap;
`--use-gl=disabled` (`DISPLAY_COMPOSITOR`) init is single-threaded → BPF
installed (`filters=2`) → `getrlimit` trap after 18,000 DrawAndSwap calls.

## Fix R13 (PR #73 + audit follow-up PR #74)

`port/chromium_sandbox_port.py` adds `R13_MARKER =
"Termux seccomp-only r13-gpu-rlimit:"`, a `__BIONIC__`-guarded
`base/logging.h` include (marker comment) and, in
`GpuProcessPolicy::EvaluateSyscall` after
`case __NR_prlimit64: return RestrictPrlimit64(GetPolicyPid());` and before
`case __NR_memfd_create:`, exactly one read-only arm:

```cpp
#if defined(__BIONIC__)
    // Termux seccomp-only r13-gpu-rlimit: ... (comment)
    case __NR_getrlimit:
      VLOG(1) << "Termux seccomp-only r13-gpu-rlimit: getrlimit allow active";
      return Allow();
#endif  // defined(__BIONIC__)
```

Scope lock: GPU policy only; one read-only syscall arm; `__BIONIC__` guard
(glibc Linux behavior unchanged); no `setrlimit` or `prlimit64` change; no
KILL/TRAP disposition change. `verify()` fails closed on marker count (3),
approved block/include verbatim, `case __NR_getrlimit:` exactly once, no
`setrlimit` arm, guard/Allow-only, no disposition tokens.

Why `GpuProcessPolicy` and not `BaselinePolicy`: baseline is shared by every
Linux policy (network/audio/hardware-video also lack a getrlimit arm); relaxing
it would widen those too. Per-policy one-observed-trap convention (R3/R9a/R12)
keeps the delta to the observed death site. `GpuProcessPolicy` is also used for
`kOnDeviceModelExecution`/`kHardwareVideoEncoding` via `GetGpuProcessSandbox`;
read-only `getrlimit` on bionic is benign and matches Android's baseline.

* `port/port.toml`: `[rules.r13]` contract entry.
* Fixture `port/tests/fixtures/sandbox/policy/linux/bpf_gpu_policy_linux.cc`
  pinned to real Chromium `159.0.8154.112` source (sha256
  `559ca5041f6d0c165cc6a8e5de9205c72db84e330b763d14f0d941012ecc9663`).
* `port/tests/r13_gpu_getrlimit_test.py`: **25 checks** — clean transform,
  record/marker/block/include, guard placement, one arm, Allow+VLOG only,
  prlimit64 untouched/no setrlimit, fixture sha pin, idempotence/verify, and
  fail-closed negatives (prlimit64 drift, memfd drift, missing file,
  pre-existing upstream arm, duplicate arm, unguarded rewrite, widened second
  arm, setrlimit arm, Allow→Error tamper, logging include removed).
* Harness sections `[64]`–`[68]`; `run_tests [31]` requires `r13`;
  `prepare_recipe.HOOK`, build workflow rule loop, F6/verification-hardening
  stubs require `R13`; T15 pin baseline advanced from `bae5316` to the R13
  wording commit `3b71873` (T15a keeps the R12 renderer fixture pinned to
  `bae5316`; T15b pins the R13 GPU fixture + `port.toml`; T15d/T15d2/T15e
  compare rule constants/markers/verify/replace_once and R8 semantics).
* `port/REGRESSION.md` R12 note corrected (GPU BPF engagement nuance);
  `docs/design/ROUNDS.md` R12 line corrected in this docs PR.
* PR #73 (`fix/r13-gpu-getrlimit` → merge `be6baaf`) selftest run
  `50878467263` success; audit follow-up PR #74 (`fix/r13-wording` → merge
  `40abb4e`) selftest run `50887520946` success. Issue **#72** tracks the
  incident (closed after post-fix verification).
* Audit corrections landed in PR #74: "3rd counted crash" wording, explicit
  policy list, frame-driven lifetimes, `DISPLAY_COMPOSITOR` BPF nuance, R13
  suite 25 checks + fixture sha pin.

## Tests / harness

* Local full harness: **80 PASS / RC=0** (`port/tests/run_tests.sh`), including
  R13 suite `PASS=25`, cache layers `82`, verification-hardening `23`, F6 `41`,
  R12 suite `19`, maintenance `76` / static `83` / integration `25` /
  signature `18`, publish `83`, release-auth `12`, R10 `12`, R11 `15`.
* `cache_layers` T15a/T15b/T15d/T15d2/T15e PASS with `_R13_BASE=3b71873`.

## Build / promotion / release / APT

* **Attempt 1 — run `50882995791`** (workflow_dispatch 2026-12-21T19:40:37Z on
  main `be6baaf`): decide `action=build reason=inputs-changed-revision-build`,
  target `159.0.8154.112-2`, port_sha `c0b51eac694ca72f`, signature
  `cd56c809cfa78bd0`, termux_ref `eccc43a0…`; evaluated/gate success; build
  started 19:41:53Z and was **intentionally cancelled at 19:54:50Z** after the
  audit wording correction landed, so that the validated build's port inputs
  match the corrected main. The classify job recorded history `cancelled:
  cd56c809cfa78bd0`; no candidate, no issue; validated state unchanged
  (`159.0.8154.112`, sig `3a6260af…`); cleanup saved caches (sccache 78,630
  files / 3.4 GB, depcache) and uploaded `build-50882995791` (118 KB, no deb).
  Publish Pre-release/APT runs after it were no-ops/skipped.
* **Attempt 2 — run `50887788032`** (workflow_dispatch
  **2026-12-21T20:06:32Z** on corrected main `40abb4e`):
  * probe 20:06:40→20:06:50Z; decide **`action=build
    reason=inputs-changed-revision-build`**; target **`159.0.8154.112-2`**
    (revision 2, `pkg_revision_env=2`), `port_sha` `78b89fd2ce67a038`,
    signature **`cfdec91b9ed0e1ed`**, `termux_ref`
    `eccc43a096a06dbad82d147e6894e516c8b80bb5`, `recipe_sha`
    `ab2e18d382a51fe3`, `host_sha` `52775616f4befcd9`;
  * gate 20:06:56→20:08:03Z (R13 harness [64]-[68] PASS in the gate log, incl.
    `[68] R13 contract suite (25 checks)`); build **20:08:08→20:51:57Z =
    43 min 49 s**, success; build log shows `[APPLIED] R13 logging include
    (Bionic)`, `[APPLIED] R13 bionic getrlimit GPU allow`, `[VERIFIED] R13
    GPU-only bionic getrlimit allow; scope intact`, and package gates loop
    `for r in R1 R2 R3 R4 R5 R7 R9a R10 R11 R12 R13`;
  * outcome 20:52:04→20:52:17Z: `result.json` `{"success":true,"stage":"ok",
    "ci_run":50887788032,"deb_sha256":
    "4da6bd8a490940f7d8ae239aebba22727e99648a841321e0d2df53f8b31ecd81"}`;
    **auto-promotion 20:52:11Z** (`AUTO-PROMOTE: promoted 159.0.8154.112-2
    sig=cfdec91b9ed0e1ed`) → validated baseline **`159.0.8154.112-2`**
    (signature `cfdec91b9ed0e1ed`, deb sha256
    `4da6bd8a490940f7d8ae239aebba22727e99648a841321e0d2df53f8b31ecd81`,
    ci run `50887788032`, `port_sha` `78b89fd2ce67a038`, termux
    `eccc43a0…`); auto-promotion note: maintainer policy 2026-12-06, no
    device test executed;
  * **Publish Pre-release** run `50896427998` (created 20:52:20Z; job
    20:52:35→20:53:47Z): release **`chromium-sandboxed-v159.0.8154.112-2`**
    published **2026-12-21T20:53:43Z** — assets
    `chromium-sandboxed_159.0.8154.112-2_aarch64.deb` (**163,552,568 B**,
    sha256 `4da6bd8a490940f7d8ae239aebba22727e99648a841321e0d2df53f8b31ecd81`),
    `SHA256SUMS.txt` (200 B, sha256
    `23c8584204d13f63dcc179f9e9600b66967622302c2faf4e0f9f0fb872d6df82`),
    `build-manifest.json` (1,058 B, sha256
    `e982aae3dd1d6a80f8a7639c2260b9c600c64231b27fdfaa53bc9efc57db75ab`;
    source commit `40abb4ec8eb7faaa65afdb7617b4514d0e399fef`, termux sha
    `eccc43a0…`, signature `cfdec91b9ed0e1ed`, ci run `50887788032`,
    build timestamp `2026-12-21T20:06:46Z`, device verification
    `NOT VERIFIED FOR THIS BUILD`); body starts **CI VERIFIED — DEVICE NOT
    VERIFIED**;
  * **Publish APT** run `50896709369` (created 20:53:50Z; publish job
    20:54:11→20:54:34Z; deploy job 20:54:42→20:54:51Z, "Reported success!";
    freshness check published because the live `Packages` differed): live
    site serves **159.0.8154.112-2**: `InRelease` Date
    **2026-12-21T20:54:25Z** (733 B, sha256
    `ad2a43b8de28607ba3360f9c6520b5e73bf4da80ba291b4f5b15775a9c933522`),
    `Packages` **564 B** sha256
    `8368f32ac2c05a9049896b3f51883fc90708693de7480a3567138257779fbccc`,
    `Packages.gz` **400 B** sha256
    `badedf65f0b2654c0c5077f97bdecc00127d6ba9b21bcb72e53507e01fb2f6cc`,
    `Installed-Size: 668900`, `Size: 163552568`, deb sha
    `4da6bd8a…`, single `159.0.8154.112-2` entry (previous `-2`/112 entries
    rotated out; `MAX_DEBS: 3` policy; publish log lists the generated
    `Packages` and deploy preview `false`);
  * **idempotent skip verified** by a follow-up `workflow_dispatch` run
    **`50897923227`** (2026-12-21T21:00:21Z, `dry_run=false`): probe
    21:00:36Z → **`action=skip reason=identical-inputs-already-built`**;
    build/outcome jobs skipped; **Publish Pre-release `50897999057`**
    (21:00:43Z) no-op (`SKIP_REMAIN=true`, provenance `ledger gate` ok,
    "no-op: nothing to publish"), **Publish APT `50898093421`**
    (21:01:10Z) no-op (`site matches local Packages -> skip`; "site already
    matches generated Packages for 159.0.8154.112-2 (4da6bd8a…) — nothing to
    deploy"; deploy skipped). The scheduled next daily (12-22 00:23Z / 09:23
    KST) had not run at report time; it uses the same decision path and is
    expected to skip identically.

## Device verification (main device, isolated profile)

* **Install (2026-12-22 05:57 KST):** `apt-get update` + `apt-get install -y
  --only-upgrade chromium-sandboxed` fetched 164 MB from
  `https://ytoaa.github.io/termux-chromium-sandbox stable/main aarch64` and
  upgraded `159.0.8154.112` → **`159.0.8154.112-2`** (dpkg `ii
  chromium-sandboxed 159.0.8154.112-2`); `chromium-sandboxed --version` →
  `Chromium 159.0.8154.112`; `apt-cache policy` → single
  `*** 159.0.8154.112-2 500` node (repo 500 + dpkg 100); `apt list
  --upgradable` has no chromium entry; installed `chrome` binary contains
  `Termux seccomp-only r13-gpu-rlimit: getrlimit allow active` (strings, 1
  occurrence). At install time the live user Chromium (pid 20795) was still
  the old process on the old binary mapping; it was later restarted at the
  user's request — see "Actual-profile restart verification" below. User
  profile / `~/.config/chromium-sandboxed/Crash Reports/pending` (22 files)
  were not touched before that restart.
* **Post-fix isolated-profile run (`gpu-repro/postfix/`, RUN=5 flags):**
  launch **06:05:04 KST** (browser 32667, window `GPU-REPRO-ONLY-P`, flags
  under test exactly `--use-gl=disabled --disable-frame-rate-limit
  --disable-gpu-vsync`; extra `--enable-logging=stderr --v=1` for the marker).
  **Initial GPU child pid 32711** (parent 32677, `--no-zygote-sandbox` zygote)
  had `Seccomp_filters: 2`, single-threaded (`VizCompositorTh`; no
  `GpuWatchdog`/`chrome:gl0`/`WSI`), 0 EGL errors; PID unchanged and alive at
  every sample through the last-alive sample **06:11:23 el=379 s**; cleanup
  stopped the run at ~06:11:4x (monitor `06:11:48 alive=no gpu=[]`, `06:12:08
  browser dead, no dump`; stop snapshot 06:11:22 el=378 s f=274,230, `et=06:28`,
  `Seccomp_filters` re-checked = 2); `Seccomp_filters` re-checked = 2 at the
  end. Page frames/elapsed:
  06:06:06 el=62 s f=42,090; 06:06:46 el=102 s f=61,830; 06:07:26 el=142 s
  f=81,600; **06:08:09 el=185 s f=114,180**; 06:09:06 el=242 s f=161,070;
  06:10:17 el=313 s f=219,090; 06:11:02 el=357 s f=256,830; 06:11:23 el=379 s
  f=274,950. Both
  acceptance thresholds (≥90,000 page frames AND ≥120 s) were met by 06:08:09
  at the latest (90k crossed between 06:07:26 and 06:08:09, i.e. ≥160 s).
  Log: **0** matches for `seccomp-sigsys`, `nr=0xa3 arg1=0x7`,
  `sigsys_handlers.cc:**CRASHING**`, `GPU process exited unexpectedly`,
  `GPU process isn't usable`; **0 pending dumps**; browser 32667 alive; user
  `Crash Reports/pending` count 22 in every sample and user `settings.dat`
  mtime `1797876271` unchanged.
  **R13 runtime marker captured (4 lines):** 2 from GPU child 32711 at
  06:05:05.163708/164051 — `[32711:32711:1222/060505.163708:VERBOSE1:
  ../src/sandbox/policy/linux/bpf_gpu_policy_linux.cc:144] Termux seccomp-only
  r13-gpu-rlimit: getrlimit allow active` (the VLOG arm ran in the GPU policy);
  2 more from pid 29184 at 06:08:05.227750/228296 — the on-device-model
  utility child (parent 32677, `--type=zygote --no-zygote-sandbox`,
  `Seccomp_filters: 2`, log `Activated seccomp-bpf sandbox for process type:
  utility`; it also evaluates `GpuProcessPolicy` → same R13 arm; benign, not a
  GPU launch).
  **Window keeps presenting:** crops at 06:09:06 (473x338 at X=855,Y=562):
  title_A f=161,070 → title_B f=178,740 3 s later; ImageMagick
  `compare -metric AE` = 10,910.2 (0.0682 normalized); threshold-0 pixel diff
  = **23,759 / 159,874 px (14.9%)** differ; diff bbox 314x317+67+9 (large
  animated region). Images: `end-crop-a.png`, `end-crop-b.png`,
  `root-end-a.png`, `root-end-b.png`.
  Pre-fix RUN=5 died at +48.77 s (~29–33k page frames); the post-fix initial
  GPU child survived ~+379 s and 274,950 page frames with no trap, no dump and
  no fallback — ≈7.7× the pre-fix death time and ≈8.3× the pre-fix page-frame
  count, passing the 18,000 DrawAndSwap threshold many times over.
* **Optional natural RUN=6-style run** (`--use-gl=disabled` only, 30 fps;
  `gpu-repro/postfix-natural/`, evidence `postfix-verify/natural/`): launch
  **06:12:48 KST** (browser 347, window `GPU-REPRO-ONLY-N`); initial GPU child
  **425** (`Seccomp_filters: 2`, the only GPU child throughout). Last-alive
  monitor sample **06:24:55 el=727 s f=21,780 fps=30**; stop snapshot 06:25:12
  el=744 s title f=22,290 (`alive=no`, cleanup `browser dead, no dump`; the
  acceptance snapshot at 06:24:57 el=729 s showed f=21,810, `et=12:15`,
  filters=2; cleanup SIGTERM ~06:25:13 el≈745 s, no stragglers). Survived
  ~745 s / 22,290 page frames (≈1.24× the pre-fix RUN=6 lifetime/frames).
  **0 pending dumps**, **0** forbidden log lines (`seccomp-sigsys`/`nr=0xa3
  arg1=0x7`/`sigsys_handlers.cc:**CRASHING**`/`GPU process exited
  unexpectedly`/`GPU process isn't usable`), browser alive until cleanup,
  user `Crash Reports/pending` 22 every sample and `settings.dat` mtime
  unchanged. Window crops at 06:24:57: title 21,810→22,290; `compare -metric
  AE` = 6,973.87 (0.043621 normalized); threshold-0 diff 17,067/159,874 px
  (10.7%), bbox 364×317+31+9 (large animated region). Pre-fix RUN=6
  crashed at **+601.3 s** (first, ≈18,000 DrawAndSwap) and +1202.3 s (second);
  the post-fix initial GPU passed the pre-fix +601.3 s death point by ~126 s
  and stayed alive to el=729 s / 21,810 page frames and the 06:25:12 stop
  (el=744 s / 22,290) with no trap, no dump and no fallback.

## Additional post-fix tests (2026-12-22 06:47–07:09 KST, user-requested)

Three further checks on installed `159.0.8154.112-2`, all isolated-profile
(user pid 20795 / `~/.config/chromium-sandboxed` untouched throughout):

* **Upgrade idempotency:** `apt-get update` + `apt-get install -y
  --only-upgrade chromium-sandboxed` → `0 upgraded, 0 newly installed, 0 to
  remove and 3 not upgraded` (the 3 are unrelated packages); dpkg `ii
  chromium-sandboxed 159.0.8154.112-2`; apt-cache single `*** 159.0.8154.112-2
  500`; `apt list --upgradable` has no chromium entry; binary marker present;
  user pid 20795 alive, `Crash Reports/pending` 22, `settings.dat` mtime
  `1797876271` unchanged.
* **Default-GL smoke** (`gpu-repro/postfix-default/`, evidence
  `postfix-verify/default-gl-smoke/`): launch **06:47:02 KST** (browser 30765,
  window `GPU-REPRO-ONLY-G`), natural default GL — NO `--use-gl=disabled`, no
  unthrottled flags, no logging flags. Initial GPU child **30808**
  `Seccomp_filters: 1`, multi-threaded (`GpuWatchdog`, `chrome:gl0`, `WSI`,
  `chrome:gdrv0`; R13 not applicable, `GpuProcessPolicy` not installed), PID
  unchanged through el=121 s; GL path active (2,692 EGL/Xlib error lines, the
  same per-frame `eglGetMscRateANGLE`/`XFree86-VidModeExtension` noise as
  pre-fix RUN=3); page frames f=1,950@105 s, 2,280@121 s (~18.8 fps avg);
  crops at 06:48:47 (473×338 at X=855,Y=135): title 1,950→2,250, AE=9,591.7
  (0.0599954 normalized), threshold-0 diff **23,168/159,874 px (14.5%)**,
  bbox 410×317+61+9; **0 forbidden lines, 0 pending dumps**; cleanup 06:49:03
  → 0 procs, no artifact; user state unchanged.
* **Incident-like two-window natural run** (`gpu-repro/postfix-two/`, evidence
  `postfix-verify/two-window-incident/`; mimics the incident's two animating
  windows = Profile 18 login + Bitwarden popout): launch **06:53:02 KST**, ONE
  browser process **22115**, two animating app windows in one profile —
  `GPU-REPRO-TWO-A` (X=855,Y=135) and `GPU-REPRO-TWO-B` (opened +6 s at
  06:53:08 by a same-profile second invocation via Chromium's ProcessSingleton
  handoff; moved to X=1375,Y=135), `--use-gl=disabled`, natural 30.0 fps each,
  no unthrottled/logging flags. Initial GPU child **22152**
  `Seccomp_filters: 2` (single-threaded), PID unchanged and alive at every
  sample through acceptance **07:08:55 el=953 s** and last sample 07:08:58
  el=956 s (`filters=2` re-checked). Frames A/B (combined): 06:54:35 el=93 s
  2,730/2,580 (5,310); 06:59:02 el=360 s 10,710/10,560 (**21,270**, ≈59.1/s);
  07:03:25 el=623 s 18,600/18,450 (**37,050**, ≈59.5/s); 07:08:13 el=911 s
  27,210/27,090 (**54,300**, ≈59.6/s); **acceptance 07:08:55 el=953 s
  A=28,470 / B=28,320 (combined 56,790 > 3×18,000)**; monitor 07:08:58 el=956 s
  28,590/28,440 (57,030); final pre-stop 07:09:13 el=971 s A=29,010 / B=28,860
  (57,870). At incident cadence (each window 30 fps → ≈60 DrawAndSwap/s) the
  18k/36k/54k thresholds fall at ≈300/605/905 s; all three were crossed with
  **0 GPU deaths, 0 pending dumps, 0 forbidden lines**, browser alive until
  cleanup. Both windows presenting at 07:08:55 (root screenshots 3 s apart):
  **A** AE=10,018.8 (0.062667), diff **21,476/159,874 px (13.4%)**, bbox
  334×317+82+9, title 28,470→28,980; **B** AE=7,996.08 (0.0500149), diff
  **20,033/159,874 px (12.5%)**, bbox 345×317+82+9, title 28,320→28,830.
  Cleanup 07:09:13–20 → 0 procs, no artifact, 0 pending dumps in any postfix
  breakpad dir; user pid 20795 alive, pending 22, settings.dat mtime unchanged.

## Actual-profile restart verification (2026-12-22 14:14–14:22 KST, user-requested)

The live user browser (pid **20795**, started ~03:05 KST before the 05:57 KST
upgrade; `/proc/20795/exe` inode `4489999` ≠ installed `2184720`; default-GL
GPU child 20833 `Seccomp_filters: 1`; only the Profile 21 **Bitwarden** popup
window open at 170,94 541×714; pending 22, `settings.dat` mtime `1797876271`)
was restarted on the user's request:

* **Graceful close:** `SIGTERM` to 20795 → exited after **2 s**; 0 remaining
  Chromium processes; Bitwarden window gone; pending stayed **22** (no new
  dump); settings unchanged.
* **Incident-mode real-profile test — PASS:** relaunched via
  `chromium-sandboxed` with the real `~/.config/chromium-sandboxed` profile and
  the same Profile 21 Bitwarden popup args (`--profile-directory=Profile 21
  --app=chrome-extension://…/popup/index.html --window-size=541,714
  --window-position=170,94 --no-first-run --disable-session-crashed-bubble`)
  plus **`--use-gl=disabled --disable-frame-rate-limit --disable-gpu-vsync
  --enable-logging=stderr --v=1`**; browser **8403**, `/proc/8403/exe` inode
  **2184720** (new `-2` binary); initial GPU child **8454**
  `Seccomp_filters: 2` (single-threaded), PID unchanged/alive throughout;
  R13 VLOG marker 2 lines at 14:14:26.667753 / 14:14:26.668153
  (`bpf_gpu_policy_linux.cc:144`); Bitwarden popup rendered (vault-locked
  screen, PIN unlock UI). An animating `GPU-REPRO-RESTART` window (same
  profile, second invocation via single-instance handoff) ran 12,150 page
  frames@14:15:36 → 40,590@14:16:45 → 81,480@14:18:02 → **101,790@14:18:40
  (el=175 s, 551 fps; acceptance ≥90,000 frames and ≥120 s)** → 182,220→184,140
  at 14:20:xx. **0 forbidden lines** (`seccomp-sigsys`, `nr=0xa3 arg1=0x7`,
  `sigsys_handlers.cc:**CRASHING**`, `GPU process exited unexpectedly`, `GPU
  process isn't usable`), **0 pending dumps**, pending 22 unchanged. Windows
  side-by-side at 14:20 (Xft.dpi now 108 → 1.125 scale): Bitwarden
  191,105 609×804; anim moved to 900,120 609×804. Root crops 3 s apart at
  14:20: anim region (609×804+900+120) **AE=10,629.5 (0.0217089)**,
  threshold-0 diff **23,629/489,636 px (4.8%)**, bbox 332×317+54+9, title
  182,220→184,140; Bitwarden region diff 0 (static popup). Evidence:
  `chromium-evidence/r44/actual-profile-restart/` (`README.md`,
  `incident-mode.log` 235,647 B, `r13-marker-lines.txt`,
  `bitwarden-realprofile-redacted.png` with email/avatar/vault host redacted,
  `anim-end-a/b.png`, `prestate.txt`, `windows.txt`, `pending-listing.txt`).
* **Normal-mode relaunch — PASS, left running for the user:** incident-mode
  browser closed gracefully (`SIGTERM` 8403; exited 2 s; 0 procs; pending 22,
  no new dump), then the same real profile/Bitwarden popup args were relaunched
  **without** `--use-gl=disabled`/unthrottled/logging (stderr
  `normal-mode.log` 498,327 B, EGL/Xlib noise as before). Browser **28997**
  alive; `/proc/28997/exe` inode **2184720** (new `-2` binary); 13 Chromium
  processes; Bitwarden window `Bitwarden` wid 27262979 restored at
  191,105 609×804 and rendered (`normal-bitwarden-redacted.png`); GPU child
  **29036** `Seccomp_filters: 1` (default GL; R13 not applicable — unchanged
  upstream behavior); 0 forbidden lines, 0 new dumps, pending **22**;
  `settings.dat` mtime updated to `1797916894` by the clean restart. The
  browser was left running for the user; no Profile 18 window was open at
  restart time (only the Bitwarden popup) and it can be opened via the usual
  automation/UI.

## Login-window re-test (2026-12-22 14:48–14:56 KST, user-requested)

After the actual-profile restart, the user asked to open the **Profile 18 login
window** and run the real-profile verification once more. Real profile
`~/.config/chromium-sandboxed`; auto-login state file untouched.

* **Close:** normal-mode browser 28997 (`-2`) closed with `SIGTERM` → exited 2 s;
  0 procs; pending stayed 22; no dump.
* **Incident-mode run — PASS:** browser **25838** (exe inode 2184720 = `-2`;
  `--use-gl=disabled --disable-frame-rate-limit --disable-gpu-vsync
  --enable-logging=stderr --v=1`), one browser process with three windows:
  Profile 21 Bitwarden popup (wid 27262979, 609×804 at 15,40), **Profile 18
  login window** (`--profile-directory=Profile 18 --new-window
  https://accounts.google.com/` → wid 27262988, title **`Google 계정 -
  Chromium`**, 650×860 at 1255,40; redirected to `myaccount.google.com`
  signed-in account page; restore bubble dismissed), and animating
  `GPU-REPRO-RESTART` window (wid 27262991, 609×804 at 640,40). Initial GPU
  child **25886** `Seccomp_filters: 2`, PID unchanged/alive; R13 VLOG marker 2
  lines at 14:48:50.140817/141757. Anim frames: 51,600@14:51:05 → 91,290@14:52:20
  → 111,210@14:52:58 → **131,340@14:53:36 (monitor el=150 s; browser el≈286 s;
  ≥90,000 frames and ≥120 s met)** → 155,640@14:53 → 180,540→184,200@14:54.
  **0 forbidden lines, 0 pending dumps, pending 22**; 3 s crop pair (14:54):
  anim AE=10,036.2 (0.0204973), diff **23,597/489,636 px (4.8%)**, bbox
  252×317+18+9; Bitwarden diff 0; login-window diff 0 (static account page).
  Stop: `SIGTERM` 25838 → exited 2 s; 0 procs; pending 22; no dump.
* **Normal-mode relaunch — PASS, left running for the user:** browser **15904**
  (inode 2184720), 16 Chromium processes; windows **Bitwarden** at 15,40 609×804
  and **`Google 계정 - Chromium`** at 1255,40 650×860 (`myaccount.google.com`,
  no restore bubble); GPU child **15938** `Seccomp_filters: 1` (default GL; R13
  not applicable); 0 forbidden lines, 0 new dumps, pending **22**;
  `settings.dat` mtime `1797918940`. Bitwarden remained on its locked screen;
  the Google login automation (`auto-login.py`/`login-one.sh`) was **not** run
  (it needs the vault unlocked) and its state stayed `blocked` (Profile 18,
  02:41:41). Both windows left open for the user. Evidence:
  `chromium-evidence/r44/actual-profile-restart/login-window-test/` (README,
  logs, `r13-marker-lines.txt`, crops, redacted screenshots; account
  name/email/avatar and Bitwarden email/vault host redacted).

## Evidence

* Incident: `chromium-evidence/r44/REPORT-INCIDENT-GPU-CRASH.md`, four GPU
  dumps + one browser dump (`a8147080…`, `ee00800e…`, `f6c17162…`,
  `c9689ae0…`, `a45186f8…`) and their `.meta` files.
* Repro: `chromium-evidence/r44/REPRO-FILTER-CENSUS.md`,
  `repro-README.md` (census, run table, evidence map),
  `repro-run3/` (launch-info, monitor.log, chrome.grep.log, README),
  `repro-run4/` (same), `repro-run5/` (REPRO-MEMO.md, dump `fb8a2aca…`+meta,
  launch-info, anim.html, chrome.log 12,251 B, monitor.log,
  `freeze-frame-frames-33316.png`), `repro-run6-7/` (README + run6
  dump/meta `3defb9f3…` and `7dae2388…`, chrome.log 14,611 B, monitor.log,
  recovery screenshot; run7 dump/meta `4a921b58…`, chrome.log 12,201 B,
  launch-info, anim.html). Raw/scratch originals under
  `gpu-repro/run3|run4|run5|run6|run7` and `gpu-repro/REPRO-MEMO.md`;
  large multi-MB logs were not copied.
* Post-fix verification: `chromium-evidence/r44/postfix-verify/`
  (`README.md`, `FAST-RUN-ACCEPTANCE.md`, `NATURAL-RUN.md`,
  launch-info, `gpu-initial.txt`, `r13-marker-lines.txt`, monitor.log,
  chrome.log 437,838 B, anim.html, `end-crop-a/b.png`, `root-end-a/b.png`,
  `pending-listing.txt`, `cleanup.out`, `user-state-before.txt`) + `natural/`
  (`gpu-initial.txt`, monitor.log, chrome.log, anim.html, launch-info,
  `end-crop-a/b.png`, `root-end-b.png`, `pending-listing.txt`, `cleanup.out`,
  `user-state-before.txt`), `default-gl-smoke/` (README, launch-info,
  gpu-initial, monitor.log, chrome.log 600,885 B, crops, pending/cleanup),
  and `two-window-incident/` (README, launch-info, `second.log`, gpu-initial,
  monitor.log, chrome.log 11,465 B, anim-two-a/b.html, A/B crops,
  root-end-a/b.png, pending/cleanup/user-state); raw under
  `gpu-repro/postfix/`, `postfix-natural/`, `postfix-default/` and
  `postfix-two/`.
* Actual-profile restart: `chromium-evidence/r44/actual-profile-restart/`
  (`README.md`, `prestate.txt`, `windows.txt`, `pending-listing.txt`,
  `r13-marker-lines.txt`, `incident-mode.log`, `normal-mode.log`,
  `anim-end-a/b.png`, `bitwarden-realprofile-redacted.png`,
  `normal-bitwarden-redacted.png`) and `actual-profile-restart/login-window-test/`
  (`README.md`, `prestate.txt`, `windows.txt`, `pending-listing.txt`,
  `r13-marker-lines.txt`, `incident-login.log` 439,962 B,
  `normal-login.log` 73,449 B, `login-launch.log`, `anim-launch.log`,
  `anim-end-a/b.png`, `bitwarden-redacted.png`,
  `login-window-redacted.png`, `login-normal-redacted.png`); scratch under
  `restart-test/` (unredacted screenshots and raw files remain workspace-only).
* Source references (Chromium tag `159.0.8154.112`):
  `sandbox/policy/linux/bpf_gpu_policy_linux.cc`,
  `sandbox/policy/linux/bpf_base_policy_linux.cc`,
  `sandbox/linux/seccomp-bpf-helpers/baseline_policy.cc` and
  `baseline_policy_android.cc`, `sandbox/linux/seccomp-bpf-helpers/syscall_sets.cc`,
  `sandbox/policy/sandbox_type.cc`, `sandbox/policy/linux/sandbox_linux.cc`,
  `components/viz/service/display/display.cc`,
  `components/viz/common/viz_utils.cc`, `content/gpu/gpu_main.cc`,
  `content/browser/gpu/gpu_process_host.cc`,
  `content/browser/gpu/gpu_data_manager_impl_private.cc`.
* AOSP bionic: `libc/SYSCALLS.TXT` (`getrlimit|getrlimit64 … lp64`),
  `libc/bionic/poll.cpp` (`poll` → `__ppoll`), seccomp allowlist/blocklist
  files.

## Notes / limits

* No full device gate was run (testbed retired 2026-12-16); verification here
  is targeted main-device isolated-profile reproduction + post-fix runs, the
  automated build/port gates, and (after the user-requested restart) the
  actual-profile incident-mode/normal-mode checks recorded above. The real
  user profile was not copied, reset or modified intentionally; the old live
  browser (pid 20795) ran the old binary until it was closed gracefully at
  14:14 KST and the real-profile browser was relaunched on `-2`.
* RUN=5/RUN=6/RUN=7 reproduce the first GPU-process getrlimit SIGSYS; the
  browser fatal (3rd counted crash → no fallback mode) was **not** captured in
  isolation: unthrottled runs stop compositing after crash #1 (so the 18,000
  counter is unreachable for the relaunched child), and the natural 30 fps
  run's 601 s crash spacing is forgiven by the 10-minute
  `DISPLAY_COMPOSITOR` window (count resets to 1, never 3). The incident's
  ~268 s spacing (≈67/s; possibly two animating windows or a higher refresh)
  kept 3 counted crashes inside the window. Fatal mechanism is from Chromium
  source + the incident's count trace (`--gpu-recent-crash-count=2` launch +
  02:30 forgiveness). RUN=6's second dump (`7dae2388…`, count=1) confirms the
  relaunched GPU child does hit the same getrlimit trap once it actually does
  another 18,000 DrawAndSwap calls.
* Post-fix acceptance must be measured on the **initial** GPU process and
  require evidence that the window keeps compositing (title/HUD counter
  advancing and screenshot pixels changing — pre-fix RUN=5 froze at HUD
  frames 33,316; pixel diff is required), not merely "GPU process alive":
  a relaunched GPU child can stay alive without doing DrawAndSwap. The fast
  pre-fix death times were +48.8 s (RUN=5, 18k DrawAndSwap at ~29–33k page
  frames) and +80.0 s (RUN=7, ~42k page frames), so the fast post-fix check
  needs ~90–120 s of unthrottled animation; optional natural RUN=6-style
  check: initial GPU child alive >601 s with no dump.
* The incident's `--use-gl=disabled` indicates Chromium's software-viz
  (`DISPLAY_COMPOSITOR`) fallback — the EGL/Vulkan init errors on this display
  are a separate hardware-GL matter, not addressed here. R13 keeps the GPU
  process alive in software-viz mode; default-GL GPU init still has no
  Chromium BPF (`filters=1`) by upstream design and is unchanged.
* Residual denied syscalls in the GPU policy (not observed; separate arms if
  ever evidenced): `getrlimit` for `RLIMIT_NICE` (13), `RLIMIT_RTPRIO` (14),
  `RLIMIT_DATA` (2) would still be allowed by R13's arm (it allows the syscall,
  not a resource argument) — i.e. `getrlimit` itself is allowed for all
  resources, read-only; `setrlimit` remains denied; `set_tid_address` remains
  denied (R12 is renderer-only). Other bionic policies (audio/network/
  hardware-video) have no getrlimit arm; arm32 bionic lacks `__NR_getrlimit`
  (port is aarch64-only). A bionic detached GPU thread exiting with signals
  blocked could in theory hit `set_tid_address` silently (not in the incident
  dumps).
* `--use-gl=disabled` and the `gpu_mode_` fallback are Chromium behavior on
  this device/display; the fix does not change GPU mode selection.
