plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key stays out of the repository: GitHub Actions passes it in from the repository's secrets.
val keyFile: String? = System.getenv("ANDROID_KEYSTORE_PATH")
val keySecret: String? = System.getenv("ANDROID_KEYSTORE_PASSWORD")

android {
    namespace = "com.ezmodev.masareef"
    compileSdk = 37 // flutter_local_notifications needs it
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true // for scheduled notifications on older phones
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.ezmodev.masareef"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyFile != null) {
            create("release") {
                storeFile = file(keyFile)
                storeType = "pkcs12"
                storePassword = keySecret
                keyAlias = "masareef"
                keyPassword = keySecret
            }
        }
    }

    buildTypes {
        release {
            // Without the key the build still works, but Google sign-in will not accept it.
            signingConfig = signingConfigs.getByName(if (keyFile != null) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
