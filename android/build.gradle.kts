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

// Skip "lint vital" (the lint pass that runs automatically on release builds,
// e.g. :webview_flutter_android:lintVitalAnalyzeRelease). The lint bundled
// with this Android Gradle Plugin needs Java 21; on Java 17 it crashes with
// NoSuchMethodError: java.util.List.removeLast(). It only checks code, so
// skipping it changes nothing in the APK. Run lint by hand when wanted:
//   gradlew :app:lintRelease   (with Gradle on Java 21)
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) enabled = false
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
