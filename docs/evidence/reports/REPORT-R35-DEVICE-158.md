# R35 — testbed validation of chromium-sandboxed 158.0.8127.107

Executed 2026-12-06 16:55–17:03 KST on the dedicated remote Termux testbed
(SM-G981N, aarch64, Android 13; clean install path, product launcher).
Build: run `47241534867` (main `8d37efa`), RC=0, `PORT GATES PASS`.
Deb: `chromium-sandboxed_158.0.8127.107_aarch64.deb`, 164,308,356 B,
`sha256 0d3150debcb80b01fb2de4ff7c9af41a906453cd1204487a5d178fe9955328ee`
(matches `maintenance-state.last_successful_build.deb_sha256`).

## 1. Gate scripts synchronized first
The testbed still carried the pre-R32b scripts; `gate_lib.sh`, `device_gate.sh`,
`bpf_evidence.sh`, `remote_gate.sh` were pushed from main and hashes verified
before running (device_gate `5b376974…`, bpf_evidence `5d9b99c8…`,
remote_gate `3c05c1e9…`).

## 2. dpkg install
```
ii  chromium-sandboxed 158.0.8127.107 aarch64   Chromium web browser
```
dpkg path PASS (real apt/dpkg install on the clean testbed).

## 3. device_gate (product launcher path: chromium-shield-wrapper.sh)
```
ported chrome: /data/data/…/lib/chromium-sandboxed/chrome (installed)
ported launcher: …/chromium-shield-wrapper.sh
codes: avc1/vp9/av01/mp4a/opus => probably   (5/5)
[ported] browser 0 2  renderer 0 2  utility 0 2  zygote 0 2
ported renderer filters=0 seccomp=2 present=1 crashing=0
GATE NOTE: Seccomp_filters unexportable; renderer x1 alive, Seccomp=2,
           0 CRASHING — presence+mode proxy ok
codecs ok
DEVICE GATE: PASS
```

## 4. bpf_evidence
```
P0 marker: [ok] R1/R2 marker in binary
P2 census: [renderer] filters=0 seccomp=2 nnp=1 (x2 rows), zygote, utility
           renderer x9 alive, broker-inodes=9, runtime --no-sandbox=0
           activated-renderer=7, crash-lines=0, existing-SIGSYS-warnings=0
P2b: [NOTE] filter-count drop unmeasurable on this kernel (deferred to main device)
P3: gpu/utility filters=0 (WARN — swiftshader / opt-in network sandbox)
BPF EVIDENCE GATE: PASS
```

## 5. GUI smoke (installed package, DISPLAY=:0)
2-minute dynamic canvas page at 33 ms intervals:

| sample | frame counter | state |
|---|---|---|
| t=20 s | **566** | alive, snap 151,106 B |
| t=120 s | **3,610** | alive, snap 152,020 B |

Delta 3,044 frames over ~100 s ≈ **30.4 fps continuous**; `vis=visible`,
`crash_lines=0`, process tree all `Seccomp=2` (browser/zygote/utility).
Package removed afterwards (`dpkg -r`); 0 chrome processes left, disk unchanged.

## 6. Verdict

| item | verdict |
|---|---|
| 158 install on testbed (dpkg path) | **PASS** |
| device_gate | **PASS** (proxy basis) |
| bpf_evidence | **PASS** (P2 proxy; P2b NOTE) |
| renderer liveness / animation | **PASS** (566 → 3,610 frames, ~30 fps) |
| crash signatures | **none** |

### Honest limits
* Android 13 testbed kernel exports `Seccomp:` mode only, **not**
  `Seccomp_filters`; filter-count census and the P2b causality drop remain
  deferred to the main device (kernel ≥ 6.1).
* This is a **device gate pass**, not a release approval: the release baseline
  (`validated`) is still 156.0.8078.47-4 and promotion stays a human decision.

Evidence: `gate-out/r35-158-devicegate.log`, `r35-158-smoke.log`,
`r35-158-smoke-20s.png`, `r35-158-smoke-120s.png`.
