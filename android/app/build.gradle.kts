import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing config is read from android/key.properties when present
// (created by CI from the RELEASE_KEYSTORE_* secrets, or by you locally).
// When absent, we fall back to debug signing so `flutter run --release`
// and unconfigured forks still build.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseSigning = keystorePropertiesFile.exists().also { exists ->
    if (exists) keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.teili.split"
    // Pinned so the build stays valid regardless of Flutter's default
    // (targetSdk must be <= compileSdk).
    // flutter_local_notifications 23 needs 37; targetSdk stays at 36.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications requires core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.teili.split"
        // flutter_zxing (QR scanner) requires at least API 23. This only sets a
        // floor: Flutter's default (currently 24) applies while it is higher.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        // Pinned for Play Store rather than tracking Flutter's default, which
        // lags behind the deadline. Google Play requires targeting Android 16
        // (API 36) for app updates from 31 Aug 2026.
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Tesseract4Android comes as standard and OpenMP builds.
        missingDimensionStrategy("parallelization", "standard")
    }

    // AGP adds a Google-encrypted dependency list to the APK signing block,
    // which F-Droid rejects. Keep it for the Play bundle only.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = true
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // F-Droid sets TEILI_UNSIGNED_RELEASE=1: it needs an unsigned APK
            // and signs it with its own key.
            signingConfig = when {
                System.getenv("TEILI_UNSIGNED_RELEASE") == "1" -> null
                hasReleaseSigning -> signingConfigs.getByName("release")
                else -> signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

// Split APKs get versionCode * 10 + ABI (the F-Droid scheme) instead of
// Flutter's ABI * 1000 + versionCode. Flutter sets its value in an
// onVariants block too; this one in the app's build script runs after it, so
// it wins. The legacy applicationVariants API runs too early since Flutter
// 3.50 and gave 10011 instead of 11. The App Bundle keeps the plain versionCode.
val abiCodes = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)
androidComponents {
    onVariants { variant ->
        variant.outputs.forEach { output ->
            val abi = output.filters.find {
                it.filterType == com.android.build.api.variant.FilterConfiguration.FilterType.ABI
            }?.identifier
            val abiVersionCode = abiCodes[abi]
            if (abiVersionCode != null) {
                output.versionCode.set(flutter.versionCode * 10 + abiVersionCode)
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // On-device OCR for "Scan receipt", see settings.gradle.kts.
    implementation(project(":tesseract4android"))
    // Required by flutter_local_notifications (core library desugaring).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
