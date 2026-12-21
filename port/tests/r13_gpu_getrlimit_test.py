#!/usr/bin/env python3
"""R13 contract tests: GPU-only Bionic getrlimit allow (2026-12-22 incident).

The GPU process is killed repeatedly by Chromium's Linux GpuProcessPolicy ->
BaselinePolicy when viz::Display::DrawAndSwap -> RecordFDUsageUMA ->
GatherFDStats calls getrlimit(RLIMIT_NOFILE) every 18000 frames: on Bionic
lp64 getrlimit() is the raw __NR_getrlimit syscall (aarch64 nr 163), which the
Linux baseline policy treats as IsGlobalProcessEnvironment -> CrashSIGSYS.
Two GPU deaths then FATAL the browser ("GPU process isn't usable. Goodbye.").

These prove the SOURCE TRANSFORM is exact, minimal, bionic-guarded and
fail-closed on drift; device behaviour is proven separately by an isolated
profile repro/verification (the GPU process must survive past 18000 frames).
"""
from pathlib import Path
import hashlib
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "port"))
from chromium_sandbox_port import Port, PortError, R13_MARKER  # noqa: E402

BASE = ROOT / "port/tests/fixtures"
GP = "sandbox/policy/linux/bpf_gpu_policy_linux.cc"
passed = failed = 0


def check(label, ok):
    global passed, failed
    if ok:
        passed += 1
        print("PASS  " + label)
    else:
        failed += 1
        print("FAIL  " + label)


def attempt(fn):
    try:
        fn()
        return True
    except PortError:
        return False


def srcdir(root, label):
    new = root / label
    shutil.copytree(BASE, new)
    return new


