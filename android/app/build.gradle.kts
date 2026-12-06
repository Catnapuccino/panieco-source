import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "fr.panieco.panieco"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "30.0.16248370"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "fr.panieco.panieco"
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

    // Clé de signature hors du code : ../../cle-signature/key.properties (jamais dans le dépôt).
    val cleProps = Properties()
    val cleFichier = rootProject.file("../../cle-signature/key.properties")
    if (cleFichier.exists()) cleFichier.inputStream().use { cleProps.load(it) }

    signingConfigs {
        if (cleFichier.exists()) {
            create("release") {
                storeFile = file(cleProps.getProperty("storeFile"))
                storePassword = cleProps.getProperty("storePassword")
                keyAlias = cleProps.getProperty("keyAlias")
                keyPassword = cleProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Signé avec la clé Panieco si elle est présente, sinon clé de debug.
            signingConfig = if (cleFichier.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
    // tache quotidienne en arriere-plan (actualisation des prix, alertes, nouvelle version)
    implementation("androidx.work:work-runtime:2.9.1")
}
