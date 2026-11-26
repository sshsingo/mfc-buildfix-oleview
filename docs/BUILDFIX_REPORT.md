# 빌드 안 되는 MFC 프로젝트 복구 보고서: oleview

대상: Microsoft VCSamples 의 VS2008 MFC 예제 `oleview` (COM 개체·타입 라이브러리 뷰어, MIT 라이선스). 본체 exe + 뷰어 DLL(iviewers) 2개 프로젝트, 약 14,700줄
작업: VS2022 빌드 복구, MBCS → 유니코드 전환, 원본(VS2008)과 동작 비교
작업일: 2026-11-26

## 1. 결과 요약

| 항목 | 결과 |
|---|---|
| 수정 전 VS2022 빌드 | 32·64비트 모두 실패. 오류·경고 고유 위치 51곳 (경고를 오류로 처리하는 설정 포함) |
| 수정 후 VS2022 빌드 | 유니코드·MBCS × Debug·Release × Win32·x64, 8개 구성 모두 경고 0, 오류 0 |
| 32비트 동작 | 원본(VS2008)과 수정본의 출력이 같음 (시스템 타입 라이브러리 10종) |
| 64비트 동작 | **원본은 도움말 문자열 3,417줄이 깨져 출력됨. 수정본에서 해결** |
| 유니코드 전환 | 컴파일 오류 약 40곳 수정. 컴파일은 되지만 유니코드에서 틀리게 동작하던 곳 8곳도 수정 |

**핵심 발견:** VS2022 가 컴파일 오류로 막은 코드는 "새 컴파일러가 까다로워서" 막힌 것이 아니었다. 원본을 VS2008 로 64비트 빌드하면 실제로 출력이 깨진다. 컴파일 오류를 경고 끄기나 형변환 남발로 덮지 않고, 원본 동작과 비교해 확인했기 때문에 찾을 수 있었다.

## 2. 작업 단계 (git 커밋 단위)

| 순서 | 커밋 | 내용 |
|---|---|---|
| 1 | 원본 가져오기 | 수정 없이 들여옴 |
| 2 | VS2022 업그레이드 | `devenv /upgrade`. 소스 변경 없음 |
| 3 | 빌드 복구 (MBCS 유지) | 컴파일 오류·경고 수정 |
| 4 | 동작 비교 테스트 | ODL 역컴파일 결과를 기록하는 콘솔 테스트 |
| 5 | 유니코드 전환 | 문자 집합 변경 + 수정 |
| 6 | VS2008 원본 기준 | 원본을 VS2008 로 빌드해 같은 테스트 실행 |

## 3. 확인 방법

- **테스트 프로그램:** `test/odltest.cpp` 가 뷰어 DLL 의 핵심 기능인 타입 라이브러리 → ODL 텍스트 역컴파일(`DeCompileTypeLib`)을 직접 호출한다. 화면 없이 실행되고, 결과를 UTF-8 파일과 해시로 남긴다.
- **입력:** Windows 에 들어 있는 타입 라이브러리 10종 (stdole2, stdole32, scrrun, msxml3, msxml6, wshom, wbemdisp, shell32, ieframe, mshtml). 가장 큰 mshtml 은 출력이 약 5MB 다.
- **기준:** VS2022 는 원본을 컴파일하지 못한다. 그래서 VS2008 을 설치해 원본을 그대로 빌드하고 같은 테스트를 돌려 기준 결과를 만들었다 (`test/build_vs2008.bat`).
- **비교 조합:** 원본(VS2008 MBCS) / 수정본(VS2022 MBCS) / 수정본(VS2022 유니코드) × x86 / x64. 결과 파일은 `test/results/`.

## 4. 빌드 오류의 원인과 수정

### 4.1 문자열 변환 객체를 가변 인자로 전달 (20곳, 64비트 버그의 원인)

```cpp
COLE2CT lpszDoc(bstrDoc);
str.Format(_T("helpstring(\"%s\")"), lpszDoc);            // 수정 전
str.Format(_T("helpstring(\"%s\")"), (LPCTSTR)lpszDoc);   // 수정 후
```

- `COLE2CT` 는 문자열이 아니라 변환 결과를 담은 **객체**다. `printf` 계열 가변 인자 함수는 형변환 연산자를 호출하지 않는다.
- 32비트: 객체의 첫 필드가 문자열 포인터라 우연히 동작했다.
- 64비트: 큰 객체는 복사본의 **주소**로 전달된다. `%s` 가 객체 주소를 문자열로 읽어 깨진다.
- VS2015 부터 이 사용을 오류(C4839)로 막는다.

**원본 64비트 실제 출력 (VS2008, stdole2):**
```
<       helpstring("덎"),
>       helpstring("Font Object"),
```
10종 타입 라이브러리에서 깨진 줄 3,417개가 모두 `helpstring`·`helpfile` 줄이다. 다른 줄은 같다 (`test/results/x64_original_vs_fixed_summary.txt`).

### 4.2 경고를 오류로 처리하는 설정(/WX) 때문에 막힌 경고

| 경고 | 위치 | 수정 |
|---|---|---|
| C4838 축소 변환 | 오류 코드 범위 표 (exe·DLL 각 1곳, 매크로) | `(SCODE)` 명시 변환. 값 동일 |
| C4456 이름 가림 | `tree.cpp` 안쪽 `hr` | 이름을 `hrRef` 로 변경. 실패 시 바로 예외라 동작 동일 |
| C4840 CString 가변 인자 | `tree.cpp` 3곳 | `(LPCTSTR)` 변환 |