with tempfile.TemporaryDirectory(prefix="r13-test-") as folder:
    root = Path(folder)

    # --- positive: clean transform -------------------------------------
    valid = srcdir(root, "valid")
    fixture_sha = hashlib.sha256((BASE / GP).read_bytes()).hexdigest()
    check("R13 fixture is the real Chromium 159.0.8154.112 GPU policy (sha256 pinned)",
          fixture_sha == "559ca5041f6d0c165cc6a8e5de9205c72db84e330b763d14f0d941012ecc9663")
    p = Port(valid)
    check("R13 fixture transforms cleanly", attempt(p.apply))
    check("R13 both records present",
          {"R13 logging include (Bionic)",
           "R13 bionic getrlimit GPU allow"} <= {c.name for c in p.changes})
    src = (valid / GP).read_text()
    check("R13 marker appears exactly 3x (include+comment+VLOG)",
          src.count(R13_MARKER) == 3)
    check("R13 approved body present verbatim once", src.count(Port.R13_NEW) == 1)
    check("R13 guarded include present verbatim once",
          src.count(Port.R13_INCLUDE_NEW) == 1)
    i = src.index("case __NR_getrlimit:")
    blk = src[max(0, i - 1500):i]
    tail = src[i:i + 360]
    check("R13 arm sits inside a __BIONIC__ guard opened after prlimit64",
          blk.rfind("#if defined(__BIONIC__)") > blk.rfind("case __NR_prlimit64:") > -1)
    guard_pos = blk.rfind("#if defined(__BIONIC__)")
    check("R13 adds exactly one case label (no second syscall sneaks in)",
          "case __NR_" not in blk[guard_pos:])
    check("R13 arm is Allow()+VLOG, never KILL/TRAP/ERRNO",
          'VLOG(1) << "Termux seccomp-only r13-gpu-rlimit: getrlimit allow active";' in tail
          and "return Allow();" in tail[:tail.index("#endif")]
          and all(b not in tail for b in ("KillProcess", "KillThread",
                                            "CrashSIGSYS", "Error(", "Trap(")))
    check("R13 no sandbox-disabling strings",
          "--no-sandbox" not in src and "--disable-seccomp" not in src)
    check("R13 binary-gate marker string survives as a literal",
          '"Termux seccomp-only r13-gpu-rlimit: getrlimit allow active"' in src)
    check("R13 verify passes after apply", attempt(Port(valid).verify))
    check("R13 apply idempotent (ALREADY_PRESENT, bytes unchanged)",
          attempt(Port(valid).apply) and (valid / GP).read_text() == src)
    check("R13 logging include is bionic-guarded",
          src.count('#if defined(__BIONIC__)\n#include "base/logging.h"') == 1)
    check("R13 prlimit64 arm untouched and no setrlimit arm added",
          src.count("case __NR_prlimit64:") == 1
          and src.count("return RestrictPrlimit64(GetPolicyPid());") == 1
          and "case __NR_setrlimit:" not in src)

    # --- negative: fail-closed controls --------------------------------
    t = srcdir(root, "drift-prlimit")
    f = t / GP
    f.write_text(f.read_text().replace(
        "    case __NR_prlimit64:\n      return RestrictPrlimit64(GetPolicyPid());",
        "    case __NR_prlimit64:\n      return Error(EPERM);"))
    check("R13 prlimit64 anchor drift -> PortError",
          attempt(lambda: Port(t).apply()) is False)

    t = srcdir(root, "drift-memfd")
    f = t / GP
    f.write_text(f.read_text().replace("    case __NR_memfd_create:",
                                        "    case __NR_memfd_create_DRIFT:"))
    check("R13 memfd_create anchor drift -> PortError",
          attempt(lambda: Port(t).apply()) is False)

    t = srcdir(root, "missing")
    (t / GP).unlink()
    check("R13 missing GPU policy file -> PortError (required, not optional)",
          attempt(lambda: Port(t).apply()) is False)

    t = srcdir(root, "preexisting")
    f = t / GP
    f.write_text(f.read_text().replace(
        "    case __NR_memfd_create:",
        "    case __NR_getrlimit:\n      return Allow();\n    case __NR_memfd_create:", 1))
    check("R13 upstream already has a getrlimit arm -> PortError (fail closed)",
          attempt(lambda: Port(t).apply()) is False)

    t = srcdir(root, "duparm")
    f = t / GP
    f.write_text(f.read_text().replace(Port.R13_NEW, Port.R13_NEW + """
#if defined(__BIONIC__)
    case __NR_getrlimit:
      return Allow();
#endif""", 1))
    check("R13 duplicated syscall arm -> verify PortError",
          attempt(lambda: Port(t).verify()) is False)

    t = srcdir(root, "unguard")
    f = t / GP
    f.write_text(f.read_text().replace(Port.R13_NEW, Port.R13_NEW.replace(
        "#if defined(__BIONIC__)\n    // " + R13_MARKER,
        "// " + R13_MARKER).replace("#endif  // defined(__BIONIC__)\n    case __NR_memfd_create:",
                                    "    case __NR_memfd_create:"), 1))
    check("R13 unguarded (non-bionic-affecting) rewrite -> verify PortError",
          attempt(lambda: Port(t).verify()) is False)

    t = srcdir(root, "widened")
    f = t / GP
    f.write_text(f.read_text().replace(Port.R13_NEW, Port.R13_NEW.replace(
        "    case __NR_getrlimit:\n      VLOG",
        "    case __NR_getrlimit:\n    case __NR_unshare:\n      VLOG"), 1))
    check("R13 second widened syscall -> verify PortError",
          attempt(lambda: Port(t).verify()) is False)

    t = srcdir(root, "setrlimit")
    f = t / GP
    f.write_text(f.read_text().replace(Port.R13_NEW, Port.R13_NEW.replace(
        "    case __NR_getrlimit:\n      VLOG",
        "    case __NR_setrlimit:\n    case __NR_getrlimit:\n      VLOG"), 1))
    check("R13 setrlimit arm added inside block -> verify PortError",
          attempt(lambda: Port(t).verify()) is False)

    t = srcdir(root, "killswap")
    f = t / GP
    f.write_text(f.read_text().replace(Port.R13_NEW, Port.R13_NEW.replace(
        'VLOG(1) << "Termux seccomp-only r13-gpu-rlimit: getrlimit allow active";\n      return Allow();',
        'return Error(EPERM);'), 1))
    check("R13 marker/Allow tamper (silent policy change) -> verify PortError",
          attempt(lambda: Port(t).verify()) is False)

    t = srcdir(root, "noinclude")
    f = t / GP
    f.write_text(f.read_text().replace(Port.R13_INCLUDE_NEW, Port.R13_INCLUDE_OLD, 1))
    check("R13 logging include removed -> verify PortError",
          attempt(lambda: Port(t).verify()) is False)

print(f"R13-TESTS PASS={passed} FAIL={failed}")
sys.exit(0 if failed == 0 else 1)
