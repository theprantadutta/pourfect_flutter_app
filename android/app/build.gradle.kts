import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // Uploads R8's mapping file with each release build, so a native crash in
    // Crashlytics names real classes instead of a.b.c.
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing material, if it has been provided. Absent on a fresh clone
// and on CI until the secret is wired, which is why every use is null-checked.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties: Properties? = if (keystorePropertiesFile.exists()) {
    Properties().apply {
        keystorePropertiesFile.inputStream().use { stream -> load(stream) }
    }
} else {
    null
}

android {
    // Matches applicationId. These are separate settings and only applicationId
    // is what Play identifies the app by — but the namespace is what
    // ".MainActivity" in the manifest resolves against, and what shows up in
    // adb and in every stack trace. Leaving it as the Flutter template default
    // meant crash reports named com.example.
    namespace = "com.pranta.pourfect"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // KEEP DOT-FILES IN THE APK. Android's default asset ignore list includes
    // ".*", and since Flutter 3.50 the build no longer overrides it, so a
    // release build silently dropped assets/flutter_assets/.env. AppEnv then
    // found no backend and the game ran offline-only. This is the default
    // list minus ".*".
    androidResources {
        ignoreAssetsPattern =
            "!.svn:!.git:!.ds_store:!*.scc:!CVS:!thumbs.db:!picasa.ini:!*~"
    }

    compileOptions {
        // REQUIRED BY flutter_local_notifications, not a general nicety.
        //
        // It calls java.time APIs that did not exist before API 26, and this
        // app ships to minSdk 24. Without desugaring the build fails outright
        // with a message naming the plugin's classes rather than the cause,
        // which is a confusing half-hour for whoever meets it first.
        isCoreLibraryDesugaringEnabled = true

        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.pranta.pourfect"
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

        // Also for flutter_local_notifications: its receivers and the desugar
        // library push the method count past the 65k dex limit. Harmless on
        // its own — every device this ships to loads multiple dex files
        // natively — but the build fails without it.
        multiDexEnabled = true

        // Analytics and Crashlytics report from RELEASE builds only. Set here,
        // in the manifest, because the SDK logs first_open and session_start
        // natively before any Dart runs; the Dart switch in
        // crash_reporting.dart would be too late for those. Release overrides
        // these below.
        manifestPlaceholders["firebaseTelemetry"] = "false"
    }

    signingConfigs {
        // Release signing comes from android/key.properties, which is
        // gitignored and never committed. Drop the file and a keystore beside
        // it and release builds are signed properly with no code change.
        //
        //   storeFile=upload-keystore.jks
        //   storePassword=...
        //   keyAlias=upload
        //   keyPassword=...
        //
        // LOSING THAT KEYSTORE IS UNRECOVERABLE: Play will not accept an
        // update signed by anything else, so the app can never be updated
        // again under the same listing. Back it up somewhere that is not this
        // machine before the first upload.
        if (keystoreProperties != null) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            manifestPlaceholders["firebaseTelemetry"] = "true"

            // Debug keys are a LOCAL CONVENIENCE so `flutter run --release`
            // works without a keystore. A build signed with them cannot be
            // published — Play rejects the debug certificate — so the fallback
            // is loud rather than silent.
            signingConfig = if (keystoreProperties != null) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "POURFECT: no android/key.properties — signing this " +
                        "release build with DEBUG keys. It cannot be uploaded to Play."
                )
                signingConfigs.getByName("debug")
            }

            // R8 renames Room's generated WorkDatabase_Impl, which WorkManager
            // then fails to instantiate by name — a crash that only appears in
            // a minified build. See proguard-rules.pro.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
    // The desugar runtime that `isCoreLibraryDesugaringEnabled` above needs.
    // Version is coupled to AGP: too old and the build fails against AGP 9,
    // too new and it demands a newer AGP than this project pins.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")

    // For PourfectApplication, which switches telemetry off on Test Lab
    // devices before any Activity runs. The BoM matches the one the
    // FlutterFire plugins pin (firebase_core's FirebaseSDKVersion), so this
    // adds no new versions, only makes the classes visible to app code.
    implementation(platform("com.google.firebase:firebase-bom:34.19.0"))
    implementation("com.google.firebase:firebase-analytics")
    implementation("com.google.firebase:firebase-crashlytics")
}
