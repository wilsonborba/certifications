pluginManagement {
    val flutterSdkPath = run {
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
    id("com.android.application") version "8.11.1" apply false
    id("org.jetbrains.kotlin.android") version "2.2.20" apply false
}

// Refuse an Android build whose exact worktree missed native plugin generation.
val pluginMetadata = file("../.flutter-plugins-dependencies")
check(pluginMetadata.isFile) {
    "Flutter plugin metadata is missing. Run flutter pub get in this checkout."
}
val pluginRegistrant = file("app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java")
check(pluginRegistrant.isFile) {
    "Android plugin registration is missing. Run flutter pub get in this checkout."
}
val registrations = pluginRegistrant.readText()
for (required in listOf("FlutterSecureStoragePlugin", "UrlLauncherPlugin", "FilePickerPlugin")) {
    check(registrations.contains(required)) {
        "Android plugin registration is incomplete. Run flutter pub get in this checkout."
    }
}

include(":app")
