# R12 최종 증거 장부 (2026-10-30) — 커밋·SHA256·CI·기기 연결

기준선: PR #27 head `3995f75c` (base 조정 후 `audit/r12-full-verification` @ 9570a3e). 모든 런 publish=false.

## 1. 계보
main → PR#22 `bae53168` → PR#24 `9ecb6e3f` → PR#25 `304faba4`(perf/ci-source-cache) → PR#26 `9570a3e`(audit/r12-full-verification) → **PR#27 `3995f75c`(fix/f6-side-by-side)**.
PR#27 base 경위: 생성 시 `--base perf/ci-source-cache` 지정 → #26이 head-브랜치 스택이라 실base는 #25 브랜치, diff에 #26 커밋 포함(14파일/1171줄). 사용자 승인 후(2026-10-30 23:22 KST) REST PATCH로 base=`audit/r12-full-verification` 조정 → diff **9파일/659줄(F6 전용)** 확인. PR#26/#25/#24/#22 본체 무변경, 전원 OPEN·비병합.

## 2. 커밋 (F6 범위, 9570a3e..3995f75c)
| SHA | 내용 |
|---|---|
| d4ea9af | (hotfix 이식) 레시피 전 경로 격리 + 런처 격리 + 감사 니들 |
| 6278bd7 | (hotfix 이식) package_identity_gate.py 신규 |
| de2a63a | (hotfix 이식+충돌 해소) workflow Package gates 내 배치 |
| 8350d8f | 잠재결함 2건 수정(체인 유실, ./행 크래시) + [54] 30 + fixture/하네스 |
| 3995f75 | 게이트 autogzip 교정(실deb 실측 근거; DENIED 불변) |
(원 hotfix: aebee77/40d7aba/1f7b612 — main@8bee3b5 기준, CI 무실행 이력)

## 3. 산출물·SHA256
| 항목 | 값 |
|---|---|
| DEB `-13` (2·3차 바이트 동일 = 결정적 재현) | `ce8c1bb6d20d4f3b7b4d7f4eb639fdb44a7a5fa409cf24fe5d203e2f6a11302f` |
| chrome (MAIN 검증 대상과 동일) | `2f4881771d65d707b29786acda7bdc51371c61c28ac9048c31cbd34b3be0f2fe` |
| 격리 런처 재작성 결과(CI 로그=로컬 동일) | `b08da8c6ca831ed45e017205fc1fee8b913f1aa5e7a705a17eaba02e1d89e9dd` |
| DEB_KEY(현 브랜치) | `fefa731cb82cccfaa26a89d09bb60d627fe06c2e353ece9f404f356407867353` |
| pre-F6 실 deb(거부 증거) | `93ad9894…`(C3) / `07ee85eb…`(후보) — identity 게이트 stock 경로 열거 거부 실측 |
| 불변 기준 | 설치 `-4` chrome `0b020f44ec93…`(무접촉), 프로필 mtime `2026-10-28 00:20:43`(무변경), termux pin `de1dd3d1…`, IMAGE_FP `4580667f…` |
저장 위치: `artifacts-f6/build-41022366268/`, `artifacts-f6/run3/`, 사전 아티팩트 `artifacts*/`.

## 4. 실 CI 런 (fix/f6-side-by-side, 전부 publish=false)
| 런 | 이벤트 | HEAD | 결과 | 핵심 라인/사유 |
|---|---|---|---|---|
| 40997486595 | pull_request | d17ce43 | FAIL | Publisher-check — [54] 카운트 환경분기 결함(제 테스트) |
| 40998197604 | dispatch | d17ce43 | FAIL | gate [54] 동일 결함, build 스킵 |
| 40998703098 | pull_request | 8350d8f | **SUCCESS** | Publisher-check GREEN(수정 후) |
| 40998810723 | dispatch(콜드) | 8350d8f | FAIL | BUILD_TIMEOUT_GUARD RC=124 @ [25268/28877]; 4계층 시딩(L4 new=35/2,127,072,297B) |
| 41022366268 | dispatch(워밍) | 8350d8f | FAIL | BUILD_RC=0·PORT GATES PASS → identity 게이트 autogzip 과잉요구 검거(실deb `.1.gz`) |
| 41039142790 | dispatch(워밍) | **3995f75c** | **SUCCESS** | `PACKAGE-IDENTITY-PASS 487`+`PORT GATES PASS -13`+`DEB SAVE key=fefa731c…`+`APPLIED 19`+anti-injection |
| 41047099433 | dispatch(재사용) | 3995f75c | **SUCCESS** | `REUSED=1 KEY=fefa731c…` — 캐시 deb 대상 identity/PORT 게이트 실행 통과 |
최종 로그: `logs-compare/f6-runC3-era-full.log`(콜드), `f6-runWARM-full.log`(2차), `f6-runGREEN3-full.log`(GREEN 60,065줄), `f6-runREUSE-full.log`.

