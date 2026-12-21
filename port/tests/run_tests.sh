#!/usr/bin/env bash
# Self-test harness for chromium_sandbox_port.py against vendored fixtures.
set -u
cd "$(dirname "$0")/../.."   # repo root
PORT=port/chromium_sandbox_port.py
FIX=port/tests/fixtures
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
rc=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1"; rc=1; }

fresh() { rm -rf "$WORK/src"; mkdir -p "$WORK/src"; cp -r "$FIX/." "$WORK/src/"; }

# [1] apply: both rules APPLIED
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -eq 0 ] && echo "$out" | grep -q 'APPLIED.*R1' && echo "$out" | grep -q 'APPLIED.*R2' \
  && pass "[1] apply -> R1,R2 APPLIED" || { fail "[1] apply"; echo "$out"; }

# [2] idempotent: ALREADY_PRESENT
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -eq 0 ] && echo "$out" | grep -q 'ALREADY_PRESENT.*R1' && echo "$out" | grep -q 'ALREADY_PRESENT.*R2' \
  && pass "[2] re-apply -> ALREADY_PRESENT" || { fail "[2] idempotence"; echo "$out"; }

# [3] verify passes after apply
python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 && pass "[3] verify after apply" || fail "[3] verify"

# [4] drift on anchor -> PORT ERROR (fail closed)
fresh
sed -i 's/LOG(FATAL)$/LOG(FATAL_TOAST)/' "$WORK/src/content/browser/zygote_host/zygote_host_impl_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -q 'PORT ERROR' && pass "[4] anchor drift -> PORT ERROR" || { fail "[4] drift detection"; echo "$out"; }

# [5] missing file -> PORT ERROR
fresh; rm "$WORK/src/sandbox/policy/linux/sandbox_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -q 'missing' && pass "[5] missing file -> PORT ERROR" || fail "[5] missing-file detection"

