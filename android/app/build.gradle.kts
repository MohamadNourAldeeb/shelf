import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing (the same key for every build, so updates install over
// the old app). The keystore never lives in the source tree: point
// SHELF_KEY_PROPERTIES at key.properties, or keep it at the default path.
// storeFile in key.properties is relative to that file's folder.
val keyPropertiesFile = file(System.getenv("SHELF_KEY_PROPERTIES") ?: "/mnt/project-files/signing/key.properties")
val keyProperties = Properties().apply {
    if (keyPropertiesFile.exists()) load(FileInputStream(keyPropertiesFile))
}

android {
    namespace = "app.shelf.shelf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // NewPipeExtractor needs newer java.* APIs than Android 12 has.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // Package name is permanent once installed (requirements open question 1).
        applicationId = "app.shelf.android"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 31 // NFR-1: Android 12+
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 64-bit phones only: yt-dlp's bundled Python/ffmpeg are large per
        // ABI. Android 12+ phones are almost all arm64.
        ndk { abiFilters += listOf("arm64-v8a") }
    }

    // youtubedl-android runs Python and ffmpeg from nativeLibraryDir, so
    // native libraries must be extracted at install time.
    packaging {
        jniLibs {
            useLegacyPackaging = true
            // abiFilters alone didn't drop them (the Flutter plugin overrides
            // it); excluding saves ~50 MB of emulator-only libraries.
            excludes += listOf("lib/x86/**", "lib/x86_64/**", "lib/armeabi-v7a/**")
        }
    }

    signingConfigs {
        if (keyPropertiesFile.exists()) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                storeFile = File(keyPropertiesFile.parentFile, keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // No R8: it broke youtubedl-android at runtime in 0.3.1
            // (NoClassDefFoundError on an obfuscated class during yt-dlp
            // init). Flutter's code is AOT-compiled anyway, so the cost is a
            // slightly larger Java/Kotlin dex.
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            // Falls back to debug signing only when key.properties is missing.
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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
    implementation("androidx.core:core-ktx:1.17.0")
    // Site links (YouTube, Facebook, Instagram, …): yt-dlp + Python + ffmpeg.
    implementation("io.github.junkfood02.youtubedl-android:library:0.18.1")
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:0.18.1")
    // Fast path for YouTube (C25). Published by TeamNewPipe on JitPack only.
    implementation("com.github.teamnewpipe:NewPipeExtractor:v0.27.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs_nio:2.1.5")
}
