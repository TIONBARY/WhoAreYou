# WAY — Who Are You

명함을 사진으로 담고, **실제 명함처럼 손으로 돌려보는** 안드로이드 명함 관리 앱.

앞뒤를 촬영해 두면 두께와 광택, 바닥 그림자까지 있는 3D 카드로 재현된다.
드래그하면 카드가 따라 돌고, 손을 떼면 관성만큼 더 돌다가 가까운 면에 스르륵 붙는다.

## 주요 기능

- **3D 명함 뷰어** — 좌우 드래그로 회전, 위아래로 기울이기, 두 번 탭 또는 버튼으로 뒤집기
- **앞/뒤 사진** — 카메라 촬영 또는 갤러리 선택. 앱 전용 폴더에 복사해 보관
- **자동 명함 디자인** — 사진이 없으면 입력한 이름·회사·연락처로 명함을 그려준다 (8가지 색상)
- **실시간 미리보기** — 등록/수정 화면에서 입력하는 대로 3D 카드가 바로 바뀐다
- **검색·분류** — 이름/회사/전화/메모 전체 검색, 태그 필터, 즐겨찾기, 3가지 정렬
- **바로 연결** — 전화·메일·웹사이트 탭 한 번으로 실행, 길게 눌러 복사
- **완전 오프라인** — 로컬 SQLite에만 저장. 서버로 나가는 데이터 없음

## 실행

```bash
git clone https://github.com/TIONBARY/WhoAreYou.git
cd WhoAreYou
flutter pub get
flutter run                  # 연결된 안드로이드 기기/에뮬레이터
flutter build apk --release  # 릴리즈 APK
```

## 테스트

```bash
flutter test      # 모델 직렬화 + 3D 뷰어 동작 13개
flutter analyze

# 3D 카드를 각도별로 렌더해 이미지로 확인 (test/goldens/)
flutter test --update-goldens test/preview_golden.dart
```

## 설치 (APK)

[Releases](https://github.com/TIONBARY/WhoAreYou/releases)에서 APK를 받아 폰에 설치한다.
대부분의 기기는 `arm64-v8a`, 모르겠으면 `universal`을 받으면 된다.
설치할 때 "출처를 알 수 없는 앱" 허용이 한 번 필요하다.

## 릴리즈

`v` 태그를 밀면 GitHub Actions가 분석·테스트·APK 빌드를 거쳐 Release를 만든다.

```bash
# 1. pubspec.yaml 의 version 을 먼저 올린다 (태그와 다르면 워크플로가 실패한다)
# 2. 커밋 후 태그를 민다
git tag v1.0.1
git push origin v1.0.1
```

ABI별 APK 3종 + 통합 APK가 릴리즈에 붙는다.

**서명**: `KEYSTORE_BASE64` / `KEYSTORE_PASSWORD` / `KEY_ALIAS` / `KEY_PASSWORD` 시크릿이
등록돼 있으면 그 키로 서명한다. 없으면 디버그 키로 서명되는데, 이 경우 빌드마다 서명이 달라져
**기존 앱을 지우고 다시 설치**해야 한다. 로컬에서도 `android/key.properties`를 두면 같은 키를 쓴다.

## 구조

```
lib/
├── main.dart                    앱 진입점
├── models/business_card.dart    명함 모델 (DB 매핑, 표시용 파생값)
├── data/card_repository.dart    sqflite 저장소 (검색·필터·정렬·태그 집계)
├── theme/app_theme.dart         전역 테마 + 명함 색상 팔레트
├── utils/image_store.dart       사진을 앱 문서 폴더로 복사·삭제
├── widgets/
│   ├── card_face.dart           명함 한 면 (사진 또는 자동 디자인)
│   ├── card_3d.dart             3D 명함 뷰어 ★ 핵심
│   └── card_list_tile.dart      목록 한 줄 (기울인 미니 명함)
└── screens/
    ├── home_screen.dart         목록 · 검색 · 필터
    ├── card_detail_screen.dart  3D 뷰어 + 연락처
    └── card_edit_screen.dart    등록/수정 + 실시간 미리보기
```

## 3D는 어떻게 그리나

외부 3D 엔진 없이 Flutter `Transform` + `Matrix4`만 쓴다.

- `setEntry(3, 2, 0.0011)`로 원근을 넣고 `rotateX`/`rotateY`로 카드를 돌린다
- 얇은 판 7겹을 Z축으로 조금씩 어긋나게 쌓아 **종이 두께(옆면)** 를 만든다
- 보이는 면만 렌더링하고, 뒷면은 `rotateY(π)`로 되돌려 글자가 거울처럼 뒤집히지 않게 한다
- 광택은 회전각(`sin`)을 그라디언트 방향에 물려 각도에 따라 흐르게 한다
- 바닥 그림자는 3D 변환 바깥에 따로 그려 회전에 맞춰 넓이·위치가 바뀐다

## 기술 스택

Flutter 3.41 / Dart 3.11 · sqflite · image_picker · path_provider · url_launcher

## 데이터

명함 정보는 앱 내부 SQLite(`way_cards.db`), 사진은 앱 문서 폴더(`card_images/`)에만 저장된다.
명함을 삭제하면 딸린 사진 파일도 함께 지워진다.

## 로드맵

- [ ] OCR — 촬영한 명함에서 이름·연락처 자동 추출 (ML Kit 온디바이스)
- [ ] vCard / JSON 내보내기·가져오기
- [ ] 연락처 앱 연동
