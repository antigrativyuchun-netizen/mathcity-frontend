import java.util.Properties
import java.io.FileInputStream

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
    namespace = "com.mathcityai.mathcity_ai"
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.mathcityai.mathcity_ai"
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

    flavorDimensions += "distribution"
    productFlavors {
        create("standalone") {
            dimension = "distribution"
        }
        create("play") {
            dimension = "distribution"
            minSdk = 24
            targetSdk = 36
        }
    }

    signingConfigs {
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }

        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                val storeFilePath = keystoreProperties.getProperty("storeFile")
                storeFile = if (storeFilePath != null) {
                    val f = file(storeFilePath)
                    if (f.exists()) f else rootProject.file(storeFilePath)
                } else null
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

val verifyReleaseSigning = tasks.register("verifyReleaseSigning") {
    doLast {
        val storeFilePath = keystoreProperties.getProperty("storeFile").orEmpty()
        val configuredStoreFile = storeFilePath.takeIf { it.isNotBlank() }?.let { file(it) }
            ?.takeIf { it.exists() }
            ?: storeFilePath.takeIf { it.isNotBlank() }?.let { rootProject.file(it) }
        val hasSigningConfig = keystorePropertiesFile.exists() &&
            keystoreProperties.getProperty("keyAlias").orEmpty().isNotBlank() &&
            keystoreProperties.getProperty("keyPassword").orEmpty().isNotBlank() &&
            keystoreProperties.getProperty("storePassword").orEmpty().isNotBlank() &&
            configuredStoreFile?.exists() == true
        if (!hasSigningConfig) {
            throw GradleException(
                "Release build requires valid android/key.properties and release keystore (e.g. android/app/mathcity-release.jks). Debug signing fallback is disabled."
            )
        }
    }
}

val stripDevOnlyPluginsForRelease = tasks.register("stripDevOnlyPluginsForRelease") {
    doLast {
        // `in_app_purchase_android` is in pubspec.yaml `dev_dependencies` so test
        // fixtures remain runnable while release Play Families builds exclude it.
        // `flutter pub get` regenerates GeneratedPluginRegistrant.java with dev
        // plugins; ensure Release compilation strips dev-only InAppPurchasePlugin
        // deterministically without manual edits, keeping GoogleSignInPlugin intact.
        val registrant = file("src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java")
        if (registrant.exists()) {
            val original = registrant.readText()
            val cleaned = original.replace(
                Regex("""\s*try\s*\{\s*flutterEngine\.getPlugins\(\)\.add\(new io\.flutter\.plugins\.inapppurchase\.InAppPurchasePlugin\(\)\);\s*\}\s*catch\s*\(Exception e\)\s*\{\s*Log\.e\(TAG,\s*"Error registering plugin in_app_purchase_android[^"]*",\s*e\);\s*\}\n?"""),
                "\n"
            )
            if (cleaned != original) {
                registrant.writeText(cleaned)
            }
        }
    }
}

tasks.configureEach {
    if (name.matches(Regex("(bundle|assemble|package|validateSigning).*Release"))) {
        dependsOn(verifyReleaseSigning)
    }
    if (name.matches(Regex("compile.*ReleaseJavaWithJavac"))) {
        dependsOn(stripDevOnlyPluginsForRelease)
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
    // 100% on-device Apache 2.0 Tesseract 5.5.1 OCR (16 KB ELF page-size compliant,
    // zero telemetry, zero Google Play Services / ML Kit / DataTransport).
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.9.0")
}
