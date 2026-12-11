import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// التوقيع: لو فيه android/key.properties (محليًا، مش مرفوع) نستخدم مفتاح الإصدار،
// وإلا نرجع لمفتاح الـdebug عشان `flutter build apk --release` يشتغل من غير مفاتيح.
// نفس القيم اللي الـCI كان بيكتبها من الأسرار: storeFile/storePassword/keyAlias/keyPassword.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

android {
    namespace = "com.au7md.thalab_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // مطلوب لـflutter_local_notifications (java.time على أندرويد قديم)
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.au7md.thalab_app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile") ?: "../app/release.jks")
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8/resource shrinking مقفولين عن قصد (زي ما كان الـCI بيعمل)
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // محرك تحرير الفيديو (MediaToolsChannel / VideoEditChannel)
    implementation("androidx.media3:media3-transformer:1.5.1")
    implementation("androidx.media3:media3-effect:1.5.1")
    implementation("androidx.media3:media3-common:1.5.1")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// أصوات الأذان: AdhanSystem.kt بيقرأها من res/raw. الملفات مش في الريبو
// (18 ميجا)، فبتنسخ في src/main/res/raw قبل دمج الموارد (وهي مستثناة في
// .gitignore). الـCI القديم كان بيعمل النسخ ده بـcp قبل البناء.
val copyAdhanSounds by tasks.registering(Copy::class) {
    from(rootProject.file("../assets/audio/adhan")) {
        include("*.mp3")
    }
    into(layout.projectDirectory.dir("src/main/res/raw"))
}

tasks.matching { it.name.contains("Resources") && it.name != "copyAdhanSounds" }.configureEach {
    dependsOn(copyAdhanSounds)
}
