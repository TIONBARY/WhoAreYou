# ML Kit 글자 인식 — 이 앱은 한국어 인식기만 쓴다.
#
# 플러그인(google_mlkit_text_recognition)의 자바 코드는 중국어·일본어·데바나가리
# 인식기까지 전부 참조하지만, 그 모듈은 일부러 넣지 않았다. 안 쓰는 인식 모델이
# APK를 불리기 때문이다(한국어 모듈만 app/build.gradle.kts에 넣어 뒀다).
#
# 그래서 R8이 그 세 가지를 "Missing class"로 보고 빌드를 세운다. 안 쓰는 게 맞으니
# 경고만 끈다. **다른 언어를 쓰기로 하면 여기서 지우고 모듈을 넣을 것.**
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
