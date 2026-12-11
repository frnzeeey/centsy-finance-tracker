import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.frnz.centsy"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications needs java.time on older Android (ADR-031).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Placeholder ID (decision D-5): confirm against an owned domain before first store upload.
        applicationId = "com.frnz.centsy"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Release signing (SECURITY_REQUIREMENTS §3, ADR-063): the upload key
    // and its passwords live outside the repo, in android/key.properties
    // (git-ignored, as are *.jks and *.keystore):
    //   storeFile=<absolute path to the upload keystore>
    //   storePassword=...
    //   keyAlias=...
    //   keyPassword=...
    // Without that file a release build is signed with the debug key so
    // `flutter run --release` still works on this computer; Google Play
    // refuses such a build, and Gradle says so below.
    val releaseKeyFile = rootProject.file("key.properties")
    val releaseKey = Properties().apply {
        if (releaseKeyFile.exists()) releaseKeyFile.inputStream().use { load(it) }
    }
    signingConfigs {
        if (releaseKeyFile.exists()) {
            create("release") {
                storeFile = file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseKeyFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "Centsy: android/key.properties not found; this release " +
                        "build is signed with the debug key and cannot be " +
                        "uploaded to Google Play.",
                )
                signingConfigs.getByName("debug")
            }
            // R8 shrinking and obfuscation. Flutter turns these on for
            // release builds already; stated here so they cannot be lost.
            // Dart code is obfuscated with --obfuscate (README, Releasing).
            isMinifyEnabled = true
            isShrinkResources = true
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // AppCompat launch themes for local_auth (ADR-036).
    implementation("androidx.appcompat:appcompat:1.7.1")
}
