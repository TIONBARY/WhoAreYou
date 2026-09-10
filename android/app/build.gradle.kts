import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// android/key.properties 가 있으면 그 키로 릴리즈를 서명하고, 없으면 디버그 키로 떨어진다.
// key.properties와 keystore는 .gitignore로 막혀 있고, CI에서는 시크릿으로 만들어 쓴다.
// 디버그 키로 서명된 APK는 빌드할 때마다 서명이 달라져서, 폰에 덮어 설치가 안 되고
// 지웠다 다시 깔아야 한다. 그래서 배포용으로는 keystore를 두는 편이 낫다.
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
val keystoreProperties = Properties().apply {
    if (hasReleaseKeystore) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}

android {
    namespace = "com.tionbary.way"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.tionbary.way"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                // storeFile 경로는 android/ 기준 상대경로로 적는다.
                storeFile = rootProject.file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // 릴리즈는 R8로 축소된다. 규칙 파일을 안 걸면 안 쓰는 언어 인식기를 못 찾아
            // minifyReleaseWithR8에서 빌드가 통째로 깨진다.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    // google_mlkit_text_recognition은 언어 모델을 compileOnly로만 선언한다.
    // 앱에서 직접 넣지 않으면 클래스 자체가 APK에 안 들어가서, 릴리즈는 R8에서 깨지고
    // 디버그는 빌드는 되지만 인식기를 만드는 순간 런타임에 죽는다.
    // **한국어만 넣는다.** 중국어·일본어·데바나가리는 쓰지 않고, 넣으면 APK만 커진다.
    implementation("com.google.mlkit:text-recognition-korean:16.0.1")
}

flutter {
    source = "../.."
}
