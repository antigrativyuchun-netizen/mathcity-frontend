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
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                signingConfig = signingConfigs.getByName("debug")
            }
        }
    }
}

val verifyPlayReleaseSigning = tasks.register("verifyPlayReleaseSigning") {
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
                "Play release build requires a valid android/key.properties and release keystore."
            )
        }
    }
}

tasks.configureEach {
    if (name.matches(Regex("(bundle|assemble|package)PlayRelease"))) {
        dependsOn(verifyPlayReleaseSigning)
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
