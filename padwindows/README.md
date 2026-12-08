# PadWindows

PadWindows는 iPad에서 Windows 11 ARM64를 로컬로 실행하는 SwiftUI 앱이다. UTM 5.0.9의 QEMU와 SPICE 엔진을 사용한다. 대상 기기는 iPad Pro M4 13형 A2926, RAM 8GB, iPadOS 27.2다. Windows 설치 ISO와 라이선스는 사용자가 준비한다. [UTM 소스](https://github.com/utmapp/UTM/releases/tag/v5.0.9) · [Microsoft ARM64 ISO](https://www.microsoft.com/software-download/windows11arm64)

## 실행 방식과 설정

| Xcode 스킴 | CPU 실행 | 기본 가상 하드웨어 |
| --- | --- | --- |
| `iOS` | Xcode 디버거로 앱을 실행하면 QEMU JIT를 사용한다 | 가상 CPU 2개 또는 3개, RAM 4GiB |
| `iOS-SE` | 디버거 없이 시작할 수 있는 QEMU 인터프리터 | 가상 CPU 2개, RAM 4GiB |

두 스킴의 Windows 프리셋은 UEFI, TPM 2.0, NVMe 가상 디스크 64GiB, VirtIO 화면을 설정한다. JIT 프리셋은 iPadOS가 보고한 앱 가용 메모리를 표시하고, 메모리가 빠듯하면 번역 캐시를 128MiB에서 64MiB로 줄인다. Windows 그래픽은 게스트 화면을 iPad에 표시하는 방식이며 DirectX 하드웨어 가속은 제공되지 않는다. iPadOS 27.2에서 일반 개발 앱이 사용할 수 있는 하드웨어 하이퍼바이저 경로는 확인되지 않았다. [UTM iPadOS 실행 방식](https://docs.getutm.app/installation/ios/) · [Apple 앱 메모리 한도](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.kernel.increased-memory-limit)

## RAM이 부족할 때

새 Windows ARM64 프리셋에는 **Use storage when app memory is low**가 기본으로 켜져 있다. 기존 ARM64 `virt` 가상 머신도 **Settings → System**에서 켤 수 있다. 앱은 VM을 시작할 때마다 iPadOS의 현재 앱 메모리 예산을 읽는다. 예상 사용량이 예산의 90%를 넘으면 QEMU가 게스트 RAM을 앱 전용 임시 파일에 매핑한다. 여유가 충분하면 기존 RAM 경로로 실행한다. 실행 중 설정 변경은 다음 부팅부터 적용된다. [Apple 메모리 예산 API](https://developer.apple.com/documentation/os/os_proc_available_memory) · [QEMU 파일 기반 메모리](https://www.qemu.org/docs/master/system/invocation.html)

디스크 경로는 게스트 RAM 크기와 여유 공간 1GiB를 합친 만큼의 빈 공간을 요구한다. 기본 4GiB 구성에는 총 5GiB가 필요하다. 파일은 열고 즉시 이름을 제거하며, 매핑이 끝나면 공간이 반환된다. Windows의 NVMe 가상 디스크와 앱 설정은 기존 경로에 저장된다. 저장장치에서 페이지를 다시 읽을 때 지연이 생길 수 있다. iPadOS는 메모리 압박이 계속되면 앱을 종료할 수 있으며, A2926에서 실제 페이지 회수와 Windows 장시간 구동은 검증 전이다. [QEMU 임시 파일 구현](https://github.com/qemu/qemu/blob/v10.2.0/system/physmem.c) · [Apple 메모리 압박 동작](https://developer.apple.com/documentation/xcode/identifying-high-memory-use-with-jetsam-event-reports)

## GitHub Actions 패키징

### 1. 소스 올리기

GitHub에서 빈 저장소를 만들고, 소스 ZIP을 새 폴더에 푼다. 압축을 푼 폴더 바로 아래에 다음 경로가 있어야 한다.

```text
.github/workflows/padwindows-package.yml
PadWindows/
```

그 폴더에서 PowerShell을 열고 실행한다. `OWNER/REPO`를 방금 만든 저장소의 사용자 이름과 저장소 이름으로 바꾼다. 기존 저장소에서 진행한다면 두 경로를 해당 저장소의 루트에 복사하고 기본 브랜치에 커밋한다. [GitHub 파일 업로드 안내](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository)

```powershell
git init -b main
git add -- .github PadWindows
git commit -m "Add PadWindows IPA build"
git remote add origin https://github.com/OWNER/REPO.git
git push -u origin main
```

### 2. 빌드 의존성 토큰 등록하기

GitHub 계정의 **Settings → Developer settings → Personal access tokens → Tokens (classic)**에서 만료일을 정하고 `repo` 범위를 선택해 토큰을 만든다. 이 범위는 GitHub REST API로 UTM의 아티팩트 ZIP을 받는 데 쓰인다. 저장소의 **Settings → Secrets and variables → Actions → New repository secret**에서 이름을 `UTM_ACTIONS_TOKEN`으로 지정하고 토큰 값을 넣는다. 토큰은 ZIP이나 커밋에 포함하지 않는다. [GitHub 토큰 생성](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens#creating-a-personal-access-token-classic) · [아티팩트 다운로드 권한](https://docs.github.com/en/rest/actions/artifacts#download-an-artifact) · [Actions secret 설정](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets)

### 3. IPA 받기

1. 저장소에서 **Actions → Package PadWindows → Run workflow**를 누르고 기본 브랜치를 선택한다. 이 메뉴는 워크플로가 기본 브랜치에 커밋돼 있어야 나타난다. [GitHub 수동 실행 안내](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)
2. 성공한 실행을 열고 아래 **Artifacts**에서 원하는 ZIP을 받는다. 압축을 풀면 IPA와 SHA-256 파일이 나온다. [GitHub 아티팩트 다운로드](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)

| 아티팩트 | 내부 IPA |
| --- | --- |
| `PadWindows-jit-unsigned` | `PadWindows-jit-unsigned.ipa` |
| `PadWindows-se-unsigned` | `PadWindows-se-unsigned.ipa` |

두 IPA 모두 ARM64이며, 기본 iPadOS에 설치하려면 앱과 내장 `iOSHelper` 확장에 Apple 개발자 서명이 필요하다. JIT판은 Xcode 디버거에서 실행해야 한다. 워크플로는 UTM 5.0.9의 두 Sysroot를 사용한다. 토큰 인증을 마쳤는데 다운로드 단계가 실패하면 먼저 해당 UTM 실행에서 아티팩트가 만료됐는지 확인한다. [UTM 5.0.9 의존성](https://github.com/utmapp/UTM/actions/runs/43942792696) · [iPadOS 설치와 서명](https://github.com/utmapp/UTM/blob/305fd07781231754c32eac367fa83ea759ce374a/Documentation/iOSDevelopment.md)

## Mac에서 빌드하고 iPad에 설치

1. ZIP을 푼 폴더에서 아래 명령을 실행한다. Mac에 Xcode와 Python 3이 필요하다. 첫 실행에서 공식 UTM 빌드 의존성을 받으려면 GitHub CLI를 설치하고 `gh auth login`으로 로그인한다. [공식 빌드 의존성](https://github.com/utmapp/UTM/actions/runs/43942792696)

   ```sh
   bash PadWindows/open_on_mac.sh jit
   ```

2. 스크립트가 여는 `CodeSigning.xcconfig`에 Xcode 서명에 사용하는 `DEVELOPMENT_TEAM`과 고유한 `PRODUCT_BUNDLE_PREFIX`를 설정한다. 유료 개발자 팀에서 **Increased Memory Limit**을 프로비저닝할 수 있다면 `DEVELOPER_ACCOUNT_PAID = YES`를 사용한다. iOS 26 이상에서 내장 디스크 도구를 실행하는 `iOSHelper` 확장에도 같은 팀의 서명이 필요하다. [UTM iOS 서명 방식](https://github.com/utmapp/UTM/blob/305fd07781231754c32eac367fa83ea759ce374a/Documentation/iOSDevelopment.md#xcode-development)
3. Mac에 iPad를 연결하고 iPad의 개발자 모드를 켠다. Xcode에서 **iOS** 스킴과 연결된 **실제 iPad**를 선택한다. **Debug executable**을 켠 상태로 Run을 누른다. JIT 개발 빌드를 다시 실행할 때도 Xcode의 Run을 사용한다.
4. 앱에서 **+ → Windows 11 ARM64**를 선택한다. ARM64 ISO를 열고 가상 머신을 생성한 뒤 시작한다. 디스크를 선택하는 단계에서는 새 NVMe 가상 디스크가 대상이다.

같은 스크립트에 `se`를 전달하면 인터프리터용 의존성을 준비한다. Xcode에서 `iOS-SE`를 선택해 빌드할 수 있다. 두 빌드는 앱 컨테이너가 각각 있으므로 기존 가상 머신을 다른 빌드로 옮길 때는 `.utm` 번들을 내보내고 가져온다.

## 성능 확인

게스트에서 같은 작업을 2코어와 3코어 설정으로 각각 세 번 실행하고 중앙값을 비교한다. 예를 들어 Windows 11 ARM64용 7‑Zip을 설치한 뒤 2코어 설정에서 `7z b -mmt=2 -md=22`, 3코어 설정에서 `7z b -mmt=3 -md=22`를 실행해 압축·해제 점수를 기록한다. 가상 CPU 개수를 변경할 때는 Windows를 먼저 종료한다.

Windows PC에서 새 UTM 체크아웃과 기존 PadWindows 체크아웃 모두에 패치를 적용하고, JIT·인터프리터 빌드 조건에서 Swift 문법을 검사했다. 일반 RAM으로 실행한 ARM64 UEFI 시험은 가상 CPU 2개와 3개 구성이 통과했다. Linux의 QEMU에서 4GiB 디스크 매핑을 설정한 별도 시험은 ARM64 게스트 코드가 페이지에 쓰고 다시 읽는 것과 임시 파일에 이름이 남지 않는 것을 확인했다. A2926에서 앱을 서명·설치한 뒤 Windows 부팅과 페이지 회수 효과를 확인하는 단계는 남아 있다.