경고 끄기(`#pragma warning(disable)`)나 /WX 해제는 하지 않았다.

### 4.3 함께 고친 원래 버그 1건

`tree.cpp`: `strError.Format(_T("%s "), strError = ...)` — 자기 자신을 인자로 넘긴다. `Format` 이 버퍼를 다시 잡는 동안 해제된 메모리를 읽을 수 있다. 같은 결과를 내는 `strError = ... + _T(" ")` 로 바꿨다. C4840 수정 위치와 같은 줄이라 함께 고쳤다.

## 5. 유니코드 전환

| 종류 | 수 | 예 |
|---|---|---|
| 문자열 리터럴 `_T()` 누락 | 17곳 | `AfxMessageBox("...")`, 트리 항목 이름 |
| 문자 함수 | 16곳 | `strrchr`·`_stricmp`·`atoi` → `_tcsrchr`·`_tcsicmp`·`_ttoi` |
| 스트림 읽기 단위 | 1곳 | 바이트 단위 → `TCHAR` 단위 (MBCS 에서는 동일) |
| **컴파일은 되지만 틀리게 동작** | **8곳** | `(LPTSTR)"Ole1Class"` |

마지막 종류가 가장 위험하다. `(LPTSTR)"Ole1Class"` 는 일반 문자열을 유니코드 포인터로 **강제 형변환**한다. 컴파일러는 경고하지 않는다. 유니코드 빌드에서는 레지스트리 키 이름이 깨진 문자로 읽혀 조회가 항상 실패한다. 형변환을 지우고 `_T("Ole1Class")` 로 바꿨다. 오류 메시지만 따라가면 놓치는 곳이라, 강제 형변환된 문자열 리터럴을 따로 검색했다.

클립보드 텍스트(CF_TEXT) 표시는 `MultiByteToWideChar(CP_ACP)` 로 변환하게 바꿨다. 원본의 유니코드 경로는 변환 결과 끝에 종료 문자를 넣지 않았다.

## 6. 원래 있던 문제 (범위 밖, 고치지 않음)

| 위치 | 문제 | 근거 |
|---|---|---|
| `iviewers/idataobj.cpp` MBCS 경로 | `wcstombs_s` 에 버퍼 크기를 종료 문자 없이 넘겨 변환이 실패함. 한글처럼 여러 바이트 문자는 버퍼가 더 모자람 | 코드 분석. 유니코드 빌드에서는 이 경로가 컴파일되지 않음 |
| `obj_vw.cpp` 비트맵 모듈 경로 처리 | `_tcscpy_s(p, ..., p+1)` 처럼 겹치는 메모리에 복사 (정의되지 않은 동작) | 코드 분석 |

## 7. 확인하지 못한 것

- **화면 동작:** 화면 없는 세션이라 oleview 창을 띄우지 못했다. 역컴파일 핵심 기능은 위 테스트로 확인했지만, 트리 표시·레지스트리 보기·개체 생성은 확인하지 않았다.
- **COM 등록:** 뷰어 DLL 을 시스템에 등록(`regsvr32`)하지 않았다. 이 PC 의 레지스트리를 바꾸기 때문이다.
- **원본 유니코드 빌드:** 원본은 유니코드로 컴파일되지 않아 유니코드 기준 결과는 없다. 유니코드 수정본은 MBCS 원본(x86)과 비교했다.

## 8. 재현 방법

```bat
rem 수정본 (VS2022)
test\build_and_run.bat UNICODE x64 test\results\check_unicode_x64.txt
rem 원본 (VS2008, 원본 소스를 꺼낸 뒤)
git archive 13d43fd src/iviewers | tar -x -C test\out\original_src
test\build_vs2008.bat x64 test\out\original_src\src vs2008_original_x64 test\results\check_original_x64.txt
```

---

## English summary

**Project:** Restore the build of Microsoft's VS2008 MFC sample `oleview` (COM/type library viewer, exe + DLL, ~14,700 lines, MIT) on VS2022, convert it to Unicode, and verify behavior against the original built with VS2008.

- **Before:** fails to build on VS2022 for both Win32 and x64 (51 unique diagnostic sites, /WX on).
- **After:** 8 configurations (Unicode/MBCS × Debug/Release × Win32/x64), 0 warnings, 0 errors.
- **Key finding:** the VS2022 errors (C4839, ATL conversion objects passed to `printf`-style varargs) hid a real 64-bit bug. Built with VS2008 for x64, the original prints garbage for 3,417 `helpstring`/`helpfile` lines across 10 system type libraries; x86 works only by accident. The fix (`(LPCTSTR)` conversions) produces output identical to the original on x86 and correct output on x64.
- **Unicode:** ~40 compile fixes plus 8 silent bugs the compiler does not flag (`(LPTSTR)"literal"` casts that break registry lookups in Unicode builds).
- **Verification:** a console harness calls the DLL's type-library decompiler directly; the original (VS2008) and fixed (VS2022 MBCS/Unicode) builds are compared on x86 and x64.
- **Pre-existing issues reported, not fixed:** a too-small `wcstombs_s` buffer in the MBCS clipboard path, an overlapping `_tcscpy_s`.
- **Not verified:** GUI (headless session), COM registration.
