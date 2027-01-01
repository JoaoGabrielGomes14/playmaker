plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A version such as 3.0.0-beta.1 is a separate app with its own data.
val beta = rootProject.file("../pubspec.yaml").readLines().any { it.startsWith("version:") && "-beta" in it }

android {
    namespace = "org.playmaker"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (beta) "org.playmaker.beta" else "org.playmaker"
        manifestPlaceholders["label"] = if (beta) "Playmaker Beta" else "Playmaker"
        manifestPlaceholders["icon"] = if (beta) "@mipmap/ic_launcher_beta" else "@mipmap/ic_launcher"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("coach") {
            storeFile = rootProject.file("../.signing/playmaker.p12")
            storePassword = rootProject.file("../.signing/store.password").takeIf { it.exists() }?.readText()?.trim()
            keyPassword = storePassword
            keyAlias = "playmaker"
        }
    }
    buildTypes {
        release {
            // A test build on a computer without the key says so out loud:
            // PLAYMAKER_TEST_SIGNING=1 signs with the debug key instead.
            signingConfig =
                if (System.getenv("PLAYMAKER_TEST_SIGNING") == "1") {
                    signingConfigs.getByName("debug")
                } else {
                    signingConfigs.getByName("coach")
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
    implementation("androidx.core:core:1.17.0")
}