## 5. 로컬 실행 증거
하네스: `scratch-srccache/f6-run-tests-3/4/5.log` **62 suites RC=0**(5차=최종 HEAD), 실패이력 `f6-run-tests-1.log`(8 FAIL, 수정 전 원본 보존), `audit-run-tests-full3.log`(61/#26). 스위트 원문 산출: [54] 30/30(양 환경분기), [53] 22, 캐시 78, R12 19, bpf selftest.

## 6. 기기
- MAIN(A17/6.1.162): 설치 `-4`·프로필·캐시 무접촉 재확인. **승계 성립**(§7).
- TESTBED(A13/4.19.113) — **2026-10-31 00:00~00:4x KST 접속 검증 실행** (경로: SSH `[SSH subsystem — 접속정보 비노출; 현재 port/remote_gate.sh는 RG_* 환경변수만 사용]` key 개인키(비노출) — 무선 adb가 아닌 기존 subsystem, remote_gate.sh 설계). 기기 식별자(모델/시리얼)는 저장소에 기록하지 않음.
  실행 결과 (로그 `testbed/01..16-*.log`):
  · 기준선: `chromium-sandboxed -2`(pre-F6) 설치+stock 경로 12개 소유 실측, stock chromium absent→합성 stock 패키지(chromium 155.0.8059.79-1, 실레시피 경로형태)로 대조 환경 구성.
  · **-13 공존 설치 성공(무 --force)**: `ii chromium`+`ii chromium-sandboxed 156.0.8078.47-13` (`03`), stock 7파일 sha/mtime 불변 (`04`+`15`=7/7 매치), sandboxed의 stock 소유 **NONE** (`04`).
  · **음성 대조**: pre-F6 C3 `-12` dpkg 거부 실측 — `trying to overwrite '.../chromium.desktop', which is also in package chromium` RC=1 (`13`) = F6 문제의 기기 수준 실증+해결 비교.
  · seccomp(A13): strace census — `SECCOMP_SET_MODE_FILTER` 31호출/9성공 + `prctl(PR_SET_NO_NEW_PRIVS,1)=0` 다중 프로세스 (`09`/`11`). device_gate/bpf_evidence의 proc census는 **A13 4.19 미export로 구조적 FAIL(R11-era 선례 동일, `gate-out/run11-remote-gate.log`)** — 회귀 아님.
  · 기능: headless 세ccomp-only 3회 rc=0, CDP `document.title` eval=**"2GL-OK"**(JS+WebGL/swiftshader) (`10`). T3 오디오·T4 다운로드는 **NOT TESTED**(ws_proof/dl_proof stale path `.phc-main` — 도구 문제). 잔여 프로세스 0 (초기 관측 2는 pgrep 자기-매치, exe-verified로 규명).
  · 제거/복구: `dpkg -r chromium-sandboxed`(중간 실패 상태에서도 정상 제거) + 합성 chromium 제거, `dpkg --audit` 공백 (`14`/`16`). 최종 상태: chromium 계열 패키지 0 — baseline(-2 잔존)과의 차이는 remote_gate 관례(검증 후 -r)로 기록.
  · **FAIL 발견 1건**: 런처의 `--user-data-dir=~/.config/chromium-sandboxed` 분기가 **root+root-owned HOME 전용**(업스트림 failsafe 블록)이라 Termux 일반 사용자에서 미작동 → 실행이 기존 `~/.config/chromium` 사용(mtime `10-31 00:23:17` 변화 관측, `12`). hotfix의 "기본 프로필 격리" 의도 미달성 — 수정 범위: `prepare_recipe.rewrite_launcher`의 조건 블록(비-root 경로에 무조건 user-data-dir 주입 또는 대안 설계), 사람 결정 사항. F6(경로 충돌) 판정에는 영향 없음.

## 7. MAIN 승계 범위 (바이트 근거로 확정)
**승계**: chrome 동일(2f488177) → 109시련 배치, 스팟 13/13(cdp_crashes 0), set_tid 36/36 허용-계속, NNP/filters census, AV1 재생 검증은 `-13`에도 적용.
**미승계(TESTBED에서 실측 완료**: dpkg 공존 설치/제거 ✓, stock 소유권 불변 ✓(7/7), 런처/래퍼 실경로 기동 ✓, 세ccomp/NNP strace ✓. **미완**: 아이콘·desktop의 런처 환경 소비(파일 설치+트IGGER 확인까지), T3 오디오·T4 다운로드(NOT TESTED — stale harness path), GUI headful 콜드 스모크(진행 중 프로세스 관측까지만), 신규 프로필 격리(**FAIL 발견 — root 전용 분기).

## 8. 잔여 위험 (F 장부 연동)
| # | 위험 | 상태/조치 |
|---|---|---|
| F6 | stock 경로 충돌 | **해결(실deb 스캔 0)** — dpkg 실설치는 TESTBED 대기 |
| TESTBED | 미실행 | NOT TESTED — 접속 후 절차서 §2 실행, 사람 입회 |
| 프로필 | 신규 빌드 기본 `~/.config/chromium-sandboxed` | 릴리스 노트 안내(체크리스트 A) |
| 콜드 빌드 | 240분 가드와 박빙(RC=124 실측) | 신규 브랜치 첫 빌드 워밍 2회 운영 권고 |
| L4 | unverified 카운터(1) | 설계상 재시드, 무해 — 관찰 항목 |
| 서명/배포 | APT 서명 미비 | 릴리스 차단 항목(사람) |
F1–F22 중 미완 항목은 A–O 보고서 §F 장부 그대로 유효(본 라운드에서 F6만 해결 전환).


## 9. TESTBED 재검증 라운드 (2026-11-03) — 런처/도구 실기기 검증
- 커밋 `b9e0064`(crashpad 격리 추가)·`2b588a2`(하네스 카운트) 이후, 기기에서 런처 바이트를 직접 검증(요약 `testbed3/SUMMARY.md`, 로그 00–22).
- 핵심: ①crashpad가 `--user-data-dir` 무시 → `BREAKPAD_DUMP_LOCATION`으로 격리(실측 유효) ②수정 후 구 프로필 트리 해시·mtime **불변** ③T3 PLAYING ④T4 PASS(sha256+exe) ⑤WS 20/20 ⑥GUI 스냅숏 ⑦SIGSYS 8건 전부 ENXIO 자기검사(실차단 0) ⑧제거 파일잔여 0 ⑨stock 7/7 불변.
- **미완(정직)**: 신규 deb(-14)의 기기 설치·검증은 CI GREEN 이후. 이번 기기 검증은 "런처 컴포넌트" 기준이며 패키지 아티팩트 기준이 아님.
- CI: run1–5 전부 `BUILD_TIMEOUT_GUARD`(runner 변이), run5가 [25973/28877]=90%·sccache 14264로 수렴. run6(구 커밋) 취소, **run7 `41642461862` @ `b9e0064` 진행**(광역 prefix 폴백으로 14264개 승계 기대).

## 10. R28 통합·캐시 정상화 라운드 (2026-11-03)
- **계보 확정(실측)**: `main`(457e7ee) → #22(+7) → #24(+13) → #25(+4) → #26(+5) → #27(+6) → `fix/r12-profile-isolation`(+3) = 단일 선형 38커밋. 브랜치 간 중복 patch 없음. 스택 내부 no-op 4커밋(`99c0ce7 2b53516 85125e3 db1aa61`)은 `git diff 99c0ce7^ db1aa61 --stat` **빈 출력** = 순변화 0 → 리베이스로 제거(38→34), 트리 해시 `a2dba2b8…` = b9e0064와 **동일**.
- **중복/폐기 분류**: `hotfix/chromium-side-by-side-package-paths`는 patch-id가 d4ea9af/6278bd7과 동일(C), `diagnostics/r12-sccache-profile-20261028`은 #22 head와 동일(C), `diag/ci-node24`·`hotfix/publish-startup`은 폐기(E), `maintenance-state`/`r12-artifacts`는 병합 금지(봇 상태/아티팩트).
- **CI 실패 근원**: `chromium-host-tools 156.0.8078.47`이 x11 저장소에서 사라짐(현재 8078.79만) → 소스 빌드 14,487엣지·160–219분 → 240분 가드 소진 → RC=124. F6 GREEN은 8078.47 사전빌드 존재 시절.
- **수정**: upstream `--reuse-built-packages`(build-package.sh:548 → termux_download_deb_pac.sh:116-125) 구동 + `output/*.deb`를 `.termux-depcache/deps/`에 sha256 MANIFEST로 영속화(collect=always, seed=빌드 전). `deps/`는 `_cache-aarch64` 바인드 밖. 검증: 하네스 [55] 22검사 PASS(실 dpkg-deb 픽스처).
- **캐시 재설계**: GitHub 캐시는 저장 브랜치 스코프(기본 브랜치만 전역 가시 — f6-runC3-era에서 main 스코프 azure 캐시만 복원된 실측). 인벤토리 15개/~7.9GB/10GB, 13개가 한 브랜치, sccache 5중복·L4 2중복(각 2.13GB). → `cache_producer` 도입(main만 쓰기, 나머지는 복원 전용), L4 키를 `<termux_sha>` 입력 기반 v2로(레거시 v1 prefix 폴백 유지).
- **입력 회전**: port-input-hash `9ba394364eba0569`, sccache base `3e53c47c…`(구 0220bc6f…), DEB key 회전 예정(구 4bde5275…).
- **미완(정직)**: ①workflow 파일 푸시가 토큰 `workflow` 스코프 부재로 차단(사람 승인 필요) ②CI 2런 수용시험(A 콜드 → deps 영속, B 워밍 → `Found … in output` + GREEN) 미실행 ③run7(41642461862, 구 커밋)이 직렬화 락 점유(취소는 승인 필요) ④패키지 -14 기기 매트릭스는 R27 그대로 TBD.

## 11. R28 CI 수용시험 (2026-11-04) — A/B/C/D 실측
- **A** `41662661251` @79cfe0e (콜드, producer): host-tools 소스빌드 171.7분 → pre-ninja 224.3분 → target 11,534/28,877 → **RC=124**. 실패했는데도 depcache 446.4MB(host-tools deb 54.8MB 포함)·sccache 454.3MB·L4 v2 2,209MB **저장 성공**(always()), post-step 정상.
- **B** `41704495074` @79cfe0e (웜, 전체 seed): `DEPSED seed 38/38`, **`Found chromium-host-tools in output`** → pre-ninja **8.9분**(215분 절감), sccache 6,242 hit/0 miss. 그러나 `mesa@26.2.5 built - skipping` 때문에 mesa-dev 헤더 미설치 → `gbm.h not found`로 [9119/28877] 실패. **부모 패키지 재사용이 하위 패키지 설치를 막는 결함** 실측.
- **수정 2건**: ①`_all` 아키텍처 의존성 영속화(arch gate aarch64|all) ②`DEP_SEED_ALLOW`(기본 chromium-host-tools만) — 부모 재사용 트랩 차단. 회귀: [55] 24검사, 하네스 63 suite PASS.
- **C** `41712029939` @4130c00: seed=1/41, host-tools 재사용, pre-ninja 33.4분, target **28,877/28,877**, 빌드 171.2분 **RC=0 GREEN**, `PORT GATES PASS: chromium-sandboxed 156.0.8078.47`, sccache 13,840 hit/1,996 miss(87.4%), DEB 캐시 저장(`chromium-deb-v1-48fef3cf…`, 159MB).
- **D** `41739299836` @4130c00: **`Cache restored from key: chromium-deb-v1-48fef3cf…` → REUSED=1**, 빌드/수집 skip, 게이트 PASS, 약 7.5분. C와 D의 DEBKEY 동일(이미지 raw id는 달라짐) → Round-25 fingerprint 키 결정성 실증.
- **캐시 스코프**: integration 런은 main 스코프(1a6ff36)만 복원, fix 브랜치는 자체 아카이브(14,264개) 복원 → 브랜치 스코프 실증. 검증 중 풀이 10.5GB로 10GB 초과, **main의 sccache 2건이 LRU 퇴출**됨(운영에서는 producer-only 쓰기로 재발 방지).
- **미완**: ①main 통합 후 콜드 1회(예상 RC=124) + 웜 1~2회 필요 ②`-14` deb 기기 매트릭스는 여전히 TBD ③allowlist 확장은 하위 패키지 완전성 증명 후.

## 12. R30 main 통합 + main CI 실측 (2026-11-05)
- **PR #28** (integration/r12-main feceb61 → main) **merge commit `d0957e4`**, 2026-11-04T13:12:18Z. main tree `c7cfe792` → **`f10bbf78`**, diff 25 files +4598/−68, integration과 내용 동일.
- **C-1 수정 커밋 `feceb61`** (독립): REUSED=1에서 depcache/sccache 저장 skip. 회귀 [52] 78→79, 63 suites PASS.
- **Run 1 콜드 `41836040663`**: RC=124(240분), host-tools **157.0분 소스빌드**, pre-ninja 204.1분, target 14,621/28,877, sccache 9,210/263(97.2%), depcache 440MB+sccache 591MB+L4 2,208MB 저장, DEB/gates skip.
- **Run 2 웜 `41877344175`**: **RC=0 GREEN**, pre-ninja 30.8분(host-tools 재사용), 28,877/28,877, 171.9분, sccache 14,571/1,265(92.0%), gates PASS. DEB 저장은 allow_deb_reuse=false라 skip.
- **Run 3 `41906007952`** (allow_deb_reuse=true, DEB 캐시 생성): **RC=0**, 237.6분, sccache 15,836/0(100%), DEB 160MB 저장. 단 `DEPSED seed entries=41 seeded=0` → **host-tools 재빌드(157분)**, 가드 2.4분 여유.
- **C-5 신규 결함(높음)**: `TERMUX_DEPCACHE_MAX_DEPS=40` < 의존성 41 → prune이 mtime 최고령 1개 삭제, allowlisted host-tools deb가 유실되어 재사용 경로가 조용히 소스빌드로 퇴화. R30에서는 미수정(후속 변경안).
- **Run 4 재사용 `41942318945`**: `Cache restored from key: chromium-deb-v1-48fef3cf…` → **REUSED=1**, 빌드/수집/저장 전부 skip, 약 8분, gates PASS. **캐시 21→21개, 11.53GB 동일, 신규 키 0** → C-1 효과 실증(수정 전 run D는 +2세대 ≈1GB).
- 산출물: run3/run4 deb **sha256 동일** `f4127f51…` 159,550,468B, identity gate PASS(487 private files).
- 원격 불변: 브랜치 16, 태그 2, 릴리스 2(신규 0), PR #22~#27 OPEN 유지, maintenance-state/r12-artifacts 무변경, publisher disabled_manually로 트리거 없음.

## 13. R31 정리 감사 + C-5 근본원인/수정/검증 (2026-11-05)
- **C-5 재현**: 로컬 실제 dpkg-deb 픽스처로 3가지 mtime 시나리오 재현 — host-tools가 최고령/동일 mtime일 때 prune이 삭제 → `entries=41 seeded=0`, 로그에 원인 없음. R30 run 41906007952와 완전 일치.
- **수정**: PR #30(`9e573ad`) essential deb를 count/byte prune에서 제외, 필수셋 상한 8, MANIFEST 정합, `DEPSED seed MISSING/REQUIRED-MISSING/INCOMPLETE` 경고. PR #31(`77fbef5` 카운터 정정, `a45f336` cap 40→64).
- **회귀**: suite [56] **22검사**, 전체 **64 suites PASS/0 FAIL**.
- **CI 실측**: A `41986750557`(missing=1 ffmpeg 명시, host-tools 재사용, 103.3분 RC=0) → B `42000489790`(missing=0, 26.3분 pre-ninja, 67.5분 RC=0) → C `42011939113`(cap64, 49개 유지 deleted=0, 105.8분) → D `42027275954`(seed **49**, DEB `f037d8cc…` 저장, 112.4분) → E `42045146896`(**REUSED=1**, 8분, 캐시 16→16개 0쓰기).
- **산출물**: D/E deb sha256 `793672d2…`(159,550,468B) = R28 산출물과 동일, identity gate 487 private files.
- **캐시 자동 퇴출**: fix 브랜치 8개(4.78GB) 전량 + main DEB(48fef3cf)가 R31 중 LRU로 소멸 → 최종 16개/13.04GB 전부 main. 수동 삭제 0건.
- **별건**: Daily Maintenance `41984367521`(head d0957e4, C-5 이전)이 새 upstream `88ecb5c7`에서 **R8 anchor drift**로 실패 → 유지보수 파이프라인 RED, R33급 앵커 갱신 필요.
- **미실행**: 승인 B 부재로 PR close/브랜치·캐시 삭제/태그 생성 전무. R32 기기 검증 미실행.

## 14. R33 upstream 157 GetStackTop 리팩터 대응 (2026-11-14)
- **증상**: 스케줄 빌드 6일 연속 실패 — `[PORT ERROR] R8 bionic stack-top cache (PA stack.cc): expected exactly one old form, found 0` (이슈 #29, #32~#36; upstream 157.0.8103.38/.50).
- **원인**: 실제 `refs/tags/157.0.8103.50` stack.cc 확인 — `void* GetStackTop()` → `uintptr_t`, POSIX 분기 `#else` → `#elif PA_BUILDFLAG(IS_POSIX) || IS_FUCHSIA`, 반환식 `reinterpret_cast<uintptr_t>(base)+size`. R8 앵커가 156 형태 고정이라 매칭 0.
- **수정 PR #37 / merge `6c837f1`**: `replace_optional_variants()`(정확히 1개 형태 적용, 0/2+는 PortError, 재적용 ALREADY_PRESENT) + R8A 157 본문(동일 보안 의미) + prewarm `reinterpret_cast<void*>`.
- **로컬 검증**: 실제 157.0.8103.50 소스 11파일로 트랜스포머 실행 → 전 규칙 APPLIED/VERIFIED, 재실행 variant 157 ALREADY_PRESENT. 하네스 **68 checks PASS / 0 FAIL** ([57] 신규 4검사).
- **CI 인수(진행 중)**: `43453888322` (main `6c837f1`, termux pin `88ecb5c7`, recipe 157.0.8103.38 정렬, publish=false) — 빌드 스텝 진입 = 트랜스포머 통과 증거. 콜드 런이라 RC=124 예상, 성공으로 계산하지 않음.

## 15. R33 157 실빌드 결과 (2026-11-14)
- 콜드 `43494827863` (pin f6bf3c45, 양쪽 157.0.8103.50): R8 variant 157 적용, GN 통과, 타깃 **28,327/29,242 (96.9%)**, RC=124(240분 가드), sccache 0hit/15,254miss, depcache·sccache(33,469파일)·L4 저장.
- 웜 `43530166879`: **RC=0 GREEN**, 64.4분, 타깃 **29,242/29,242**, sccache **15,503 hit/604 miss(96.3%)**, `PORT GATES PASS: chromium-sandboxed 157.0.8103.50`.
- 산출 deb `sha256 cd0912903dc02d46f29859fe796d161099787c9fdc299b71d445ad53d79a7391` 160,452,964B, identity gate **PASS(486 private files)**.
- 게이트(#38 수정)는 maintenance.py만 변경 → port-input-hash `8e2afc38…` 불변이므로 웜 런이 콜드 아카이브를 승계(실측 restores로 확인).

## 16. R34 저장소 정리 실행 (2026-11-14)
- archive tag 16개(`r34-archive/*`) 생성·push → 삭제된 16개 브랜치 head SHA 전부 태그로 복구 가능.
- PR #22/#24/#25/#26/#27 **closed**(superseded by #28), 열린 PR 0.
- 원격 브랜치 19 → **3**: main `9ddd3f6`, maintenance-state `4df8f7b`(불변), r12-artifacts `e70801a`(불변).
- 이슈 #29/#32~#36(157 blocked) **closed** — GREEN 157 빌드 `43530166879`로 대체. 열린 이슈 #12만 유지.
- 캐시: 세대 중복 8건 삭제(4.43GB L4 2건 + sccache 3건 + depcache 2건 + 0B 1건) → 최신 L4/sccache/depcache 3건만 유지. list API 3건/3.84GB (usage API는 10건/9.64GB로 지연 불일치 — 기록만).
- 릴리스/태그(기존)/publish/apt 무변경. 기기 매트릭스는 여전히 미실행.

## 17. R32/R32b 기기 검증 (2026-11-15/16)
- 원인 3건: ①R8 메인스레드 판별 fork-unsafe ②gnp shield 판별 fork-unsafe(실제 원인) ③게이트 census 측정버그.
- 수정: PR #39(f212045, R8 gettid==getpid), PR #40(2693e7c, shield gettid==getpid + 설치 경로 게이트), PR #41(게이트 측정 수정).
- 빌드 `43712250558`(main 06a8265): RC=0, 202.5분, 29,242/29,242, PORT GATES PASS, sccache 16,107hit/0miss.
- deb `sha256 1a9db804…` 160,438,912B → 테스트베드 설치 PASS → device_gate PASS(렌더러 x44, Seccomp=2, CRASHING 0, codecs 5/5) → bpf_evidence PASS(P0 ok, P2 proxy x9·broker 9, activated=7, crash 0, P2b NOTE).
- 한계: 커널이 Seccomp_filters 미노출 → 필터 개수 census/P2b 드롭은 메인 기기(kernel≥6.1)로 유보. 기기 PASS는 "측정 프록시" 기준이며 그 한계를 보고서에 명시.

## 18. R34 1시간 소크 (테스트베드, 157 deb)
- 조건: 설치 패키지 + shield wrapper(GUI, DISPLAY=:0), file:// 캔버스 30fps 페이지, 60분.
- 결과: 60/60 샘플 alive, renderer 9, Seccomp=2, RSS 1,051MB→293~295MB 안정(증가 없음), crash 0.
- 애니메이션: t=10분 frame 18,199 → t=60분 frame 116,255(연속), vis=visible.
- 관찰: SIGSYS 예약 경고 1회(R10 클래스, 비치명), Vulkan 드라이버 없음(소프트웨어 렌더 정상).
- 정정: 초기 소크 페이지의 공백은 data: URL의 `%36` 퍼센트 디코딩으로 JS가 깨진 측정 오류였음 — 샌드박스 문제 아님. file:// 재실행으로 정상 확인.

## 19. R34 유지보수성 P0 적용
- branch protection: main에 `selftest` required, force push/delete 차단, 대화 해결 요구(protected=true 확인).
- PR-wide selftest: publisher-regression paths 필터 제거.
- gate_lib.sh + gate_parsing_test.py(7 tests), harness [58] → 70 checks PASS.
- actions SHA pin(node24): checkout v5 fbc6f399, cache v5 caa29612, upload v6 b7c566a7, download v7 37930b1c. Node20 경고 0.
- PR #42 → main da1fec7; archive tag r34-archive/chore-p0-maintainability.
- 핀 검증 빌드 43760242491 dispatch(publish=false).

## 20. R34 핀 검증 빌드
- 43760242491(main da1fec7, pin f6bf3c45, publish=false): success.
- checkout v5 SHA·cache v5 restore/save·upload-artifact v6 모두 정상, Node20 경고 0.
- RC=0, 4,317s, 29,242/29,242, PORT GATES PASS, artifacts(build 160,998,876B + gate 5,846B).
- download-artifact v7은 이 런에서 미실행 → 다음 daily 런에서 확인 대기(미검증 표기 유지).

## 22. R34 브랜치 최소화 (필수 2개)
- `r12-artifacts`(e70801a): archive tag `r34-archive/r12-artifacts-e70801a`로 동결 → 브랜치 삭제. tag에서 run-40616244636(빌드 로그·deb 파트·MANIFEST·publish-intent) 조회 가능 확인.
- 원격 브랜치 **2개**: `main`(보호됨), `maintenance-state`(파이프라인 상태 채널 — 삭제 금지).
- 로컬 브랜치 main만, 열린 PR 0.

## 23. R35 유지보수 상태 (2026-12-06 기준)
- 브랜치 2개(main c22be78, maintenance-state), PR 0, 이슈 #12만.
- daily-maintenance 8연속 성공, 최근 결정 skip/identical-inputs-already-built.
- 최신 GREEN 빌드: 158.0.8127.107 (run 47241534867, RC=0, PORT GATES PASS) → state BUILD_VERIFIED_CANDIDATE. validated는 156.0.8078.47-4 유지.
- cache-warm build 경로 실증: 2026-12-05 warm=yes(age 473h)로 158.0.8127.107 빌드 성공. download-artifact v7는 run 47241534867에서 검증.
- 캐시: 수동 프룬 13.9GB/11 → 5.35GB/5, port/cache_prune.sh 자동 프룬 도입(실 CI run 47623781956에서 동작 확인, #46 자동 close).
- 스테일 이슈 #47(158.0.8127.36 blocked) → 158.0.8127.107 성공으로 대체되어 close.
- 미검증: 158 deb 기기 매트릭스.

## 24. R35 158 기기 검증 (테스트베드, 2026-12-06)
- 대상: run 47241534867 deb 158.0.8127.107, sha256 0d3150de… (state와 일치).
- 사전: 원격 게이트 스크립트를 main 기준으로 동기화(gate_lib 포함, 해시 확인).
- 설치: dpkg -i PASS → ii chromium-sandboxed 158.0.8127.107.
- device_gate PASS: 렌더러 x1 alive, Seccomp=2, CRASHING 0, 코덱 5/5.
- bpf_evidence PASS: P0 ok, P2 렌더러 x9/Seccomp=2/nnp=1, broker-inodes=9, activated=7, crash 0, P2b NOTE(필터 수 미노출).
- GUI 스모크: t=20s 566프레임 → t=120s 3,610프레임(Δ3044 ≈ 30.4fps), vis=visible, crash 0. 패키지 제거 후 크롬 프로세스 0.
- 한계: Seccomp_filters census/P2b는 메인 기기(kernel≥6.1)로 유보. 검증 기준(validated)은 156.0.8078.47-4 유지.

## 25. R36 승인 정책 변경 + 158 자동 승격/배포 (2026-12-06)
- 정책: 릴리스 승인에 기기 테스트 필수 아님. 자동 빌드/포트 게이트만 검증으로 기록.
- port/auto_promote.py + daily-maintenance 단계 추가, harness [60] (5 tests), [s17] 재정의. 전체 72 checks PASS.
- 158 승격: state.validated=158.0.8127.107 sig 9f848a6b… ci 47241534867 deb 0d3150de…, note에 기기 테스트는 선택 증거임을 명시.
- Publisher 활성화: disabled_manually → active. stale secret TCS_RELEASE_WORKFLOWS_TOKEN(2026-10-26 이후 무효, 401) 삭제 → github.token으로 배포.
- 배포: chromium-sandboxed-v158.0.8127.107 pre-release (2026-12-06T09:54:21Z), deb sha256 0d3150de… (R35 기기 검증 산출물과 동일), SHA256SUMS/build-manifest 포함.
- 함정 기록: 빌드 run 재실행은 해당 run의 아티팩트를 대체/삭제하므로 publisher 트리거용 재실행 금지. publish는 publish=true 새 빌드(run 47628596279)로 수행.

## 26. R37 GitHub Pages APT 저장소 + pkg 설치 실검증 (2026-12-07)
- GitHub Pages를 Actions 아티팩트 배포로 전환(git 100MB/파일 제한 때문에 gh-pages 푸시가 GH001로 거부됨). 사이트 예산 1GB, 최신 3개 deb 유지.
- 서명 저장소: dists/stable/{InRelease,Release,Release.gpg}, Packages(.gz), pool/…deb. Release에 SHA256 추가(없으면 apt가 weak security로 거부).
- 키: ed25519 319FA67829EC72F866C1FFE2B16502EAD105DD3C. 비밀키는 secret(단일행 base64)로, 사이트에는 바이너리 키링 게시(armored는 apt가 unsupported filetype로 거부).
- 자동화: publish-apt.yml이 release published마다 재배포 → 자동 pre-release와 연동.
- 테스트베드 실검증: pkg update(InRelease 서명 검증) → apt-cache policy Candidate 158.0.8127.107 → pkg install(164MB, 13MB/s) → --version Chromium 158.0.8127.107 → bpf_evidence PASS(렌더러 x9, Seccomp=2, nnp=1, broker-inodes=9, activated=7, crash 0).
- 참고: raw chrome 바이너리로 bpf_evidence를 돌리면 shield 미적용으로 /proc/self/stat EPERM 루프(354 activations, broker FAIL) — 제품 래퍼 경로만 유효.

## 27. R39 APT 자동 동기화 수정 + 테스트베드 은퇴 (2026-12-15/16)
- 12/15 점검에서 발견: validated=159.0.8154.58인데 APT 사이트는 158.0.8127.107. 원인: Publish Pre-release가 GITHUB_TOKEN으로 release를 생성 → GitHub이 GITHUB_TOKEN발 release:published 이벤트를 억제 → publish-apt는 12/6 수동 dispatch에서만 실행됨.
- 수정(PR #63, main f9c1c25): publish-apt.yml에 workflow_run(Publish Pre-release, completed) 트리거 추가(성공+default branch에서만 publish job 실행), apt_should_publish.sh로 사이트 신선도 검사(Version+SHA256 일치 시 skip, 미도달/불일치 시 publish — fail-safe), deploy는 publish 성공+비skip일 때만 실행. release:published(수동 릴리스)와 workflow_dispatch 유지, 트리거 사이클 없음.
- 추가로 12/6 누락 커밋 0685ab4 반영: port.toml 노트 제거(바이트 핀 bae5316 복원, T15), publisher-regression fetch-depth:0(T15가 CI에서 실제 실행). CI selftest 49611971954 success(fetch-depth 0 로그 확인; [52] 81 checks, [61], [62] PASS). 로컬 하네스 74 checks PASS / RC=0.
- 자동 경로 실증: 12/14 no-op Publish Pre-release(49310310946) 재실행(attempt 2 success) → workflow_run으로 APT run 49612337397 자동 시작(4초 후) → publish+deploy 성공. 사이트 Packages=159.0.8154.58 (SHA256 ac28bafe…, Filename …_159.0.8154.58_aarch64.deb, Size 163512892; deb URL HTTP 200), InRelease Date 2026-12-15T18:14:25Z, gpg로 InRelease·Release.gpg Good signature(키 319FA678…DD3C), Packages sha 8ebd67…가 Release와 일치.
- 멱등성 실증: 같은 재실행(attempt 3) → APT run 49612713854: freshness check success 후 build/sign/Configure/upload 모두 skip, deploy job skip, 사이트는 159 그대로.
- 로컬 apt 검증(격리 dir, 시스템 소스 무변경): apt-get update가 InRelease[733B]+Packages[297B] 오류 없이 수신, apt-cache policy Candidate 159.0.8154.58 (500), apt-get -s install 시 chromium-sandboxed 159.0.8154.58 해석.
- 테스트베드 은퇴(사용자 결정 2026-12-16): 앞으로 기기 테스트는 수행하지 않음. 검증은 자동 빌드/포트 게이트만. 마지막 기기 검증 기준은 158.0.8127.107. remote_gate.sh는 선택 도구로 유지(좌표 env).

## 28. R40 저장소 민감정보 감사 + 정리 (2026-12-16)
- 범위: HEAD 132개 파일, 전체 refs(2 heads, 31 tags, 51 PR refs), 358 커밋 전체 히스토리, 커밋/태그 메시지, 이슈·PR 64건+코멘트 61건, 릴리스 자산/본문, GitHub 설정(시크릿 이름·변수·환경·배포키·웹훅·협업자).
- 토큰/자격증명/개인키: **없음**. APT 서명키(armored·base64)와 테스트베드 SSH 키 본문은 전 히스토리 0회. publish-apt.yml의 `BEGIN PGP PRIVATE KEY BLOCK` 문자열은 헤더 검증 리터럴, 구 빌드로그의 `password=` 매치는 Chromium `password_manager` 타깃 경로(오탐).
- 기기 시리얼: `docs/evidence/EVIDENCE-LEDGER.md` §6에 존재(67525cd 도입) → 이번 PR에서 삭제. 모델명도 EVIDENCE-LEDGER/ROUNDS/REPORT-R34-SOAK/REPORT-R35-DEVICE-158에서 제거(플랫폼/커널만 표기). port.toml의 T15 고정 device_gate 문자열에 모델명 1건 잔존(비고유 식별자; T15 바이트 핀/서명 회전 때문에 유지, 별도 결정 사항).
- 테스트베드 좌표(호스트/사용자/D-Bus): main에서는 0756e31로 제거됨. maintenance-state 브랜치 tip이 구 main 스냅샷 52개 파일(구 remote_gate.sh 포함)을 갖고 있던 것을 770df60에서 `maintenance/state.json`만 남기도록 정리(state blob 08543581… 불변, 159.0.8154.58 유지).
- 잔존: 히스토리(좌표 025d272…, 시리얼 67525cd 이후), 릴리스 태그 v158/v159, 아카이브 태그 r34-archive/*(좌표 28개/시리얼 7개), GitHub PR refs 51개(좌표 48/시리얼 18)는 구 트리/히스토리 보유. 비자격증명 식별자이고 테스트베드 은퇴 상태라 히스토리 재작성은 하지 않음(문서화).
- 개인 이메일/전화/MAC/UUID/IMEI/AndroidID 없음(작성자·커미터는 GitHub noreply, 업스트림 연락처, placeholder뿐). HEAD IPv4는 문서/테스트값·버전 문자열뿐. 홈 경로는 표준 Termux 경로(사용자명 없음).
- GitHub: 시크릿 APT_SIGNING_KEY 1개(값 비공개), 변수 0, 배포키 0, 웹훅 0, 협업자 owner 1, 환경 github-pages. TCS_RELEASE_WORKFLOWS_TOKEN은 참조만 되고 미설정(fail-closed).
- 보고서: docs/evidence/reports/REPORT-R40-PRIVACY.md.

## 29. R41 APT 업데이트 원인 분석 + Packages 메타데이터 수정 (2026-12-16)
- 증상: main 기기에서 `pkg up` 후에도 chromium-sandboxed가 156.0.8078.47-4에 머묾(사이트는 159 서빙).
- 원인 1: 이 기기에 signed repo 1회 설정이 없었음(sources.list.d에 tur/x11만, 키 없음) → apt-cache policy Candidate=156(100, dpkg status only). README §2 설정 적용 → Candidate 159.0.8154.58, `apt-get install --only-upgrade`로 159 설치, `chromium-sandboxed --version` = Chromium 159.0.8154.58.
- 원인 2: 생성된 Packages 항목에 `Installed-Size`/`Depends` 등이 없어 apt `debListParser::VersionHash()`(Installed-Size/Depends/Pre-Depends/Conflicts/Breaks/Replaces)가 설치된 dpkg status와 불일치 → 같은 버전이 별도 version node로 남아 `apt list --upgradable`에 `[upgradable from: 159.0.8154.58]`로 계속 표시(매 `pkg up`마다 164MB 재다운로드 시도). 인덱스에 설치된 Installed-Size 668520+Depends를 넣어 실험 → 단일 `*** 159.0.8154.58 500` 노드로 병합, `apt-get -s upgrade` 0 upgraded.
- 수정(PR #66, merge ac05cdb): `port/apt/packages_entry.py` 신설(deb control에서 VersionHash 필드 포함 stanza 생성), publish-apt.yml이 사용; 신선도 검사가 생성 Packages와 라이브 Packages를 바이트 비교(메타데이터만 바뀌어도 배포; no-op은 Pages 스킵). apt_should_publish.sh 재작성(0 일치/스킵, 1 차이/배포, 2 접속불가/배포, 3 로컬없음/배포). publish_apt_test 21 checks, packages_entry_test 9 checks([63]), F6 C2b pre/post-F6 모두 허용. 하네스 75 PASS/RC=0, PR selftest 49644195610 성공.
- 배포/검증: publish-apt run 49644664421 배포 성공(라이브 Packages 558B, sha256 b0a2dbe1…, Installed-Size/Depends 포함). no-op run 49644908607: "site matches local Packages -> skip", deploy skipped. 기기 `pkg update` 후: `apt-cache policy` 단일 `*** 159.0.8154.58 500`(repo 500 + dpkg 100), `apt list --upgradable` 없음, `apt-get -s upgrade` 0 upgraded, `pkg up` rc=0·0 upgraded.
- 참고: 공식 Termux 미러(packages-cf.termux.dev)가 세션 중 일시 522를 반환(이후 200) — 우리 저장소와 무관. 159 설치로 pre-F6 파일(주식 chromium.desktop 등)은 제거되고 F6 격리 경로로 대체됨. stock chromium은 미설치.
- 보고서: docs/evidence/reports/REPORT-R41-APT-METADATA.md.

## 30. R42 blocked 159.0.8154.107 빌드: 재시도 + 타임아웃 자동재시도 수정 (2026-12-19)
- 상태: 이슈 #68(2026-12-17T10:15Z) blocked. 12-17 daily run 49989647782 빌드가 10:14:31Z `Process completed with exit code 124`(240분 가드)로 실패. pinned Termux SHA 17e86용 depcache/srccache 캐시 없음(콜드), sccache는 이전 캐시 복원, 15,622 compile requests 후 14,400s에서 RC=124.
- 분류 실패 원인: outcome 잡이 `gh api .../jobs/154090537050/logs`로 로그를 못 받음(ANSI escape sequence 때문에 `--allow-escape-sequences` 없으면 거부; 플래그 있으면 5,388,781B) → `log download failed` → unknown → 자동 infra 재시도 불가. 로그를 받아도 `tail -c 4000`은 post-job cleanup에 걸려 `##[error]` 라인(끝에서 ~20KB 전)을 놓침.
- 캐시: 12-17 warm 50044566101(dd9361, 107)은 15:46Z 4h 가드로 실패했으나 sccache 저장; 12-18 warm 50284615790(ae0bd, chromium=host=107)은 11:20→13:00Z(~100분) 성공, depcache/srccache/sccache 저장. 12-18 daily 50233758889 05:38Z는 동일 signature dbd3636으로 blocked-dedup 스킵(unknown이라 자동재시도 없음).
- 재시도 시도: 2026-12-19 upstream은 official stable/host-tools=159.0.8154.112(host bump 9f1df886, 12-18 16:53Z), chromium recipe=159.0.8154.107(07e117cc, 12-16)로 mid-bump. daily-maintenance dispatch dry_run=false approve_retry=true(run 50445041917) → decide action=skip reason=upstream-recipe-not-ready(로컬 재현 동일). Round 33 안전장치가 aligned 빌드를 거부; 구 107 타깃은 112로 대체됨.
- 수정(PR #69, merge 02d16bd): outcome 로그 `--allow-escape-sequences` + ANSI strip + 마지막 `##[error]` 기준 4000B excerpt; TRANSIENT에 `exit code 124`/`maximum execution time` 추가 → 타임아웃 infra 분류(1회 자동재시도, 2회째 block+issue). 테스트 maintenance 76 / static 83, 하네스 75 PASS/RC=0, PR selftest 50445787016 성공.
- 재생 검증: 실제 12-17 로그를 새 추출기로 처리 → `Process completed with exit code 124.` 포함, classify=infra.
- 다음: upstream chromium recipe가 159.0.8154.112로 bump되면 새 signature(비차단)로 자동 빌드(또는 dispatch) → candidate → auto-promote → Publish Pre-release → Publish APT → 기기 `pkg up`. 이슈 #68은 112 빌드/배포 성공 후 superseded로 닫기. 검증된 baseline/APT 사이트는 159.0.8154.58 유지.
- 보고서: docs/evidence/reports/REPORT-R42-AUTORETRY.md.

## 31. R43 159.0.8154.112 자동 빌드·승격·배포 완료 (2026-12-20/21)
- upstream: termux PR #34404("chromium: bump to 159.0.8154.112") merge 2026-12-19T18:27:32Z (merge 1fad2366); master chromium=host=159.0.8154.112. R42에서 대기하던 recipe-not-ready 해소.
- 12-20 daily run 50585401444: action=build reason=new-upstream-version, sig 3a6260af1a6495ca, termux_ref 6fdeea4a452531b5b6945712c47fd86ac08721e1, recipe_sha ab2e18d382a51fe3, host_sha 52775616f4befcd9, port_sha a32d4dd57bd2709e. gate 05:20:51→05:21:44Z, build 05:21:50→06:38:56Z(77분) 성공(R42 타임아웃 자동재시도는 미사용). auto-promotion 06:39:12Z → validated 159.0.8154.112, deb sha256 6fd2eacf8309571998839345a82159522b4b2a6688347b02c5edb51137cf541a, ci_run 50585401444; device test 없음.
- Publish Pre-release 50592245026: release chromium-sandboxed-v159.0.8154.112 published 2026-12-20T06:39:59Z; assets deb 163,563,172B(sha 6fd2eacf…), SHA256SUMS.txt, build-manifest.json(sig 3a6260af…, termux 6fdeea4a…, source commit eb74c1d); body "CI VERIFIED — DEVICE NOT VERIFIED".
- Publish APT 50592309077: "site differs → publish", deploy success; live InRelease Date 2026-12-20T06:40:23Z; Packages 560B sha256 52db4f92ff7172aba28094c68e00f775d9961b7bfb1246ded8d5a05173726899; Packages.gz sha a42dff91…; Installed-Size 668904; deb sha 6fd2eacf….
- 12-21 daily 50738880753: skip identical-inputs-already-built; Publish Pre-release 50738928943/APT 50738961056 no-op(site matches → deploy skipped). Cache warm 12-20 50615622627: warm=yes versions-match producer_age_h=338, head f48b870a…, 성공; 최신 pool 코멘트 9GB/7 entries(#62 open).
- 기기: chromium-sandboxed 159.0.8154.112 설치, `--version` → Chromium 159.0.8154.112; apt-cache policy 단일 `*** 159.0.8154.112 500` 노드(repo 500+dpkg 100), `apt list --upgradable` 없음.
- 이슈 #68(107 blocked, sig dbd3636)을 superseded로 닫음(루트코스+R42 수정+재시도 거부+112 증거 코멘트). blocked 엔트리는 state 히스토리로만 잔존, 새 sig 3a6260af와 무관. 남은 open 이슈: #62, #12.
- 참고: release body/manifest의 "Validated Promotion: NOT APPLICABLE"은 빌드 시점 publisher 메타데이터(58 릴리스와 동일); AUTO-PROMOTED 상태 노트가 기준.
- 보고서: docs/evidence/reports/REPORT-R43-112.md.

## 32. R44 GPU getrlimit SIGSYS 인시던트(R13)·재현·159.0.8154.112-2 빌드/배포 (2026-12-22)
- 인시던트(2026-12-22 01:57–02:39 KST, 메인 기기, Chromium 159.0.8154.112): GPU 프로세스가 crashpad `seccomp-sigsys nr=0xa3 arg1=0x7`(raw getrlimit(RLIMIT_NOFILE))로 반복 사망; 02:39:48.780 브라우저 `gpu_data_manager_impl_private.cc:387 GPU process isn't usable. Goodbye.` FATAL 후 종료, Profile 18 로그인/Profile 21 Bitwarden 창 닫힘; 자동화 `window disappeared` 02:39:52, blocked 02:41:41(exit 4). 증거: chromium-evidence/r44/REPORT-INCIDENT-GPU-CRASH.md + GPU 덤프 4개(a8147080… 01:57 count=3, ee00800e… 02:30 count=1, f6c17162… 02:35 count=1, c9689ae0… 02:39 count=2) + 브라우저 덤프 a45186f8…(pid 32031, LOG_FATAL). 독립 read-only 감사 판정 CONFIRMED(예외 코드=generic CrashSIGSYS_Handler, 0xa3=__NR_getrlimit, arg1=7=RLIMIT_NOFILE; GPU BPF 설치; --use-gl=disabled=DISPLAY_COMPOSITOR 폴백, 자동화 플래그 아님).
- 루트코스: bionic lp64 getrlimit()은 raw syscall(SYSCALLS.TXT), glibc는 prlimit64 경유. Chromium 159 GpuProcessPolicy는 prlimit64만 허용하고 getrlimit arm 없음 → Linux BaselinePolicy(IsGlobalProcessEnvironment→CrashSIGSYS). post-BPF 호출자: Display::DrawAndSwap→RecordFDUsageUMA→GatherFDStats, 60*60*5=18,000 DrawAndSwap마다 getrlimit(RLIMIT_NOFILE)(gpu_main.cc fd-limit 호출은 pre-BPF). GPU BPF는 단일스레드 DISPLAY_COMPOSITOR(--use-gl=disabled) 초기화에서만 설치(Seccomp_filters=2); 멀티스레드 기본 GL 초기화는 Chromium BPF를 non-fatal skip(filters=1) — R12의 "GPU never engages BPF" 정정. FATAL은 3번째 counted crash: Linux GetFallbackCrashLimit()==3; 02:39 덤프는 --gpu-recent-crash-count=2로 기동(02:30 crash는 10분 DISPLAY_COMPOSITOR forgive window로 용서; 02:35 1→2; 02:39 2→3) → FallBackToNextGpuMode→빈 fallback→IntentionallyCrashBrowserForUnusableGpuProcess. minidump MiscInfo 수명: 4376s(00:44:05 기동; 이전 GL 모드의 stale count=3), 2030s(01:57:01), 268s, 269s — wall clock이 아니라 프레임 구동.
- 재현(격리 프로필 gpu-repro/; 사용자 pid 20795/프로필 무접촉): RUN=3 기본 GL GPU 11484 filters=1, 29,070프레임/25.5분, dump 0; RUN=4 기본 GL+unthrottled GPU 829 filters=1, 256,590프레임/600s, dump 0; RUN=5 --use-gl=disabled+unthrottled GPU 25743 filters=2, +48.77s 사망 fb8a2aca…(count=0), 재기동 28876 filters=2 생존했으나 창 컴포지팅 정지(HUD 33,316); RUN=6 --use-gl=disabled 자연 30fps GPU 26860 filters=2, +601.3s 사망 3defb9f3…(≈18,000번째 DrawAndSwap, count=0), +600.98s 뒤 2차 사망 7dae2388…(count=1), 사이 창 복구; RUN=7 DISPLAY_COMPOSITOR 강제+unthrottled GPU 15021 filters=2, +79.96s 사망 4a921b58…, 재기동 19072 생존·창 픽셀 동결. FATAL은 격리 재현에서 미포착(unthrottled은 사망 #1 후 컴포지팅 정지로 18,000 재도달 불가; 자연 30fps는 601s 간격이 forgive되어 count가 1로 리셋; 인시던트는 ~268s 간격(≈67/s)으로 10분 내 3회 counted crash). 증거: chromium-evidence/r44/ (repro-README.md, REPRO-FILTER-CENSUS.md, repro-run3/4/5/6-7/).
- 수정 R13(PR #73→be6baaf; 감사 문구 수정 PR #74→40abb4e): port/chromium_sandbox_port.py에 R13_MARKER "Termux seccomp-only r13-gpu-rlimit:", __BIONIC__ guard base/logging.h include, GpuProcessPolicy::EvaluateSyscall의 case __NR_prlimit64: 뒤·case __NR_memfd_create: 앞에 정확히 하나의 `case __NR_getrlimit: VLOG(1)<<marker; return Allow();`. GPU policy only, read-only 1 arm, __BIONIC__ guard, setrlimit/prlimit64/KILL/TRAP 무변경; verifier fail-closed(marker 3, block, arm 1회, guard, Allow-only, setrlimit 없음). BaselinePolicy 아님(audio/network/hardware-video까지 완화); renderer/utility/service/cdm/print-compositor만 명시 허용. fixture는 실제 159 소스 sha256 559ca504…9663 고정; R13 suite 25 checks(fixture sha pin, setrlimit negative 포함); harness [64]-[68]; workflow/prepare_recipe/F6/verification-hardening 규칙 목록에 R13; T15 baseline _R13_BASE=3b71873(R12 fixture는 bae5316 유지); port/REGRESSION.md R12 노트 정정. PR selftest 50878467263(PR #73)·50887520946(PR #74) 성공; 전체 harness 80 PASS/RC=0; cache 82, verify-hardening 23, F6 41, R12 19.
- 빌드/배포: 1차 run 50882995791(19:40:37Z dispatch, be6baaf, target 159.0.8154.112-2, sig cd56c809…)은 감사 문구 수정 반영을 위해 19:54:50Z **의도적 취소**; classify가 history `cancelled: cd56c809cfa78bd0` 기록, candidate/issue 없음, state 불변; cleanup이 cache 저장(sccache 78,630 files/3.4GB). 2차 run **50887788032**(20:06:32Z dispatch, main 40abb4e): decide action=build reason=inputs-changed-revision-build, target **159.0.8154.112-2**(rev 2), port_sha 78b89fd2ce67a038, sig **cfdec91b9ed0e1ed**, termux eccc43a0…, recipe ab2e18d3…, host 52775616…; probe 20:06:40→20:06:50Z; gate 20:06:56→20:08:03Z(harness [64]-[68] PASS, [68] R13 25 checks); build **20:08:08→20:51:57Z = 43분 49초** 성공(로그에 R13 include/arm APPLIED·VERIFIED, package gates loop에 R13); outcome 20:52:04→20:52:17Z(result success/stage ok, deb sha 4da6bd8a…); **auto-promotion 20:52:11Z** → validated 159.0.8154.112-2, deb sha256 4da6bd8a490940f7d8ae239aebba22727e99648a841321e0d2df53f8b31ecd81, ci_run 50887788032; policy note "NO DEVICE TEST was executed". Publish Pre-release 50896427998(created 20:52:20Z; job 20:52:35→20:53:47Z): release chromium-sandboxed-v159.0.8154.112-2 published 2026-12-21T20:53:43Z; assets deb 163,552,568B(sha 4da6bd8a…), SHA256SUMS.txt 200B(sha 23c8584204…), build-manifest.json 1,058B(sha e982aae3…; source commit 40abb4ec8eb7faaa65afdb7617b4514d0e399fef, termux eccc43a0…, sig cfdec91b9ed0e1ed, ci_run 50887788032, device verification NOT VERIFIED FOR THIS BUILD); body CI VERIFIED — DEVICE NOT VERIFIED. Publish APT 50896709369(created 20:53:50Z; publish 20:54:11→20:54:34Z; deploy 20:54:42→20:54:51Z, "Reported success!"): live InRelease Date 2026-12-21T20:54:25Z, 733B sha ad2a43b8de28607ba3360f9c6520b5e73bf4da80ba291b4f5b15775a9c933522; Packages 564B sha 8368f32ac2c05a9049896b3f51883fc90708693de7480a3567138257779fbccc; Packages.gz 400B sha badedf65f0b2654c0c5077f97bdecc00127d6ba9b21bcb72e53507e01fb2f6cc; Installed-Size 668900; deb sha 4da6bd8a…; 이전 112 엔트리 회전(MAX_DEBS 3). 멱등 skip: 후속 workflow_dispatch 50897923227(21:00:21Z) → action=skip reason=identical-inputs-already-built; build/outcome skipped; Publish Pre-release 50897999057 no-op(SKIP_REMAIN=true), Publish APT 50898093421 no-op(`site matches local Packages -> skip`, nothing to deploy, deploy skipped); 예정된 다음 daily(12-22 00:23Z)는 보고 시점 미실행(동일 경로로 skip 예상).
- 추가 post-fix 테스트(사용자 요청, 06:47–07:09 KST): (1) 업그레이드 멱등성: `apt-get update` + `apt-get install -y --only-upgrade chromium-sandboxed` → `0 upgraded, 0 newly installed, 0 to remove and 3 not upgraded`(3개는 무관 패키지); dpkg `ii 159.0.8154.112-2`, apt-cache 단일 `*** 159.0.8154.112-2 500`, chromium upgradable 없음, R13 마커 1; 사용자 20795/pending 22/settings mtime 1797876271 불변. (2) default-GL 스모크(gpu-repro/postfix-default/; 증거 postfix-verify/default-gl-smoke/): 06:47:02 launch, browser 30765, 초기 GPU 30808 `Seccomp_filters=1`(멀티스레드, GpuProcessPolicy 미설치 → R13 비적용), EGL/Xlib 오류 2,692줄(GL 경로 활성), 페이지 프레임 1,950@105s → 2,280@121s(~18.8fps), 크롭 AE=9,591.7(0.0599954)/threshold diff 23,168/159,874px(14.5%)/bbox 410×317+61+9, 금지 로그 0·pending dump 0, 정리 후 procs 0·artifact 없음. (3) 인시던트형 2창 자연 모드(gpu-repro/postfix-two/; 증거 postfix-verify/two-window-incident/; 인시던트의 Profile 18 로그인 + Bitwarden 팝아웃 2창 모사): 06:53:02 launch, 단일 browser 22115, 같은 프로필 single-instance handoff로 B 창 06:53:08 오픈, `--use-gl=disabled`, 각 30.0fps, 초기 GPU 22152 `Seccomp_filters=2`·PID 불변·생존; 프레임 A/B(합계) el=360s 10,710/10,560(21,270) → el=623s 18,600/18,450(37,050) → el=911s 27,210/27,090(54,300) → **acceptance 07:08:55 el=953s A=28,470/B=28,320(합계 56,790 > 3×18,000; 18k/36k/54k ≈300/605/905s 모두 통과)** → 마지막 샘플 el=956s 28,590/28,440 → pre-stop el=971s 29,010/28,860; 금지 로그·pending dump·fatal 0; 양 창 크롭 A AE=10,018.8·diff 21,476/159,874px(13.4%)·bbox 334×317+82+9, B AE=7,996.08·diff 20,033/159,874px(12.5%)·bbox 345×317+82+9; 정리 07:09:13–20 후 procs 0, 사용자 20795/pending 22/settings mtime 불변.
- 기기 검증: 2026-12-22 05:57 KST `apt-get update` + `--only-upgrade chromium-sandboxed`로 **159.0.8154.112-2** 설치(164MB, APT 사이트); dpkg `ii 159.0.8154.112-2`; `chromium-sandboxed --version` → Chromium 159.0.8154.112; `apt-cache policy` 단일 `*** 159.0.8154.112-2 500` 노드; chromium upgradable 없음; 설치된 chrome에 `Termux seccomp-only r13-gpu-rlimit: getrlimit allow active` 문자열 존재; 사용자 pid 20795는 구 바이너리 매핑으로 생존(재시작해야 -2 로드), 사용자 프로필 무접촉. post-fix 격리 프로필 FAST RUN(gpu-repro/postfix/, 06:05:04 KST, RUN=5 플래그 + `--enable-logging=stderr --v=1`): **초기 GPU 자식 32711**(`Seccomp_filters=2`, 단일스레드, PID 불변·정지 시점 ~06:11:1x 생존), 페이지 프레임 42,090@62s → 114,180@185s → 219,090@313s → 256,830@357s → 274,950@379s(마지막 생존 샘플 06:11:23; cleanup ~06:11:4x, dump 없음); `seccomp-sigsys`/`nr=0xa3 arg1=0x7`/`sigsys_handlers.cc:**CRASHING**`/`GPU process exited unexpectedly`/`GPU process isn't usable` **0건**; pending dump 0; 브라우저 생존; 사용자 Crash Reports/pending 22 유지; R13 VLOG 마커 4줄(GPU 32711 06:05:05.163708/164051 + on-device-model utility 29184 06:08:05.227750/228296, 동일 GpuProcessPolicy arm); 06:09:06 창 크롭: f=161,070→178,740(3초 뒤), `compare -metric AE`=10,910.2(0.0682), threshold-0 diff **23,759/159,874 px(14.9%)**, bbox 314x317+67+9. pre-fix RUN=5는 +48.77s(~29–33k 프레임)에 사망; post-fix 초기 GPU는 ~+379s·274,950 프레임 생존(사망 시점의 ≈7.7배, 페이지 프레임 ≈8.3배; 18,000 DrawAndSwap의 ≥2배). 선택적 자연 RUN=6 방식(`--use-gl=disabled` only, 30fps, gpu-repro/postfix-natural/; 증거 postfix-verify/natural/): 06:12:48 KST launch, 초기 GPU 425(filters=2, 유일 GPU 자식), acceptance 스냅샷 06:24:57 el=729s f=21,810, 마지막 생존 샘플 06:24:55 el=727s f=21,780(30fps), 정지 스냅샷 06:25:12 el=744s f=22,290(cleanup SIGTERM ~06:25:13 el≈745s); pending dump 0; 금지 로그 0; 브라우저는 cleanup까지 생존; 사용자 Crash Reports/pending 22 유지; 종료 크롭(06:24:57, f=21,810→22,290) `compare -metric AE`=6,973.87(0.043621), threshold-0 diff 17,067/159,874px(10.7%), bbox 364×317+31+9. pre-fix RUN=6는 +601.3s(1차)·+1202.3s(2차)에 사망; post-fix 초기 GPU는 +601.3s 사망 지점을 ~126s 초과해 생존(~745s/22,290 프레임, pre-fix RUN=6 수명/프레임의 ≈1.24배), trap/dump/fallback 없음. **이슈 #72는 2026-12-22 수정/빌드/배포/설치/post-fix 검증 증거 코멘트와 함께 close됨**(남은 open 이슈: #62, #12). 보고서: docs/evidence/reports/REPORT-R44-GPU-GETRLIMIT.md.
- 실제 프로필 재시작 검증(사용자 요청, 14:14–14:22 KST): 구 라이브 브라우저 20795(구 바이너리 inode 4489999, 기본 GL GPU 20833 filters=1, Bitwarden Profile 21 팝업만 열림, pending 22, settings mtime 1797876271)를 SIGTERM으로 정상 종료(2초 후 종료, 잔여 procs 0, pending 22 유지·새 dump 없음) 후 실제 프로필로 재기동. **인시던트 모드 실제 프로필 테스트 PASS**: browser 8403(inode 2184720=새 -2; `--use-gl=disabled --disable-frame-rate-limit --disable-gpu-vsync --enable-logging=stderr --v=1`), 초기 GPU 8454 `Seccomp_filters=2`·PID 불변, R13 VLOG 2줄(14:14:26.667753/668153), Bitwarden 팝업(잠금 화면) 렌더, 같은 프로필 두 번째 호출(single-instance handoff)로 `GPU-REPRO-RESTART` 애니 창 오픈 → 프레임 12,150@14:15:36 → 101,790@14:18:40(el=175s, 551fps, ≥90k/≥120s 충족) → 184,140@14:20:xx; 금지 로그 0·pending dump 0·pending 22 유지; 14:20 창 크롭(3초 간격; Xft.dpi 108 → Bitwarden 191,105 609×804, anim 900,120 609×804): anim AE=10,629.5(0.0217089), diff 23,629/489,636px(4.8%), bbox 332×317+54+9, title 182,220→184,140; Bitwarden diff 0. 이어서 인시던트 모드 브라우저 정상 종료(SIGTERM 8403; 2초, pending 22, dump 없음) 후 **정상 모드** 재기동(같은 실제 프로필/Bitwarden 인자, `--use-gl=disabled`/unthrottled/로깅 없음): browser **28997** alive·inode 2184720, 13 Chromium procs, Bitwarden 창 `Bitwarden` wid 27262979 복원(191,105 609×804) 렌더, GPU **29036 `Seccomp_filters=1`**(기본 GL, R13 비적용), 금지 로그 0·새 dump 0·pending 22, settings mtime 1797916894(정상 재시작 반영). 사용자 사용을 위해 정상 모드 브라우저 실행 상태 유지; 재시작 시 Profile 18 창은 열려 있지 않아 Bitwarden 팝업만 복원. 증거: chromium-evidence/r44/actual-profile-restart/ (README.md, prestate/windows/pending-listing/r13-marker-lines, incident-mode.log 235,647B, normal-mode.log 498,327B, anim-end-a/b.png, bitwarden-realprofile-redacted.png, normal-bitwarden-redacted.png; 스크린샷 email/avatar/vault host는 redact).
- 로그인 창 재테스트(사용자 요청, 14:48–14:56 KST): 정상 모드 browser 28997을 SIGTERM 종료(2초, pending 22 유지, dump 없음) 후 실제 프로필로 인시던트 모드 재기동: **browser 25838**(inode 2184720=새 -2, `--use-gl=disabled --disable-frame-rate-limit --disable-gpu-vsync --enable-logging=stderr --v=1`), 단일 브라우저 프로세스에 세 창 — Bitwarden 팝업(wid 27262979, 15,40 609×804), **Profile 18 로그인 창**(`--profile-directory=Profile 18 --new-window https://accounts.google.com/` → wid 27262988, title `Google 계정 - Chromium`, 1255,40 650×860, `myaccount.google.com`로 리다이렉트된 로그인 계정 페이지, 복원 버블 닫음), `GPU-REPRO-RESTART` 애니 창(wid 27262991, 640,40 609×804). 초기 GPU **25886 `Seccomp_filters=2`**·PID 불변, R13 VLOG 2줄(14:48:50.140817/141757); 애니 프레임 51,600@14:51:05 → 91,290@14:52:20 → 111,210@14:52:58 → **131,340@14:53:36(모니터 el=150s; 브라우저 el≈286s; ≥90,000·≥120s 충족)** → 155,640@14:53 → 180,540→184,200@14:54; 금지 로그 0·pending dump 0·pending 22 유지; 3초 크롭(14:54): anim AE=10,036.2(0.0204973), diff 23,597/489,636px(4.8%), bbox 252×317+18+9, Bitwarden diff 0, 로그인 창 diff 0(정적 계정 페이지). 종료(SIGTERM 25838; 2초, pending 22, dump 없음) 후 **정상 모드** 재기동: **browser 15904**(inode 2184720), 16 Chromium procs, Bitwarden(15,40 609×804)+Profile 18 로그인 창(1255,40 650×860, `Google 계정 - Chromium`, 복원 버블 없음) 복원·렌더, GPU **15938 `Seccomp_filters=1`**(기본 GL, R13 비적용), 금지 로그 0·새 dump 0·pending 22, settings mtime 1797918940; Bitwarden은 잠금 화면 유지(자동 로그인 `auto-login.py`/`login-one.sh`는 미실행, 상태 파일은 blocked Profile 18·02:41:41 그대로). 두 창을 열어둔 정상 모드 브라우저를 사용자를 위해 실행 상태로 유지. 증거: chromium-evidence/r44/actual-profile-restart/login-window-test/ (README.md, prestate/windows/pending-listing/r13-marker-lines, incident-login.log 439,962B, normal-login.log 73,449B, anim-end-a/b.png, bitwarden-redacted.png, login-window-redacted.png, login-normal-redacted.png; 계정 이름/이메일/아바타·Bitwarden 이메일/vault host는 redact).
