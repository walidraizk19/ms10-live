import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.ms10live.ms10_live"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications requires core library desugaring.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.ms10live.ms10_live"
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
        // Universal build: every ABI Flutter ships, so the APK installs on old
        // 32-bit phones as well as 64-bit ones. Set MS10_ABI=arm64 to cut it
        // down to arm64-v8a only when the build box cannot hold the universal
        // one (that APK would refuse to install on 32-bit devices).
        val onlyAbi = System.getenv("MS10_ABI") ?: ""
        if (onlyAbi.isNotEmpty()) ndk { abiFilters += listOf(onlyAbi) }
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file("${keystoreProperties["storeFile"] as String}")
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    // With MS10_ABI set, drop every other ABI's native libraries so the APK
    // declares one ABI only. Otherwise a 32-bit phone would install it and
    // crash on launch, because the Flutter engine is arm64-only here.
    if ((System.getenv("MS10_ABI") ?: "").isNotEmpty()) {
        packaging {
            jniLibs {
                excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**", "lib/x86/**", "lib/mips/**")
            }
        }
    }

    lint {
        // The build box has 2GB RAM: lintVitalAnalyzeRelease runs a full
        // Android lint pass whose heap use gets the Gradle daemon OOM-killed.
        // flutter analyze already covers the Dart side.
        checkReleaseBuilds = false
        abortOnError = false
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            // 2GB build box: R8 dies on metaspace; v1.0.0 shipped unminified.
            isMinifyEnabled = false
            isShrinkResources = false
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

// 2GB build box: run javac in a forked process with its own heap so the
// Gradle daemon does not OOM during compileReleaseJavaWithJavac.
tasks.withType<JavaCompile>().configureEach {
    options.isFork = true
    options.forkOptions.jvmArgs = listOf("-Xmx384m", "-XX:MaxMetaspaceSize=96m")
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
    // The native receiver needs the FCM SDK and AndroidX in the app module
    // itself: the Flutter plugin's copy is only visible inside its own module.
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("com.google.firebase:firebase-messaging:24.1.0")
}
