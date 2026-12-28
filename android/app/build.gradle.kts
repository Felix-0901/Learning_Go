plugins {
    id("com.android.application")
    // Flutter 的 Gradle 外掛必須排在 Android 外掛之後。
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.learning_go"
    // flutter_local_notifications 與 androidx.core 1.19 要求以 API 37 以上編譯；不影響 targetSdk。
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    // whisper_ggml 以 NDK 29 編譯；NDK 向下相容，取需求最高者。
    ndkVersion = "29.0.13113456"

    compileOptions {
        // flutter_local_notifications 的排程需要 java.time，舊版 Android 靠 desugaring 補上。
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 沿用既有的 applicationId：一旦更改，已安裝的 App 會被視為另一個程式，本機資料不會帶過去。
        applicationId = "com.example.learning_go"
        // whisper_ggml 與 gal 都要求 API 24 以上。
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // 尚未設定正式簽章，先沿用 debug 金鑰，讓 `flutter run --release` 可以直接執行。
            // 上架前必須換成自己的 keystore。
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
