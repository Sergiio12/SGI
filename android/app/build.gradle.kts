// SPDX-FileCopyrightText: 2026 Sergio Asensio Rodriguez
// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties()
val signingPropertiesFile = rootProject.file("key.properties")
if (signingPropertiesFile.exists()) {
    signingPropertiesFile.inputStream().use(signingProperties::load)
}

fun signingValue(environmentName: String, propertyName: String): String? =
    System.getenv(environmentName)?.takeIf { it.isNotBlank() }
        ?: signingProperties.getProperty(propertyName)?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("ANDROID_KEYSTORE_PATH", "storeFile")
val releaseStorePassword = signingValue("ANDROID_KEYSTORE_PASSWORD", "storePassword")
val releaseKeyAlias = signingValue("ANDROID_KEY_ALIAS", "keyAlias")
val releaseKeyPassword = signingValue("ANDROID_KEY_PASSWORD", "keyPassword")
val hasReleaseSigning = listOf(
    releaseStoreFile,
    releaseStorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
).all { it != null }
val requireReleaseSigning = providers.gradleProperty("requireReleaseSigning").orNull == "true" ||
    System.getenv("REQUIRE_ANDROID_SIGNING") == "true"

if (requireReleaseSigning && !hasReleaseSigning) {
    throw GradleException(
        "Release signing is required but is not configured. Provide " +
            "ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD, " +
            "ANDROID_KEY_ALIAS and ANDROID_KEY_PASSWORD."
    )
}

android {
    namespace = "es.sgi.system"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "es.sgi.system"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = rootProject.file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
                // v2 is required on Android 7+; v3 enables key rotation. v4
                // is an optional .idsig sidecar that apksigner emits next to
                // an APK; Play re-signs the uploaded bundle, so it is not a
                // distribution requirement.
                enableV2Signing = true
                enableV3Signing = true
                enableV4Signing = true
            }
        }
    }

    buildTypes {
        release {
            // A release without credentials is deliberately unsigned rather than
            // silently signed with the debug key. CI/release scripts can opt into
            // a hard failure with -PrequireReleaseSigning=true.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                println("WARNING: building an unsigned release; configure release signing before distribution")
            }
        }
    }

    packaging {
        jniLibs {
            // A single --target-platform APK (for example android-arm64 for
            // modern phones) must not package other ABIs from plugin AARs:
            // they inflate the APK and make aapt2 advertise architectures the
            // Flutter engine cannot run on.
            val singlePlatform = providers.gradleProperty("target-platform").orNull
                ?.takeIf { !it.contains(',') }
            val abi = when (singlePlatform?.trim()) {
                "android-arm64" -> "arm64-v8a"
                "android-arm" -> "armeabi-v7a"
                "android-x64" -> "x86_64"
                else -> null
            }
            if (abi != null) {
                val allAbis = listOf(
                    "armeabi",
                    "armeabi-v7a",
                    "arm64-v8a",
                    "x86",
                    "x86_64",
                    "mips",
                    "mips64",
                )
                excludes += allAbis
                    .filter { it != abi }
                    .map { "lib/$it/**" }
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
    // Requerido por flutter_local_notifications para APIs de Java 8+ en versiones antiguas de Android
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

    // Requerido para la API nativa de pantalla de carga (Theme.SplashScreen)
    implementation("androidx.core:core-splashscreen:1.0.1")

}
