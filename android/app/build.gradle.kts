import java.io.FileInputStream
import java.util.Properties

// Clé de signature Play Store (« upload key »). Elle n'est jamais versionnée :
// en local, android/key.properties ; dans GitHub Actions, ce fichier est créé
// à partir des secrets du dépôt. Sans clé, la version release est signée avec
// la clé de debug (APK de test uniquement, refusé par le Play Store).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.imtidad.app"
    // 37 : exigé par flutter_local_notifications et androidx.core 1.19.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Nécessaire aux notifications programmées (flutter_local_notifications).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.imtidad.app"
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
        // Clé fixe pour les APK de test, versionnée dans le dépôt : sans elle,
        // chaque machine de build crée sa propre clé de debug et Android
        // refuse d'installer la nouvelle version par-dessus l'ancienne.
        // Elle ne sert jamais pour le Play Store (clé « release » ci-dessous).
        getByName("debug") {
            storeFile = file("test-signing/imtidad-test.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Notification et service de l'adhan (AdhanService).
    implementation("androidx.core:core-ktx:1.17.0")
    // Alerte de mise à jour dans l'app (Play In-App Updates, Google).
    implementation("com.google.android.play:app-update:2.1.0")
    // Demande d'avis dans l'app (Play In-App Review, Google).
    implementation("com.google.android.play:review:2.0.2")
    // Statistiques d'utilisation, avec accord (UsageAnalytics). Même version
    // de Firebase que le plugin firebase_core.
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
    implementation("com.google.firebase:firebase-analytics")
}