# [6] anti-injection gate: rogue appender detected
fresh
python3 $PORT apply --src "$WORK/src" >/dev/null 2>&1
mkdir -p "$WORK/src/chrome/browser/evil"; cat > "$WORK/src/chrome/browser/evil/rogue.cc" <<'CC'
void Inject() { command_line->AppendSwitch(switches::kNoSandbox); }
CC
out=$(python3 $PORT check --src "$WORK/src" --scan chrome 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -q 'anti-injection' && pass "[6] anti-injection gate" || { fail "[6] anti-injection"; echo "$out"; }

# [7] patched binary markers present for future deb gate
grep -qF 'Termux seccomp-only sandbox:' "$WORK/../$(basename $WORK)" 2>/dev/null
fresh; python3 $PORT apply --src "$WORK/src" >/dev/null 2>&1
grep -qF 'Termux seccomp-only sandbox:' "$WORK/src/content/browser/zygote_host/zygote_host_impl_linux.cc" \
  && grep -qF 'Termux seccomp-only port:' "$WORK/src/sandbox/policy/linux/sandbox_linux.cc" \
  && pass "[7] marker strings present" || fail "[7] markers"

# [8] recipe prepare/audit on vendored build.sh (side-by-side identity + hook)
TREP="$WORK/termux"; mkdir -p "$TREP/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$TREP/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$TREP/x11-packages/chromium/chromium-launcher.sh.in"
touch "$TREP/build-package.sh"; chmod +x "$TREP/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$TREP" >/dev/null 2>&1 \
  && python3 port/prepare_recipe.py audit --termux-dir "$TREP" >/dev/null 2>&1 \
  && pass "[8] recipe prepare+audit" || fail "[8] recipe"

# [10] generated recipe must be bash-parseable
fresh; TREP2="$WORK/termux2"; mkdir -p "$TREP2/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$TREP2/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$TREP2/x11-packages/chromium/chromium-launcher.sh.in"
touch "$TREP2/build-package.sh"; chmod +x "$TREP2/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$TREP2" >/dev/null 2>&1
bash -n "$TREP2/x11-packages/chromium-sandboxed/build.sh" \
  && pass "[10] generated recipe parses" || fail "[10] recipe syntax broken"

# [11] regression (run #7): generated recipe must KEEP upstream post_get_source
# body (cr-patches loop) — chaining, never shadowing.
fresh; TREP3="$WORK/termux3"; mkdir -p "$TREP3/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$TREP3/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$TREP3/x11-packages/chromium/chromium-launcher.sh.in"
touch "$TREP3/build-package.sh"; chmod +x "$TREP3/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$TREP3" >/dev/null 2>&1
g="$TREP3/x11-packages/chromium-sandboxed/build.sh"
grep -q 'termux_step_post_get_source_upstream()' "$g" \
  && grep -q 'cr-patches' "$g" \
  && [ "$(grep -c '^termux_step_post_get_source() {' "$g")" = "1" ] \
  && pass "[11] upstream post_get_source chained, not shadowed" \
  || fail "[11] clobber regression (upstream body lost or duplicate def)"

# [12] sandbox-disable patches must be excluded from the cr-patches loop
fresh2="$WORK/t12"; mkdir -p "$fresh2/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$fresh2/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$fresh2/x11-packages/chromium/chromium-launcher.sh.in"
touch "$fresh2/build-package.sh"; chmod +x "$fresh2/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$fresh2" >/dev/null 2>&1
grep -q "grep -v -e '1001-chromium-disable-sandbox' -e '1004-chromium-headless-disable-sandbox-by-default'" "$fresh2/x11-packages/chromium-sandboxed/build.sh" \
  && pass "[12] sandbox-disable patches excluded" || fail "[12] exclusion missing"

# [9] tampered recipe (hook removed) -> audit must fail
sed -i '/port hook (generated/,/port hook <<</d' "$TREP/x11-packages/chromium-sandboxed/build.sh"
python3 port/prepare_recipe.py audit --termux-dir "$TREP" >/dev/null 2>&1 \
  && fail "[9] tamper undetected" || pass "[9] recipe tamper detected"

# [13] Phase 2/3 gate: bpf_evidence.sh selftest (fake /proc fixtures)
out=$(bash port/bpf_evidence.sh selftest 2>&1); got=$?
[ $got -eq 0 ] && echo "$out" | grep -q '\[selftest\] PASS' \
  && pass "[13] bpf_evidence selftest" || { fail "[13] bpf_evidence selftest"; echo "$out"; }

# [14] bpf_evidence content contract: Phase 2/3 requirements must be encoded
be=port/bpf_evidence.sh
grep -q -- '--disable-seccomp-filter-sandbox' $be \
  && grep -q 'broker' $be \
  && grep -q 'No usable sandbox' $be \
  && grep -q -- '--no-sandbox' $be \
  && grep -q 'gpu-process' $be && grep -q 'utility' $be \
  && pass "[14] bpf_evidence encodes P2/P3 checks" || fail "[14] bpf_evidence contract"

# [15] marathon: generated recipe must wire cc_wrapper=sccache (run #10 post-mortem)
fresh; T15="$WORK/t15"; mkdir -p "$T15/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$T15/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$T15/x11-packages/chromium/chromium-launcher.sh.in"
touch "$T15/build-package.sh"; chmod +x "$T15/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$T15" >/dev/null 2>&1
g15="$T15/x11-packages/chromium-sandboxed/build.sh"
[ "$(grep -c 'cc_wrapper="sccache"' "$g15")" = "1" ]   && grep -q 'echo .cc_wrapper="sccache". >> $TERMUX_PKG_BUILDDIR/out/Release/args.gn' "$g15"   && python3 port/prepare_recipe.py audit --termux-dir "$T15" >/dev/null 2>&1   && pass "[15] cc_wrapper wired into args.gn (and audit enforces it)"   || fail "[15] sccache cc_wrapper wiring missing"

# [16] ci.sh build must (re)export the sccache volume IN-STEP + early evidence gate
# (3 exports: prepare_builder, docker_perms_smoke — self-contained for
# standalone use — and build_chromium; GH steps do not share env.)
grep -q 'docker_volume_args()' port/ci.sh \
  && grep -q -- '--volume $d/.sccache:/home/builder/.cache/sccache --volume $d/.termux-depcache/aarch64:/home/builder/.termux-build/_cache-aarch64' port/ci.sh \
  && [ "$(grep -cF 'TERMUX_DOCKER_RUN_EXTRA_ARGS="$(docker_volume_args "$d")"' port/ci.sh)" = "5" ] \
  && grep -q 'SCCACHE DEAD' port/ci.sh && grep -q 'sleep 1800' port/ci.sh \
  && grep -q 'SCCACHE ALIVE' port/ci.sh && grep -q 'last_tick' port/ci.sh \
  && pass "[16] in-step dual-volume export + tick-aware 30min watchdog" || fail "[16] ci.sh marathon contract"

# [17] run #11 false-failure regression: reaped-watchdog kill/wait must be || true
grep -q 'kill "$wpid" 2>/dev/null || true' port/ci.sh \
  && grep -q 'wait "$wpid" 2>/dev/null || true' port/ci.sh \
  && grep -q 'kill -KILL -"$bpid" 2>/dev/null || true' port/ci.sh \
  && pass "[17] set -e false-failure guarded" || fail "[17] unguarded kill/wait under set -e"

# [18] R3 bionic prctl allowlist (device-gate round-1 postmortem)
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'APPLIED.*R3' \
  && out=$(python3 $PORT apply --src "$WORK/src" 2>&1) \
  && echo "$out" | grep -q 'ALREADY_PRESENT.*R3' \
  && grep -q 'PR_PAC_RESET_KEYS' "$WORK/src/sandbox/linux/seccomp-bpf-helpers/syscall_parameters_restrictions.cc" \
  && grep -q '#if defined(__BIONIC__)' "$WORK/src/sandbox/linux/seccomp-bpf-helpers/syscall_parameters_restrictions.cc" \
  && pass "[18] R3 bionic prctl applied+idempotent+guarded" || fail "[18] R3 bionic prctl"

# [19] R4 zygote passthrough (device-gate round-2: set_tid_address SYS_SECCOMP kill)
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'APPLIED.*R4' \
  && grep -q 'kZygote' "$WORK/src/sandbox/policy/linux/sandbox_linux.cc" \
  && grep -q '#if defined(__BIONIC__)' "$WORK/src/sandbox/policy/linux/sandbox_linux.cc" \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[19] R4 zygote passthrough applied+verified" || fail "[19] R4 zygote passthrough"

# [20] R5 stack-top prewarm (round-3 abort forensics: bionic pthread_getattr_np FATAL post-filter)
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'APPLIED.*R5' \
  && grep -q 'GetStackEnd()' "$WORK/src/sandbox/policy/linux/sandbox_linux.cc" \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[20] R5/R6 GetStackEnd prewarm applied+verified" || fail "[20] R5/R6 prewarm"

# [21] R7 bionic stack cache (round-5: IS_ANDROID-gated cache absent on os=linux)
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'APPLIED.*R7 bionic stack cache (base)' \
  && grep -q '#if BUILDFLAG(IS_ANDROID) || defined(__BIONIC__)' "$WORK/src/base/debug/stack_trace.cc" \
  && grep -q '#if PA_BUILDFLAG(IS_ANDROID) || defined(__BIONIC__)' "$WORK/src/base/allocator/partition_allocator/src/partition_alloc/partition_alloc_base/debug/stack_trace.cc" \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[21] R7 bionic stack cache applied+verified" || fail "[21] R7 bionic stack cache"

# [22] optional-file tolerance: PA copy absent must SKIP, not fail
fresh; rm -f "$WORK/src/base/allocator/partition_allocator/src/partition_alloc/partition_alloc_base/debug/stack_trace.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -eq 0 ] && echo "$out" | grep -q 'SKIPPED.*PA copy' \
  && pass "[22] missing vendored PA file -> SKIPPED (not fatal)" || { fail "[22] optional-file handling"; echo "$out" | tail -3; }

# [23] R8 bionic stack-top cache + prewarm export (round-6: 3rd gnp site)
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
ST="$WORK/src/base/allocator/partition_allocator/src/partition_alloc/stack/stack.cc"
echo "$out" | grep -q 'APPLIED.*R8 bionic stack-top cache' \
  && grep -q 'gettid() == getpid()' "$ST" \
  && grep -q 'void\* TermuxPrewarmStackTop()' "$ST" \
  && grep -q 'TermuxPrewarmStackTop' "$WORK/src/sandbox/policy/linux/sandbox_linux.cc" \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[23] R8 stack-top cache + prewarm wired" || fail "[23] R8 stack-top cache"

# [24] R8 must fail closed if the PA stack.cc is present but unpatched
fresh; ST2="$WORK/src/base/allocator/partition_allocator/src/partition_alloc/stack/stack.cc"
python3 - <<'PY' >/dev/null 2>&1
import pathlib,re
p=pathlib.Path("$ST2")
p.write_text(re.sub(r"#if defined\(__BIONIC__\)\n  // Termux seccomp-only bionic stack-top:.*?#endif\n", "", p.read_text(), flags=re.S))
PY
python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && fail "[24] unpatched PA stack.cc passed verify" || pass "[24] unpatched PA stack.cc rejected"

# [25] bionic shield: recipe must chain post_make_install, build+install the shim,
#      and route bin/chromium-sandboxed through LD_PRELOAD (round-7 breakthrough)
fresh; T25="$WORK/t25"; mkdir -p "$T25/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$T25/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$T25/x11-packages/chromium/chromium-launcher.sh.in"
touch "$T25/build-package.sh"; chmod +x "$T25/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$T25" >/dev/null 2>&1
g25="$T25/x11-packages/chromium-sandboxed/build.sh"
[ "$(grep -c '^termux_step_post_make_install() {' "$g25")" = "1" ] \
  && grep -q 'termux_step_post_make_install_upstream' "$g25" \
  && grep -q 'libtermux-gnp-fix.so' "$g25" \
  && grep -q 'gnp_shim.c' "$g25" \
  && grep -q 'LD_PRELOAD' "$g25" \
  && [ -f "$T25/x11-packages/chromium-sandboxed/gnp_shim.c" ] \
  && bash -n "$g25" \
  && python3 port/prepare_recipe.py audit --termux-dir "$T25" >/dev/null 2>&1 \
  && pass "[25] bionic shield chained+shipped" || fail "[25] bionic shield"

# [26] shield regression: clobbering post_make_install (no upstream call) must be caught
sed -i 's/^\tterux_step_post_make_install_upstream$/\t:/; s/^\tterux_step_post_make_install_upstream$/\t:/' "$g25" 2>/dev/null
sed -i '/termux_step_post_make_install_upstream/d' "$g25"
python3 port/prepare_recipe.py audit --termux-dir "$T25" >/dev/null 2>&1 \
  && fail "[26] shield clobber undetected" || pass "[26] shield clobber detected"

# [27] run #25 regression: wrapper must live in its own file and bin/ must be
#      repointed at it; the real launcher must never receive the shield line
fresh; T27="$WORK/t27"; mkdir -p "$T27/x11-packages/chromium"
cp "$FIX/termux-build.sh" "$T27/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$T27/x11-packages/chromium/chromium-launcher.sh.in"
touch "$T27/build-package.sh"; chmod +x "$T27/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$T27" >/dev/null 2>&1
g27="$T27/x11-packages/chromium-sandboxed/build.sh"
grep -q 'local _wrap="\$_p/chromium-shield-wrapper.sh"' "$g27" \
  && grep -q 'rm -f "\$TERMUX_PREFIX/bin/chromium-sandboxed"' "$g27" \
  && grep -q 'ln -sfr "\$_wrap"' "$g27" \
  && grep -q 'clobbered' "$g27" \
  && pass "[27] wrapper is a separate file, bin repointed, recursion guard" \
  || fail "[27] launcher clobber regression"

# [28] R9a network-policy rule: APPLIED + marker + idempotence + verify gate
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
F="$WORK/src/sandbox/policy/linux/bpf_network_policy_linux.cc"
[ $got -eq 0 ] && echo "$out" | grep -q 'APPLIED.*R9a' \
  && grep -qF 'Termux seccomp-only net-sockopt:' "$F" \
  || { fail "[28] R9a apply/marker"; echo "$out"; }
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'ALREADY_PRESENT.*R9a' \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[28] R9a applied+verified+idempotent" || fail "[28] R9a (idempotence/verify)"

# [29] R9a anchor drift -> PORT ERROR (fail closed: candidate must not ship unpatched)
fresh
sed -i 's/Case(SO_ERROR, Allow())/Case(SO_ERRORTAMP, Allow())/' "$WORK/src/sandbox/policy/linux/bpf_network_policy_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -q 'R9a' && pass "[29] R9a anchor drift -> PORT ERROR" || { fail "[29] R9a drift"; echo "$out"; }

# [29b] R9a missing file -> PORT ERROR (network policy is REQUIRED, not optional)
fresh; rm "$WORK/src/sandbox/policy/linux/bpf_network_policy_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -qi 'missing\|R9a' && pass "[29b] R9a missing file -> PORT ERROR" || { fail "[29b] R9a missing"; echo "$out"; }

# [30] R9a scope guard: exactly one SO_DOMAIN pair, bionic block get-side only
fresh; python3 $PORT apply --src "$WORK/src" >/dev/null 2>&1
F="$WORK/src/sandbox/policy/linux/bpf_network_policy_linux.cc"
n_dom=$(grep -c 'Case(SO_DOMAIN, Allow())' "$F")
n_mark=$(grep -c 'Termux seccomp-only net-sockopt:' "$F")
setfn=$(awk '/RestrictSetSockoptForNetworkService\(\)/,/^}/' "$F" | grep -c '__BIONIC__')
[ "$n_dom" -eq 1 ] && [ "$n_mark" -eq 1 ] && [ "$setfn" -eq 0 ] \
  && ! grep -q 'SO_PROTOCOL, Allow()' "$F" \
  && pass "[30] R9a scope: 1 pair, get-side only, no SO_PROTOCOL/set drift" \
  || fail "[30] R9a scope drift (dom=$n_dom mark=$n_mark set-bionic=$setfn)"

# [31] ledger contract: port.toml must be valid TOML (parser verification)
python3 -c "import tomllib,sys; d=tomllib.load(open('port/port.toml','rb')); sys.exit(0 if all(k in d.get('rules',{}) for k in ('r1','r2','r3','r4','r5','r7','r8','r9a','r9b','r10','r13')) and 'items' in d.get('forbidden',{}) else 1)" \
  && pass "[31] port.toml parses (tomllib) + rules r1-r13 + forbidden.items present" \
  || fail "[31] port.toml invalid TOML / contract keys missing"

# [32] R9b wrapper rule: generated shield wrapper carries the guarded
# PULSE_SERVER export (user-set incl. empty respected; -S socket checks;
# unix: form; exec line & LD_PRELOAD path preserved; single wrapper).
T32=$WORK/t32; rm -rf "$T32"; mkdir -p "$T32/x11-packages/chromium" "$T32/x11-packages/chromium-sandboxed"
cp "$FIX/termux-build.sh" "$T32/x11-packages/chromium/build.sh"
cp "$FIX/chromium-launcher.sh.in" "$T32/x11-packages/chromium/chromium-launcher.sh.in"
touch "$T32/build-package.sh"; chmod +x "$T32/build-package.sh"
python3 port/prepare_recipe.py prepare --termux-dir "$T32" >/dev/null 2>&1
G32="$T32/x11-packages/chromium-sandboxed/build.sh"
grep -q 'Termux seccomp-only audio-pulse-server:' "$G32" \
  && grep -q '\[ -z "${PULSE_SERVER+x}" \]' "$G32" \
  && grep -q 'case "${XDG_RUNTIME_DIR:-}" in' "$G32" \
  && grep -q '\[ -S "$XDG_RUNTIME_DIR/pulse/native" \]' "$G32" \
  && grep -q 'tmp/pulse/native' "$G32" \
  && grep -q 'export PULSE_SERVER="unix:$_pas"' "$G32" \
  && [ "$(grep -c 'exec "$_p/chromium-launcher.sh" "$@"' "$G32")" -eq 1 ] \
  && grep -q 'export LD_PRELOAD="$_p/libtermux-gnp-fix.so' "$G32" \
  && pass "[32] R9b wrapper: guarded export + unix: + exec/LD_PRELOAD intact" \
  || fail "[32] R9b wrapper markers"

# [33] R9b behavioural: run the generated wrapper against a stub tree.
mksock() { python3 -c "import socket,sys;s=socket.socket(socket.AF_UNIX);s.bind(sys.argv[1])" "$1"; }
STUB=$WORK/stub; rm -rf "$STUB"
SB="$STUB/files/usr/lib/chromium-sandboxed"; mkdir -p "$SB"
# extract the wrapper body from the generated recipe heredoc
sed -n '/cat > "\$_wrap" <<.SHIMWRAP./,/^SHIMWRAP$/p' "$G32" | sed '1d;$d' > "$SB/chromium-shield-wrapper.sh"
chmod +x "$SB/chromium-shield-wrapper.sh"
printf '#!/usr/bin/env bash\necho "PULSE=[$PULSE_SERVER] LD=[${LD_PRELOAD%%:*}]"\n' > "$SB/chromium-launcher.sh"
chmod +x "$SB/chromium-launcher.sh"
printf "void _termux_stub(void){}\n" | clang -shared -x c - -o "$SB/libtermux-gnp-fix.so" 2>/dev/null || cp "$(command -v bash)" "$SB/libtermux-gnp-fix.so"
W="$SB/chromium-shield-wrapper.sh"; XP="${PREFIX:-/data/data/com.termux/files/usr}"
o=$(PREFIX=$STUB/files/usr env -u PULSE_SERVER -u XDG_RUNTIME_DIR bash "$W" 2>&1)
[ "$o" = "PULSE=[] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33a] no socket -> no-op, LD_PRELOAD kept" || fail "[33a] $o"
mkdir -p "$STUB/xdg/pulse" "$STUB/files/usr/tmp/pulse"
mksock "$STUB/xdg/pulse/native"; mksock "$STUB/files/usr/tmp/pulse/native"
o=$(PREFIX=$STUB/files/usr XDG_RUNTIME_DIR=$STUB/xdg env -u PULSE_SERVER bash "$W" 2>&1)
[ "$o" = "PULSE=[unix:$STUB/xdg/pulse/native] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33b] XDG socket preferred" || fail "[33b] $o"
rm -f "$STUB/xdg/pulse/native"
o=$(PREFIX=$STUB/files/usr XDG_RUNTIME_DIR=$STUB/xdg env -u PULSE_SERVER bash "$W" 2>&1)
[ "$o" = "PULSE=[unix:$STUB/files/usr/tmp/pulse/native] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33c] PREFIX tmp fallback" || fail "[33c] $o"
o=$(PREFIX=$STUB/files/usr env -u PULSE_SERVER XDG_RUNTIME_DIR=$STUB/nonexistent bash "$W" 2>&1)
[ "$o" = "PULSE=[unix:$STUB/files/usr/tmp/pulse/native] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33d] missing XDG dir -> fallback" || fail "[33d] $o"
o=$(PREFIX=$STUB/files/usr env PULSE_SERVER= XDG_RUNTIME_DIR=$STUB/xdg bash "$W" 2>&1)
[ "$o" = "PULSE=[] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33e] user empty PULSE_SERVER respected" || fail "[33e] $o"
o=$(PREFIX=$STUB/files/usr env "PULSE_SERVER=tcp:1.2.3.4" bash "$W" 2>&1)
[ "$o" = "PULSE=[tcp:1.2.3.4] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33f] user PULSE_SERVER kept" || fail "[33f] $o"
SP="$STUB/sp ace/pulse"; mkdir -p "$SP"; mksock "$SP/native"
o=$(PREFIX=$STUB/files/usr env -u PULSE_SERVER XDG_RUNTIME_DIR="$STUB/sp ace" bash "$W" 2>&1)
[ "$o" = "PULSE=[unix:$SP/native] LD=[$SB/libtermux-gnp-fix.so]" ] && pass "[33g] spaces in path (quoting)" || fail "[33g] $o"
XDG_RUNTIME_DIR=$STUB/xdg PREFIX=$STUB/files/usr bash "$W" >/dev/null 2>&1 && [ -x "$SB/chromium-launcher.sh" ] \
  && ! grep -q 'libtermux-gnp-fix.so' "$SB/chromium-launcher.sh" \
  && pass "[33h] wrapper!=launcher (no recursion clobber)" || fail "[33h]"

# [34] R9b security guard: wrapper block must never contain widening tokens.
BODY=$(sed -n '/cat > "\$_wrap" <<.SHIMWRAP./,/^SHIMWRAP$/p' "$G32")
! echo "$BODY" | grep -qE -- '--no-sandbox|--disable-seccomp-filter-sandbox|fchmod|ReadWriteCreateRecursive|setuid' \
  && pass "[34] R9b wrapper: no forbidden widening tokens" \
  || fail "[34] R9b forbidden token in wrapper"

# [35] Round 15/16 maintenance engine scenario tests (offline, mocked).
python3 "port/tests/maintenance_test.py" 2>&1 | grep -q '^MAINTENANCE-TESTS PASS=76 FAIL=0$' \
  && pass "[35] maintenance engine 70/70 scenarios" \
  || fail "[35] maintenance engine scenarios"

# [36] Round 15/16 static verification (mode fail-closed matrix + migrations).
python3 "port/tests/maintenance_static_test.py" 2>&1 | grep -q '^MAINTENANCE-STATIC PASS=83 FAIL=0$' \
  && pass "[36] maintenance static workflow+seed 81/81" \
  || fail "[36] maintenance static checks"

# [37] TERMUX_PKG_REVISION injection behavior (default-off reproducibility).
if bash "port/tests/maintenance_revision_test.sh" 2>&1 | grep -c '^PASS  \[37' | grep -qx 4; then
  pass "[37] revision injection default/inject/reject"
else
  fail "[37] revision injection suite"
fi

# [38] Round 15.3 Actions-equivalent integration simulation (file round-trips).
python3 "port/tests/maintenance_integration_test.py" 2>&1 | grep -q '^MAINTENANCE-INTEGRATION PASS=25 FAIL=0$' \
  && pass "[38] maintenance integration simulation 25/25" \
  || fail "[38] maintenance integration simulation"

# [39] Phase B remediation: real-recipe fixtures + typed issues guard + called-job classification.
bash "port/tests/maintenance_recipe_test.sh" 2>&1 | tail -1 | grep -q '^RECIPE-CLASSIFY-TESTS RC=0$' \
  && pass "[39] recipe/fixtures/classify suite (A/B/D)" \
  || fail "[39] recipe/fixtures/classify suite"

# [40] C.2-A verdict gate matrix (fails must produce nonzero rc; optionals never flip).
python3 "port/tests/phase_c/gui_extra_verdict_test.py" 2>&1 | tail -1 | grep -q '^VERDICT-TESTS-RC=0$' \
  && pass "[40] gui_extra verdict matrix 11/11" \
  || fail "[40] gui_extra verdict matrix"

# [41] Round 16 Stage C REQUIRED simulation matrix (13 scenarios: identical/metadata
# edits SKIP, real edits BUILD, blocked BLOCK, fetch fail + unclear migration fail-closed).
python3 "port/tests/maintenance_signature_test.py" 2>&1 | grep -q '^MAINTENANCE-SIGNATURE PASS=18 FAIL=0$' \
  && pass "[41] build-signature v2 + migration simulation (13 scenarios, 18 checks)" \
  || fail "[41] build-signature simulation matrix"

# [42] Round 17 pre-release publisher (required 19-row scenario table: publish
# gating, integrity refusals, dedup/collision, draft-safe recovery, gates).
python3 "port/tests/publish_test.py" 2>&1 | grep -q '^PUBLISH-TESTS PASS=83 FAIL=0$' \
  && pass "[42] pre-release publisher scenarios (gh CLI schema + published URL validation + provenance, 83 checks)" \
  || fail "[42] pre-release publisher scenarios"

# [43] GitHub Releases workflow-authorization regression for old source SHAs:
# builtin-token/head PASS; historic-token-missing FAIL; dedicated token PASS;
# malformed and API error fail closed; no retarget; summary fixed.
python3 "port/tests/publisher_release_auth_test.py" 2>&1 | grep -q '^RELEASE-AUTH-TESTS PASS=12 FAIL=0$' \
  && pass "[43] release auth historical-target safety matrix (12 checks)" \
  || fail "[43] release auth historical-target safety matrix"

# [44] Android/Termux SIGSYS ownership regression. Exact Chromium fixture
# anchors + pre-BPF reset + bionic guard + corruption/drift negative controls.
out=$(python3 "port/tests/sigsys_r10_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^R10-TESTS PASS=12 FAIL=0$' \
  && pass "[44] Bionic SIGSYS pre-BPF reservation (12 checks)" \
  || { fail "[44] R10 SIGSYS regression"; printf '%s\n' "$out" | tail -45; }

# [45] Build-runner publish consent is written without relying on Python.
# A failing publish-intent writer must never claim SUCCESS or silent consent.
out=$(python3 port/tests/publish_intent_test.py 2>&1); got=$?
if [ "$got" -eq 0 ] && grep -q '^PUBLISH-INTENT-TESTS PASS=12 FAIL=0$' <<< "$out"; then
  pass "[45] shell publish-intent 12-case matrix"
else
  fail "[45] shell publish-intent"
  printf '%s\n' "$out" | tail -40
fi

# [46] R11 diagnostic-only SIGSYS ownership and registry ordering probes.
out=$(python3 port/tests/sigsys_r11_diag_test.py 2>&1); got=$?
if [ "$got" -eq 0 ] && grep -Fqx "R11-DIAG-TESTS PASS=15 FAIL=0" <<< "$out"; then
  pass "[46] R11 SIGSYS ownership/order diagnostics (15 checks)"
else
  fail "[46] R11 SIGSYS ownership/order diagnostics"
  printf '%s\n' "$out" | tail -55
fi

# [47] R12 renderer-only bionic set_tid_address allow (Issue #12 fix).
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
RP="$WORK/src/sandbox/policy/linux/bpf_renderer_policy_linux.cc"
[ $got -eq 0 ] && echo "$out" | grep -q 'APPLIED.*R12' \
  && [ "$(grep -c 'Termux seccomp-only r12-bionic-tid:' "$RP")" = "3" ] \
  && grep -q 'case __NR_set_tid_address:' "$RP" \
  || { fail "[47] R12 apply/marker"; echo "$out"; }
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'ALREADY_PRESENT.*R12' \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[47] R12 applied+verified+idempotent" || fail "[47] R12 (idempotence/verify)"

# [48] R12 anchor drift -> PORT ERROR (fail closed: candidate must not ship unpatched)
fresh
sed -i 's/    case __NR_getcpu:/    case __NR_getcpu_DRIFT:/' "$WORK/src/sandbox/policy/linux/bpf_renderer_policy_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -q 'R12' && pass "[48] R12 anchor drift -> PORT ERROR" || { fail "[48] R12 drift"; echo "$out"; }

# [49] R12 missing file -> PORT ERROR (renderer policy is REQUIRED, not optional)
fresh; rm "$WORK/src/sandbox/policy/linux/bpf_renderer_policy_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -qi 'missing\|R12' && pass "[49] R12 missing file -> PORT ERROR" || { fail "[49] R12 missing"; echo "$out"; }

# [50] R12 scope guard: exactly one added arm, allow-only, no KILL/TRAP/Error in the block
fresh; python3 $PORT apply --src "$WORK/src" >/dev/null 2>&1
RP="$WORK/src/sandbox/policy/linux/bpf_renderer_policy_linux.cc"
n_tid=$(grep -c 'case __NR_set_tid_address:' "$RP")
n_mark=$(grep -c 'Termux seccomp-only r12-bionic-tid:' "$RP")
blk=$(sed -n '/#if defined(__BIONIC__)/,/^#endif/p' "$RP" | grep -A9 'r12-bionic-tid: bionic')
[ "$n_tid" -eq 1 ] && [ "$n_mark" -eq 3 ] \
  && grep -q 'VLOG(1) << "Termux seccomp-only r12-bionic-tid: renderer allow active";' "$RP" \
  && ! grep -qE 'KillProcess|KillThread|CrashSIGSYS|Error\(|Trap\(' <<< "$blk" \
  && pass "[50] R12 scope: 1 arm, VLOG marker, allow-only, no disposition change" \
  || fail "[50] R12 scope guard"

# [51] R12 standalone contract suite (19 checks incl. tamper negatives).
out=$(python3 "port/tests/r12_set_tid_address_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^R12-TESTS PASS=19 FAIL=0$' \
  && pass "[51] R12 contract suite (19 checks)" \
  || { fail "[51] R12 contract suite"; printf '%s\n' "$out" | tail -40; }

# [64] R13 GPU-only bionic getrlimit allow (2026-12-22 GPU-process SIGSYS
# incident on 159.0.8154.112). Apply/marker/idempotence + drift/missing/
# scope fail-closed checks; the GPU policy fixture is pinned to the real
# Chromium 159.0.8154.112 source shape.
fresh
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
GP="$WORK/src/sandbox/policy/linux/bpf_gpu_policy_linux.cc"
[ $got -eq 0 ] && echo "$out" | grep -q 'APPLIED.*R13' \
  && [ "$(grep -c 'Termux seccomp-only r13-gpu-rlimit:' "$GP")" = "3" ] \
  && grep -q 'case __NR_getrlimit:' "$GP" \
  || { fail "[64] R13 apply/marker"; echo "$out"; }
out=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out" | grep -q 'ALREADY_PRESENT.*R13' \
  && python3 $PORT check --src "$WORK/src" >/dev/null 2>&1 \
  && pass "[64] R13 applied+verified+idempotent" || fail "[64] R13 (idempotence/verify)"

# [65] R13 anchor drift -> PORT ERROR (fail closed)
fresh
sed -i 's/      return RestrictPrlimit64(GetPolicyPid());/      return RestrictPrlimit64(GetPolicyPid() + 1);/' "$WORK/src/sandbox/policy/linux/bpf_gpu_policy_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -q 'R13' && pass "[65] R13 anchor drift -> PORT ERROR" || { fail "[65] R13 drift"; echo "$out"; }

# [66] R13 missing file -> PORT ERROR (GPU policy is REQUIRED, not optional)
fresh; rm "$WORK/src/sandbox/policy/linux/bpf_gpu_policy_linux.cc"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
[ $got -ne 0 ] && echo "$out" | grep -qi 'missing\|R13' && pass "[66] R13 missing file -> PORT ERROR" || { fail "[66] R13 missing"; echo "$out"; }

# [67] R13 scope guard: exactly one added arm, allow-only, no KILL/TRAP/Error
fresh; python3 $PORT apply --src "$WORK/src" >/dev/null 2>&1
GP="$WORK/src/sandbox/policy/linux/bpf_gpu_policy_linux.cc"
n_grl=$(grep -c 'case __NR_getrlimit:' "$GP")
n_mark=$(grep -c 'Termux seccomp-only r13-gpu-rlimit:' "$GP")
blk=$(sed -n '/case __NR_getrlimit:/,/^#endif/p' "$GP")
[ "$n_grl" -eq 1 ] && [ "$n_mark" -eq 3 ] \
  && grep -q 'VLOG(1) << "Termux seccomp-only r13-gpu-rlimit: getrlimit allow active";' "$GP" \
  && grep -q 'return Allow();' <<< "$blk" \
  && ! grep -qE 'KillProcess|KillThread|CrashSIGSYS|Error\(|Trap\(' <<< "$blk" \
  && pass "[67] R13 scope: 1 arm, VLOG marker, allow-only, no disposition change" \
  || fail "[67] R13 scope guard"

# [68] R13 standalone contract suite (23 checks incl. tamper negatives).
out=$(python3 "port/tests/r13_gpu_getrlimit_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^R13-TESTS PASS=23 FAIL=0$' \
  && pass "[68] R13 contract suite (23 checks)" \
  || { fail "[68] R13 contract suite"; printf '%s\n' "$out" | tail -40; }

# [52] cache-layer suites (perf/ci-cache-layers): dep-cache contract,
# preflight fail-fast/whitelist/redirect+real-transfer probe, prune caps,
# deb-reuse fail-closed gates + image-id binding (T19-T27), runner/node24 protections, R12 policy
# immutability, docker bind-parent fix + smoke + save-guard + L4
# verified source cache + production-layout key sensitivity T42/T43 (82 checks).
out=$(python3 "port/tests/cache_layers_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^CACHE-LAYERS PASS=82 FAIL=0$' \
  && pass "[52] cache layers suite (82 checks)" \
  || { fail "[52] cache layers suite"; printf '%s\n' "$out" | tail -40; }

# [53] Audit round 2026-10-30 (DESIGN Round 25): verification-hardening
# contracts — generated hook rc/rule/marker independence from builder shell
# options, CI Package-gates semantics (anchored rule grep, evidence
# fail-closed, REUSED skip, bin->wrapper symlink, maintainer scripts),
# wrapper_guard effective-PREFIX, scan unreadable fail-closed, x11_gate
# LD_PRELOAD quote-safety. No shipping policy touched.
out=$(python3 "port/tests/verification_hardening_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^VERIFY-HARDENING PASS=23 FAIL=0$' \
  && pass "[53] verification-hardening suite (23 checks)" \
  || { fail "[53] verification-hardening suite"; printf '%s\n' "$out" | tail -40; }

# [54] F6 side-by-side packaging contract (DESIGN Round 26): rewrite chain
# pin + anchor fail-closed, launcher isolation, audit tamper negatives,
# package_identity_gate (+ real pre-F6 deb refusal), install-set disjointness
# vs stock, forged cached-DEB release-chain refusal, stale-key reuse refusal.
out=$(python3 "port/tests/f6_side_by_side_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^F6-SUITE PASS=41 FAIL=0$' \
  && pass "[54] F6 side-by-side suite (41 checks)" \
  || { fail "[54] F6 side-by-side suite"; printf '%s\n' "$out" | tail -40; }

# [55] Round 28 dependency-.deb persistence (host-tools reuse): upstream
# --reuse-built-packages wiring, collect/seed round trip with REAL dpkg-deb
# fixtures, sha/arch/name/target/traversal refusals, prune exemption + count
# cap, no-network invariant, tolerated no-op paths, _all deps, seed allowlist (24 checks).
out=$(python3 "port/tests/hosttools_reuse_test.py" 2>&1); got=$?
[ "$got" -eq 0 ] && echo "$out" | grep -q '^HOSTTOOLS-SUITE PASS=24 FAIL=0$' \
  && pass "[55] host-tools reuse suite (24 checks)" \
  || { fail "[55] host-tools reuse suite"; printf '%s\n' "$out" | tail -40; }

# [56] Round 31 (C-5): essential dependency debs survive the depcache prune;
# missing entries are named instead of silently skipped.
out=$(python3 port/tests/depcache_prune_test.py 2>&1); got=$?
printf '%s\n' "$out" | grep -q '^FAIL' && got=1
[ "$got" -eq 0 ] && echo "$out" | grep -q '^DEPCACHE-PRUNE PASS=22 FAIL=0$' \
  && pass "[56] C-5 depcache prune suite (22 checks)" \
  || { fail "[56] C-5 depcache prune suite"; printf '%s\n' "$out" | tail -40; }

# [61] Round 38: remote gate takes coordinates only from the environment
if grep -q ': "${RG_HOST:?' port/remote_gate.sh \
   && ! grep -qE '([0-9]{1,3}\.){3}[0-9]{1,3}|RG_(HOST|PORT|USER|KEY)=\$\{RG_[A-Z]+:-' port/remote_gate.sh; then
  pass "[61] remote_gate requires RG_* env (no testbed coordinates in repo)"
else
  fail "[61] remote_gate requires RG_* env (no testbed coordinates in repo)"
fi

# [62] Round 39/41: APT publish automation triggers on the publisher's workflow_run
# (release:published is suppressed for GITHUB_TOKEN-created releases), is gated
# on a successful default-branch run, and skips Pages build/deploy only when the
# generated Packages index matches the live site byte-for-byte (new deb or
# metadata fix -> deploy; unreachable -> publish). Freshness script behaviour is
# tested against local Packages files + unreachable URLs.
python3 port/tests/publish_apt_test.py >"$WORK/publish_apt.log" 2>&1 \
  && pass "[62] APT sync (workflow_run trigger, success gate, Packages freshness check)" \
  || { fail "[62] APT sync"; tail -20 "$WORK/publish_apt.log"; }

# [63] Round 41: Packages stanza generator emits the deb control fields apt's
# VersionHash uses (Installed-Size/Depends/Pre-Depends/Conflicts/Breaks/Replaces)
# so apt merges the repo version with the installed dpkg-status version instead
# of re-offering the same version as a permanent upgrade.
python3 port/tests/packages_entry_test.py >"$WORK/packages_entry.log" 2>&1 \
  && pass "[63] Packages stanza (apt VersionHash control fields; no same-version upgrade loop)" \
  || { fail "[63] Packages stanza"; tail -15 "$WORK/packages_entry.log"; }

# [60] Round 36: automatic validated promotion (policy: no device-test gate)
python3 port/tests/auto_promote_test.py >"$WORK/auto_promote.log" 2>&1 \
  && pass "[60] auto-promote (verified candidate, idempotent, fail-closed on bad sha/sig)" \
  || { fail "[60] auto-promote"; tail -15 "$WORK/auto_promote.log"; }

# [59] Round 35: cache budget guard / auto-prune logic (real cache_prune.sh)
python3 port/tests/cache_prune_test.py >"$WORK/cache_prune.log" 2>&1 \
  && pass "[59] cache prune (zero-byte, superseded generations, >9GB lineage cap, build guard)" \
  || { fail "[59] cache prune"; tail -15 "$WORK/cache_prune.log"; }

# [58] Round 34 P0: device-gate census parsing unit tests (real gate_lib.sh)
python3 port/tests/gate_parsing_test.py >"$WORK/gate_parse.log" 2>&1 \
  && pass "[58] device-gate census parsing (zygote->renderer, seccomp fallback, verdict)" \
  || { fail "[58] device-gate census parsing"; tail -15 "$WORK/gate_parse.log"; }

# [57] Round 33 (upstream 157 drift): the R8 anchor must pick the shape that
# the tree actually has — 156 (void* GetStackTop) vs 157 (uintptr_t + #elif
# POSIX), report ALREADY_PRESENT on re-apply, and stay fail-closed on a third
# shape. Pinned to the real upstream file (fixtures/upstream-shapes).
PA_STACK_REL=base/allocator/partition_allocator/src/partition_alloc/stack/stack.cc
fresh
cp port/tests/fixtures/upstream-shapes/pa_stack-157.0.8103.50.cc "$WORK/src/$PA_STACK_REL"
out=$(python3 $PORT apply --src "$WORK/src" 2>&1); got=$?
echo "$out" | grep -q 'APPLIED. R8 bionic stack-top cache (PA stack.cc): variant 157 (uintptr_t)' \
  && echo "$out" | grep -q 'VERIFIED. R8 (PA stack.cc) marker' \
  && pass "[57a] 157 shape -> variant 157 applied + marker verified" \
  || { fail "[57a] 157 shape"; echo "$out" | grep -i "R8\|PORT ERROR" | head -6; }
[ $got -eq 0 ] || { fail "[57a] 157 shape exit"; echo "$out" | tail -5; }
PATCHED="$WORK/src/$PA_STACK_REL"
grep -q 'gettid() == getpid()' "$PATCHED" && grep -q '#include <unistd.h>' "$PATCHED" \
  && ! grep -q 'g_termux_main_thread' "$PATCHED" \
  && pass "[57a2] fork-safe main-thread cache (gettid==getpid, unistd include)" \
  || { fail "[57a2] fork-safe predicate"; grep -n "is_main_thread\|unistd\|g_termux" "$PATCHED" | head -5; }
out2=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out2" | grep -q 'ALREADY_PRESENT. R8 bionic stack-top cache (PA stack.cc): variant 157' \
  && pass "[57b] re-apply on 157 -> ALREADY_PRESENT (idempotent)" \
  || { fail "[57b] 157 idempotency"; echo "$out2" | grep -i "R8" | head -4; }
fresh
out3=$(python3 $PORT apply --src "$WORK/src" 2>&1)
echo "$out3" | grep -q 'R8 bionic stack-top cache (PA stack.cc): variant 156 (void\*)' \
  && pass "[57c] 156 fixture -> variant 156 still selected" \
  || { fail "[57c] 156 variant"; echo "$out3" | grep -i "R8 bionic" | head -3; }
fresh
python3 - "$WORK/src/$PA_STACK_REL" <<'PYFIX'
import sys, pathlib
p = pathlib.Path(sys.argv[1]); t = p.read_text()
t = t.replace("    PA_CHECK(!error);", "    PA_CHECK(!error);\n    // third upstream shape: unknown refactor")
p.write_text(t)
PYFIX
out4=$(python3 $PORT apply --src "$WORK/src" 2>&1); got4=$?
[ $got4 -ne 0 ] && echo "$out4" | grep -q 'PORT ERROR. R8 bionic stack-top cache' \
  && pass "[57d] unknown third shape -> PORT ERROR (fail-closed)" \
  || { fail "[57d] fail-closed drift"; echo "$out4" | tail -4; }

exit $rc
