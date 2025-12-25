allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Flutter tooling expects Android build outputs under the Flutter project's
// top-level `build/` directory (../build from the Android folder).
// If we keep Gradle defaults, outputs land in `android/app/build`, and
// `flutter build apk` may fail to locate the produced APK even when Gradle
// succeeds.
val flutterRootBuildDir = rootProject.layout.projectDirectory.dir("../build")

rootProject.layout.buildDirectory.set(flutterRootBuildDir)

subprojects {
    project.layout.buildDirectory.set(flutterRootBuildDir.dir(project.name))
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
