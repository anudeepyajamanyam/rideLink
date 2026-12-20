import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val envStoreFile: String? = System.getenv("RIDELINK_KEYSTORE_PATH")
val envStorePassword: String? = System.getenv("RIDELINK_KEYSTORE_PASSWORD")
val envKeyAlias: String? = System.getenv("RIDELINK_KEY_ALIAS")
val envKeyPassword: String? = System.getenv("RIDELINK_KEY_PASSWORD")

val hasReleaseSigning = (!envStoreFile.isNullOrBlank() &&
    !envStorePassword.isNullOrBlank() &&
    !envKeyAlias.isNullOrBlank() &&
    !envKeyPassword.isNullOrBlank()) || keystorePropertiesFile.exists()

android {
    namespace = "com.ridelink.ridelink"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.ridelink.ridelink"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(
                    envStoreFile ?: keystoreProperties.getProperty("storeFile")
                )
                storePassword =
                    envStorePassword ?: keystoreProperties.getProperty("storePassword")
                keyAlias = envKeyAlias ?: keystoreProperties.getProperty("keyAlias")
                keyPassword =
                    envKeyPassword ?: keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Uses env/GitHub Secrets release signing when configured; falls back to
            // debug signing only for local/CI verification without secrets.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
