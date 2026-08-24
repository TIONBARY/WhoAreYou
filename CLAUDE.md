# WAY (Who Are You) — 명함관리앱

Flutter(Dart) 안드로이드 전용 명함 관리 앱.

- 작업 경로: `D:\dev\etc\WAY`
- 저장소: https://github.com/TIONBARY/WhoAreYou (기본 브랜치 `main`)
- 개인 레포라 푸시 인증은 remote URL에 `TIONBARY@`를 붙인다. 일반 github 자격증명은 회사 계정이라 실패한다.

## 이 앱의 핵심

명함 앞뒤를 촬영하면 **실제 명함처럼 3D로 돌려보는 것**이 이 앱의 존재 이유다.
기능을 더하거나 리팩터링할 때 `lib/widgets/card_3d.dart`의 손맛(관성, 스냅, 광택, 두께)을
망가뜨리지 않는 것이 최우선이다.

**명함은 사진으로만 담는다.** 이름·회사·연락처 같은 텍스트는 모델에도 DB에도 없다.
"이름 정도는 있으면 편하지 않나" 싶어도 **되살리지 말 것.** 2026-08-24에 의도적으로 걷어낸
결정이고, 검색·정렬·연락처 바로걸기가 같이 사라진 것도 그 결정의 일부다.

## 결정 사항 (2026-08-21)

- **Android 전용.** iOS/웹/데스크톱 대응 안 함. `flutter create --platforms android`로 생성.
- **텍스트 입력 없음(2026-08-24).** 이름·회사·부서·직책·연락처·주소·태그·메모 전부 제거했다.
  같이 없어진 것: 검색, 이름/회사순 정렬, 태그 필터, 전화·메일·웹 바로걸기, 사진 없을 때
  이름으로 그려주던 자동 명함 디자인. 남은 건 사진 두 장 + 카드 색 + 즐겨찾기 + 폴더뿐이다.
- **분류는 폴더로만(2026-08-24).** 태그처럼 여러 개 붙이는 방식이 아니라 폴더 하나에 담는다.
- **OCR은 연락처 등록용으로만 쓴다(2026-08-24).** ML Kit로 이름·휴대폰번호를 읽지만
  **읽은 값을 DB에 저장하지 않는다.** 확인받고 시스템 연락처로 넘기고 끝이다.
  명함 모델에 텍스트를 되돌리는 통로로 쓰지 말 것.
- **로컬 SQLite 전용.** 클라우드 동기화·계정 없음. 서버로 나가는 데이터 없음.
- 상태관리 라이브러리 없이 `StatefulWidget` + `setState`로 간다. 화면이 3개뿐이라 충분하다.

## 명령어

```bash
flutter run                  # 실행
flutter test                 # 테스트 45개
flutter analyze              # 정적 분석 (경고 0 유지)
flutter build apk --release  # 릴리즈 APK

# 3D 카드가 각도별로 어떻게 그려지는지 눈으로 확인 (기본 테스트에는 안 잡힌다)
flutter test --update-goldens test/preview_golden.dart   # test/goldens/*.png 생성
```

