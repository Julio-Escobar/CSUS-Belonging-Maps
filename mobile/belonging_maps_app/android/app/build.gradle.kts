import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "edu.csus.belongingmaps"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "edu.csus.belongingmaps"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Reads android/key.properties (gitignored). See key.properties setup instructions.
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

// ArcGIS Maps SDK 200.8 only ships 64-bit native libraries (arm64-v8a and
// x86_64), so a 32-bit phone could install the app and then crash at launch.
// Flutter adds armeabi-v7a to every build type when its plugin loads; this
// runs after that and replaces it, so Google Play only offers the app to
// 64-bit devices.
android.buildTypes.configureEach {
    ndk {
        abiFilters.clear()
        abiFilters += listOf("arm64-v8a", "x86_64")
    }
}

flutter {
    source = "../.."
}

dependencies {
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
}

tasks.configureEach {
    if (name == "signReleaseBundle" || name == "validateSigningRelease") {
        doFirst {
            if (!keystorePropertiesFile.exists()) {
                throw GradleException(
                    "Missing ${keystorePropertiesFile.absolutePath}. Create android/key.properties with storePassword, keyPassword, keyAlias, and storeFile before building a release."
                )
            }
            val requiredKeys = listOf("storePassword", "keyPassword", "keyAlias", "storeFile")
            val missing = requiredKeys.filter { keystoreProperties.getProperty(it).isNullOrBlank() }
            if (missing.isNotEmpty()) {
                throw GradleException(
                    "android/key.properties is missing required properties: ${missing.joinToString(", ")}"
                )
            }
            val keystoreFile = file(keystoreProperties.getProperty("storeFile"))
            if (!keystoreFile.exists()) {
                throw GradleException(
                    "Keystore file not found at ${keystoreFile.absolutePath} (from storeFile in android/key.properties)."
                )
            }
        }
    }
}
