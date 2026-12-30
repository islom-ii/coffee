import java.util.Properties
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") apply false
    id("com.google.firebase.crashlytics") apply false
}

// The offline app has no Firebase project or Google Services file.
val localBuild = gradle.startParameter.taskNames.any { it.contains("Local", ignoreCase = true) }
if (!localBuild) {
    apply(plugin = "com.google.gms.google-services")
    apply(plugin = "com.google.firebase.crashlytics")
}
val localKeys = rootProject.file("local-signing.properties")
val localSigning = Properties()
if (localKeys.exists()) localKeys.inputStream().use { localSigning.load(it) }

val signing = Properties()
val keys = rootProject.file("key.properties")
if (keys.exists()) keys.inputStream().use { signing.load(it) }
val ids = Properties()
val appIds = rootProject.file("app-ids.properties")
if (appIds.exists()) appIds.inputStream().use { ids.load(it) }
android {
    buildFeatures { resValues = true }
    namespace = "com.example.flutter_application_1"
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.flutter_application_1"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "environment"
    productFlavors {
        create("local") {
            dimension = "environment"
            applicationId = "kg.foodpoint.app.local"
            resValue("string", "app_name", "FoodPoint")
            minSdk = maxOf(26, flutter.minSdkVersion)
        }
        create("dev") {
            dimension = "environment"
            applicationId = ids.getProperty("dev", "kg.foodpoint.app.dev")
            resValue("string", "app_name", "FoodPoint Dev")
        }
        create("prod") {
            dimension = "environment"
            applicationId = ids.getProperty("prod", "kg.foodpoint.app")
            resValue("string", "app_name", "FoodPoint")
        }
    }
    signingConfigs {
        if (localKeys.exists()) create("offline") {
            keyAlias = localSigning.getProperty("keyAlias")
            keyPassword = localSigning.getProperty("keyPassword")
            storeFile = rootProject.file(localSigning.getProperty("storeFile"))
            storePassword = localSigning.getProperty("storePassword")
        }
        if (keys.exists()) create("production") {
            keyAlias = signing.getProperty("keyAlias")
            keyPassword = signing.getProperty("keyPassword")
            storeFile = rootProject.file(signing.getProperty("storeFile"))
            storePassword = signing.getProperty("storePassword")
        }
    }
    buildTypes {
        release {
            if (localBuild && localKeys.exists()) {
                signingConfig = signingConfigs.getByName("offline")
            } else if (!localBuild && keys.exists()) {
                signingConfig = signingConfigs.getByName("production")
            }
        }
    }
}
dependencies { coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5") }

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
