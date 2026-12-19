import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// التوقيع: لو فيه android/key.properties (محليًا، مش مرفوع) نستخدم مفتاح الإصدار.
// غيابه في بناء release يفشل بصوت عالٍ، لا توقيع debug صامت ينتج APK
// لا يحدّث فوق نسخ المستخدمين. الاستثناء الوحيد علم صريح لبوابة
// فحص R8 في CI فقط: -PallowDebugSignedRelease=true أو متغير بيئة
// THALAB_ALLOW_DEBUG_SIGNED_RELEASE=1 (ناتجه لا يُرفع ولا يُنشر أبدًا).
// نفس القيم اللي الـCI بيكتبها من الأسرار: storeFile/storePassword/keyAlias/keyPassword.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val allowDebugSignedRelease =
    providers.gradleProperty("allowDebugSignedRelease").orNull == "true" ||
        System.getenv("THALAB_ALLOW_DEBUG_SIGNED_RELEASE") == "1"
if (!hasReleaseKeystore && !allowDebugSignedRelease) {
    // لا نفشل عند التهيئة وحدها (analyze/test/debug لا تحتاج مفتاحًا):
    // الفشل مربوط بمهام تجميع/حزم release فقط.
    tasks.configureEach {
        if (name.startsWith("assembleRelease") ||
            name.startsWith("bundleRelease") ||
            name.startsWith("packageRelease")
        ) {
            doFirst {
                throw GradleException(
                    "android/key.properties غير موجود: بناء release بلا مفتاح " +
                        "الإصدار ممنوع (لا توقيع debug صامت). ضع key.properties " +
                        "أو مرّر -PallowDebugSignedRelease=true لفحص محلي فقط.",
                )
            }
        }
    }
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
            // R8 + تقليص الموارد. القواعد في proguard-rules.pro،
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // موجّه بصمة مربوط بفك مفتاح الجيب (CryptoObject) في
    // VaultKeystoreChannel؛ صريح بدل الاعتماد على نسخة local_auth العابرة.
    implementation("androidx.biometric:biometric:1.1.0")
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
