plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeystore = System.getenv("CERTIFICATIONS_RELEASE_KEYSTORE_PATH")

android {
    namespace = "com.asodya.certifications"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.asodya.certifications"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val releaseKeystorePassword = System.getenv("CERTIFICATIONS_RELEASE_KEYSTORE_PASSWORD")
    val releaseKeyAlias = System.getenv("CERTIFICATIONS_RELEASE_KEY_ALIAS")
    val releaseKeyPassword = System.getenv("CERTIFICATIONS_RELEASE_KEY_PASSWORD")
    val hasReleaseSigning = !releaseKeystore.isNullOrBlank() &&
        !releaseKeystorePassword.isNullOrBlank() &&
        !releaseKeyAlias.isNullOrBlank() &&
        !releaseKeyPassword.isNullOrBlank() &&
        file(releaseKeystore).isFile

    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseKeystore!!)
                storePassword = releaseKeystorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
                enableV1Signing = true
                enableV2Signing = true
                enableV3Signing = true
            }
        }
    }
    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                signingConfig = null
                tasks.matching {
                    it.name.contains("Release", ignoreCase = true) &&
                        (it.name.startsWith("assemble") || it.name.startsWith("bundle"))
                }.configureEach {
                    doFirst {
                        throw GradleException(
                            "Release builds require CERTIFICATIONS_RELEASE_KEYSTORE_PATH, " +
                                "CERTIFICATIONS_RELEASE_KEYSTORE_PASSWORD, " +
                                "CERTIFICATIONS_RELEASE_KEY_ALIAS, and " +
                                "CERTIFICATIONS_RELEASE_KEY_PASSWORD. " +
                                "Unsigned or debug-signed release builds are forbidden."
                        )
                    }
                }
            }
        }
    }
}

flutter {
    source = "../.."
}