골든은 사진 없는 빈 면 카드를 쓴다. 거기서 보려는 건 두께·광택·그림자·회전이라 사진이
필요 없고, 가운데 아이콘이 네모로 나오는 건 테스트 환경에 아이콘 폰트가 없어서지 버그가 아니다.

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
lib/models/business_card.dart    명함 모델(사진 경로·영역·색·즐겨찾기뿐). DB는 snake_case
lib/models/card_crop.dart        사진 속 명함 네 모서리(정규화 좌표)
lib/models/card_folder.dart      분류 폴더
lib/data/card_repository.dart    sqflite 싱글턴. 모든 DB 접근은 여기만 통한다
lib/utils/image_store.dart       사진 파일 수명 관리
lib/utils/card_detector.dart     사진에서 명함 사각형 자동 검출
lib/utils/quad_transform.dart    사각형 → 직사각형 투영 변환(호모그래피)
lib/utils/card_snapshot.dart     명함 영역만 펴서 임시 PNG로 (OCR 입력용)
lib/utils/card_reader.dart       ML Kit OCR 호출
lib/utils/contact_guess.dart     읽은 글자에서 이름·번호 골라내기 (순수 Dart)
lib/utils/contact_launcher.dart  시스템 연락처 추가 화면 띄우기
lib/widgets/card_face.dart       명함 한 면 (사진, 없으면 카드 색 빈 면)
lib/widgets/cropped_photo.dart   잡아 둔 영역만 펴서 그리는 사진
lib/widgets/card_3d.dart         3D 뷰어 ★
lib/widgets/card_grid_tile.dart  목록 한 칸 (기울인 미니 명함)
lib/widgets/card_grid.dart       2열 명함 격자 (홈·폴더 화면 공용)
lib/widgets/folder_tile.dart     폴더 한 칸 + '새 폴더' 칸
lib/widgets/folder_picker.dart   폴더 만들기/수정 다이얼로그, 폴더 이동 시트
lib/screens/                     home / card_detail / card_edit / card_crop / folder
```

- **DB 스키마를 바꾸면** `_dbVersion`을 올리고 `onUpgrade`를 반드시 붙일 것. 지금은 v4다.
  v1→v2에서 `front_crop`/`back_crop`을 추가했고, v2→v3에서 텍스트 컬럼 12개를 걷어냈고,
  v3→v4에서 `folders` 표와 `cards.folder_id`를 넣었다.
  컬럼 삭제는 SQLite 버전을 타므로 **새 표를 만들어 옮겨 담고 갈아 끼우는** 방식을 쓴다.
  v3 이관에서 사진 없던 카드도 행은 그대로 남긴다. 남의 데이터를 말없이 지우지 말 것.
- **사진 파일 수명**: `image_picker`가 주는 경로는 캐시라 곧 날아간다. 반드시
  `ImageStore.persist()`로 앱 문서 폴더에 복사한 경로를 DB에 넣는다.
  편집 화면은 `_pendingDelete`(저장되면 지울 옛 사진)와 `_pendingCleanup`(저장 안 하고 나가면
  지울 새 사진)으로 고아 파일을 막고 있다. 사진 관련 코드를 손대면 이 두 집합을 같이 챙길 것.
- **사진은 절대 잘라 저장하지 않는다.** 원본을 그대로 두고 명함 영역은 `CardCrop`(0~1로
  정규화한 네 모서리)만 DB에 넣는다. 재인코딩이 없어 화질·용량 손해가 없고, 영역만 다시
  잡는 것도 된다. `front_crop`/`back_crop`이 빈 문자열이면 영역을 안 잡은 옛 사진이라
  사진 전체를 `BoxFit.cover`로 쓴다.
- **카드 비율**은 `kCardAspectRatio`(90/50, 한국 명함 규격) 하나로 통일. 하드코딩 금지.
- **명함 면에 글자를 그리지 말 것.** 앱이 명함 텍스트를 들고 있지 않다. 사진이 없는 면은
  `_BlankFace`(카드 색 그라디언트)로 끝낸다.

## 분류 폴더

**명함 하나는 폴더 하나에만 들어간다.** 여러 폴더에 동시에 넣는 건 태그지 폴더가 아니다.
그렇게 바꿀 거면 조인 테이블이 필요하니 스키마부터 다시 짜야 한다.

- 홈 화면은 `HomeView.all`(전체 격자)과 `HomeView.folders`(폴더 격자) 둘뿐이다.
- 어느 폴더에도 안 들어간 명함은 **'미분류'** 라는 가짜 폴더로 모인다. DB에는 그런 행이 없고
  `folder_id IS NULL`을 그렇게 부르는 것뿐이다. `FolderSummary.folder == null`이 그 신호다.
  미분류 칸은 담긴 게 있을 때만 보여준다.
- **폴더를 지워도 명함은 안 지운다.** `deleteFolder`가 트랜잭션 안에서 `folder_id`를 NULL로
  밀고 폴더만 지운다. 이 순서를 바꾸면 명함이 유령 폴더를 가리키게 된다.
- 폴더 이동은 두 군데서 된다. 상세 화면의 폴더 칩(바로 이동)과 수정 화면의 분류 섹션이다.
  칩 쪽은 `moveToFolder`로 그 자리에서 UPDATE하고, 수정 화면은 저장할 때 같이 나간다.
- 폴더 이름은 사용자가 서랍에 붙이는 라벨이라 텍스트를 받는다. **명함에 텍스트를 되살리는
  것과는 다른 이야기다.** 폴더 이름을 명함 이름처럼 쓰기 시작하면 그때부터 앞뒤가 안 맞는다.
- **DB 쪽은 단위 테스트로 못 잡는다.** sqflite는 기기가 있어야 돌아서 이관·쿼리는 테스트가
  없다. 폴더 삭제나 이관을 손대면 실기기에서 직접 확인할 것.

## 연락처 등록 (OCR)

상세 화면의 '연락처에 저장' 버튼 → OCR → 확인 시트 → 시스템 연락처 추가 화면.

- **권한을 쓰지 않는다.** `ContactsContract.Intents.Insert` 인텐트로 시스템 '연락처 추가'
  화면을 채워서 띄울 뿐이라 `WRITE_CONTACTS`가 필요 없다. 저장을 누르는 건 사용자다.
  `MainActivity.kt`의 `way/contacts` 채널이 전부고 연락처 패키지는 안 쓴다.
  **연락처 패키지로 갈아타지 말 것.** 권한 하나 늘자고 바꿀 이유가 없다.
- **원본을 그대로 OCR에 넣지 않는다.** `CardSnapshot`이 잡아 둔 영역만 펴서 임시 PNG로 뽑고
  그걸 읽힌다. 배경·손가락이 빠지고 기울기까지 펴져서 인식률이 확 오른다. 다 쓰면 지운다.
- 앞면을 읽고 모자라면 뒷면으로 메운다. 연락처가 뒷면에만 있는 명함이 흔하다.
- **확인 시트는 다이얼로그가 아니라 하단 시트다.** 가운데 띄우면 명함을 가려서 맞는지
  대조할 수가 없다. 이 배치를 바꾸지 말 것.
- 추출 규칙은 `contact_guess.dart`에 순수 Dart로 떼어 놨다. ML Kit 없이 테스트된다.
  손댈 때 `test/contact_guess_test.dart`부터 볼 것.

### 이름 추출이 왜 까다로운가

번호는 `01X` 패턴이라 거의 확실하다. 이름은 추측이다. 규칙을 손댈 때 이 함정들을 기억할 것.

- **'김사원'의 '사원'을 직책으로 보면 안 된다.** 직책·부서는 **딱 그 낱말일 때만** 걸러낸다.
  부분 일치로 바꾸는 순간 멀쩡한 이름이 날아간다.
- **주소 줄의 '강남구'가 이름으로 잡힌다.** 그래서 주소·회사 줄은 줄째로 건너뛴다.
  단 시·군·구는 **뒤에 뭐가 더 붙어 있을 때만** 주소로 본다. 안 그러면 '김상구'가 주소가 된다.
- 크기가 큰 줄에 점수를 더 준다. 이름은 대개 명함에서 제일 큰 글씨다.

## 명함 영역 검출·표시

카메라 사진은 3:4인데 명함 틀은 90:50이라, 사진을 그냥 넣으면 가운데 가로 띠만 남고
배경이 화면을 다 잡아먹는다. 그래서 **찍은 직후 `CardCropScreen`에서 영역을 잡고 넘어간다.**

- `CardDetector` — 흑백 → 3x3 블러 → 소벨 → 허프 직선 → 사각형 후보 채점. 외부 비전
  라이브러리 없이 순수 Dart고, 무거운 계산은 `compute`로 아이솔레이트에 넘긴다.
  검출용으로 긴 변 640px까지 줄여 쓴다(`_workLong`). 허프가 1도 단위라 최대 10px쯤
  어긋나서, 뽑은 선마다 근처 에지 점으로 최소제곱 재정렬(`_refine`)을 한 번 더 돌린다.
- 후보 점수는 **투표수 + 명함 비율(1.8)에 가까운 정도 ×1.6 + 면적 비율 ×0.8**이다.
  세로로 찍힌 명함은 코너 순서를 한 칸 돌려 긴 변이 위로 오게 맞춘다.
- 못 찾으면 `defaultCrop`(가운데 90:50)을 올리고 스낵바로 알린 뒤 손으로 맞추게 한다.
  **검출 실패는 버그가 아니다.** 코너를 끌어 고치는 게 정상 경로다.
- `CroppedPhoto` — 잘린 파일을 만들지 않는다. 원본을 1000x1000 가상 캔버스에 `BoxFit.fill`로
  깔면 이미지 픽셀 좌표가 곧 정규화 좌표가 되고, `quadToRect`가 만든 호모그래피를
  `Transform`에 물려 명함 네 모서리를 카드 사각형에 얹는다. **이 상쇄 관계가 깨지므로
  가상 캔버스를 정사각형이 아닌 걸로 바꾸지 말 것.**
- `cacheWidth`는 명함이 사진에서 차지하는 비율(`widthFraction`)만큼 키워 잡는다. 안 그러면
  목록 썸네일에서 글자가 뭉갠다. 반대로 안 키우고 원본을 통째로 물면 이미지 캐시가 터진다.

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
- 통짜 라이브러리 추가 금지. 지금 의존성은 sqflite / image_picker / path_provider / path /
  **google_mlkit_text_recognition** 뿐이고, 3D도 명함 영역 검출도 순수 Flutter·Dart로 그린다.
  (텍스트를 걷어내면서 `url_launcher`·`intl`은 쓸 데가 없어져 뺐다.)
- **ML Kit만 예외다.** 한글 OCR을 직접 짜는 건 현실적이지 않아 2026-08-24에 예외로 넣었다.
  온디바이스라 사진이 서버로 안 나가고 오프라인에서도 돈다.
  이 예외를 근거로 다른 라이브러리를 들이지 말 것.
- **ML Kit이 APK를 꽤 불린다.** 이 패키지는 한국어뿐 아니라 라틴·중국어·일본어·데바나가리
  인식 모델을 전부 끌고 온다. 릴리즈 APK 증가폭은 아직 안 재 봤다.
  용량이 문제가 되면 Gradle에서 안 쓰는 스크립트 모듈부터 빼 볼 것.
