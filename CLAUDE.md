# WAY (Who Are You) — 명함관리앱

Flutter(Dart) 안드로이드 전용 명함 관리 앱.

- 작업 경로: `D:\dev\etc\WAY`
- 저장소: https://github.com/TIONBARY/WhoAreYou (기본 브랜치 `main`)
- 개인 레포라 푸시 인증은 remote URL에 `TIONBARY@`를 붙인다. 일반 github 자격증명은 회사 계정이라 실패한다.

## 이 앱의 핵심

명함 앞뒤를 촬영하면 **실제 명함처럼 3D로 돌려보는 것**이 이 앱의 존재 이유다.
기능을 더하거나 리팩터링할 때 `lib/widgets/card_3d.dart`의 손맛(관성, 스냅, 광택, 두께)을
망가뜨리지 않는 것이 최우선이다.

## 결정 사항 (2026-08-21)

- **Android 전용.** iOS/웹/데스크톱 대응 안 함. `flutter create --platforms android`로 생성.
- **OCR 미포함.** 명함 텍스트 자동 추출은 나중 과제. 지금은 사진 + 수동 입력.
- **로컬 SQLite 전용.** 클라우드 동기화·계정 없음. 서버로 나가는 데이터 없음.
- 상태관리 라이브러리 없이 `StatefulWidget` + `setState`로 간다. 화면이 3개뿐이라 충분하다.

## 명령어

```bash
flutter run                  # 실행
flutter test                 # 테스트 13개
flutter analyze              # 정적 분석 (경고 0 유지)
flutter build apk --release  # 릴리즈 APK

# 3D 카드가 각도별로 어떻게 그려지는지 눈으로 확인 (기본 테스트에는 안 잡힌다)
flutter test --update-goldens test/preview_golden.dart   # test/goldens/*.png 생성
```

`test/preview_golden.dart`는 파일명이 `_test.dart`가 아니라서 `flutter test`에 안 잡힌다.
회전 각도만 바꿔 렌더한 이미지를 보려는 용도이므로, 픽셀이 달라졌다고 실패해서는 안 되기 때문이다.
디자인을 손봤으면 `--update-goldens`로 다시 뽑아서 눈으로 확인할 것.

첫 Gradle 빌드는 4분 넘게 걸린다. 타임아웃 잡을 때 감안할 것.

## 릴리즈

`.github/workflows/release.yml` — `v*` 태그를 밀면 analyze → test → APK 빌드 → Release 생성.

- **태그와 `pubspec.yaml`의 version이 다르면 워크플로가 먼저 실패한다.** 버전 올리는 커밋을
  먼저 넣고 태그를 달 것. 이 검사는 일부러 넣은 것이니 빼지 말 것.
- 통합 APK와 ABI별 APK는 `build/app/outputs/flutter-apk`를 공유한다. 두 번째 빌드가 첫 번째
  산출물을 덮을 수 있어서, 워크플로는 **빌드 직후 바로 `dist/`로 복사**한다. 순서를 바꾸지 말 것.
- `android/gradlew`와 wrapper jar는 `.gitignore`에 잡혀 있지만 CI는 정상이다.
  Flutter 툴이 빌드할 때 SDK에서 wrapper를 주입해준다.

**서명**: `android/key.properties`가 있으면 그 키로, 없으면 디버그 키로 서명한다
(`android/app/build.gradle.kts`의 `hasReleaseKeystore`). 디버그 키는 빌드할 때마다 서명이
달라져서 폰에 덮어 설치가 안 되고 지웠다 깔아야 한다. 배포를 이어갈 거면 keystore를 만들어
CI 시크릿 4개(`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`)에 넣을 것.
keystore와 key.properties는 절대 커밋하지 말 것(이미 .gitignore에 있다).

## 구조와 규칙

```
lib/models/business_card.dart    명함 모델. DB 컬럼은 snake_case, Dart 필드는 camelCase
lib/data/card_repository.dart    sqflite 싱글턴. 모든 DB 접근은 여기만 통한다
lib/utils/image_store.dart       사진 파일 수명 관리
lib/widgets/card_face.dart       명함 한 면 (사진 or 자동 디자인)
lib/widgets/card_3d.dart         3D 뷰어 ★
lib/screens/                     home / card_detail / card_edit
```

- **DB 스키마를 바꾸면** `_dbVersion`을 올리고 `onUpgrade`를 반드시 붙일 것. 지금은 v1이라 없다.
- **사진 파일 수명**: `image_picker`가 주는 경로는 캐시라 곧 날아간다. 반드시
  `ImageStore.persist()`로 앱 문서 폴더에 복사한 경로를 DB에 넣는다.
  편집 화면은 `_pendingDelete`(저장되면 지울 옛 사진)와 `_pendingCleanup`(저장 안 하고 나가면
  지울 새 사진)으로 고아 파일을 막고 있다. 사진 관련 코드를 손대면 이 두 집합을 같이 챙길 것.
- **카드 비율**은 `kCardAspectRatio`(90/50, 한국 명함 규격) 하나로 통일. 하드코딩 금지.
- **폰트 크기**는 카드 폭 대비 `scale`을 곱해서 쓴다. 썸네일과 상세 뷰가 같은 그림이어야 한다.

## 3D 뷰어 주의점

- 회전 감도는 `0.011 rad/px`(좌우), `0.008`(상하). 테스트가 이 값을 전제로 픽셀 거리를 계산하므로
  바꾸면 `test/card_3d_test.dart`도 같이 손봐야 한다.
- **드래그 부호를 뒤집지 말 것.** Flutter는 +z가 화면 안쪽이라 `rotateY(+θ)`가 오른쪽 모서리를
  앞으로 끌어당긴다. 실제 카드를 미는 느낌(오른쪽으로 밀면 오른쪽이 뒤로)을 내려면
  `_rotY -= dx`, `_rotX += dy`가 맞다. 관성 스냅(`_settle`)의 속도 부호도 같이 간다.
- 뒷면은 `rotateY(π)` 후 배치해야 글자가 거울상이 안 된다. 광택 방향도 뒷면에서 부호를 뒤집는다.
- `Matrix4`의 `translate`/`scale`은 deprecated. `translateByDouble`/`scaleByDouble`을 쓴다.
- 보이는 면 하나만 렌더링한다(`cos(rotY) >= 0`). 양면을 동시에 그리면 z-fighting이 난다.

## 안 할 것

- 카메라 권한을 `AndroidManifest.xml`에 선언하지 말 것. `image_picker`는 인텐트로 처리하므로
  선언하는 순간 런타임 권한 요청이 필요해져서 오히려 깨진다.
- 통짜 라이브러리 추가 금지. 지금 의존성은 sqflite / image_picker / path_provider /
  url_launcher / path / intl 뿐이고, 3D는 순수 Flutter로 그린다.
