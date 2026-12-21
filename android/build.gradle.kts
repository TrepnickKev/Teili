allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Plugins that set no ndkVersion (e.g. flutter_zxing, which builds zxing-cpp)
// would fall back to AGP's default NDK. Build them with the app's NDK, so a
// single NDK is enough (F-Droid installs only the one its recipe names). A
// plugin's own ndkVersion is applied later and still wins.
//
// Their native libraries are also linked without a build ID (see
// reproducible.cmake): it hashes build paths, which differ between the GitHub
// runner and F-Droid's build server, and would break the reproducible build.
subprojects {
    plugins.withId("com.android.library") {
        val appNdk = project(":app").extensions
            .getByType<com.android.build.api.dsl.ApplicationExtension>().ndkVersion
        extensions.configure<com.android.build.api.dsl.LibraryExtension> {
            ndkVersion = appNdk
            defaultConfig.externalNativeBuild.cmake.arguments +=
                "-DCMAKE_PROJECT_INCLUDE=${rootProject.file("reproducible.cmake").invariantSeparatorsPath}"
        }
    }
}

// Tesseract4Android's own build reads its version from the root project, and
// pins an older NDK. Build it with the app's NDK like every other plugin.
extra["tesseract4AndroidVersion"] = "4.9.0"
project(":tesseract4android") {
    plugins.withId("com.android.library") {
        extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
            // After its build script, so the app's NDK wins over its own.
            finalizeDsl { android ->
                android.ndkVersion = project(":app").extensions
                    .getByType<com.android.build.api.dsl.ApplicationExtension>()
                    .ndkVersion
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
