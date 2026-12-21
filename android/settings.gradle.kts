pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")

// On-device OCR for "Scan receipt", built from source like the plugins'
// native code. tool/fetch_tesseract4android.sh puts the source there.
val tesseract4android = file("../.tesseract4android/tesseract4android")
require(tesseract4android.isDirectory) {
    "Tesseract4Android is missing. Run tool/fetch_tesseract4android.sh first"
}
include(":tesseract4android")
project(":tesseract4android").projectDir = tesseract4android
