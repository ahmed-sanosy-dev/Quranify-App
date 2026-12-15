import java.util.Properties
import java.io.File
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------------------------------------------------------------------
// إعدادات التوقيع (release signing)
// ---------------------------------------------------------------------------
// مفتاح التوقيع لا يعيش داخل الريبو. يقرأه البناء من أحد المصادر التالية:
//
//   1) متغير البيئة TARTEEL_KEY_PROPERTIES = مسار مطلق لملف key.properties
//      موجود خارج الريبو (المسار الموصى به، وهو الملف الموجود في درايف).
//   2) ملف android/key.properties داخل الريبو (مستثنى في .gitignore).
//   3) متغيرات بيئة منفصلة بدون أي ملف:
//        TARTEEL_STORE_FILE      مسار ملف الـkeystore (.keystore / .jks)
//        TARTEEL_STORE_PASSWORD  كلمة سر المخزن
//        TARTEEL_KEY_ALIAS       اسم المفتاح (tarteel)
//        TARTEEL_KEY_PASSWORD    كلمة سر المفتاح (اختياري، الافتراضي = كلمة سر المخزن)
//
// لو لم يوجد أي مفتاح: البناء ينجح لكنه يوقّع بمفتاح debug، ويطبع في اللوج
// سطرًا صريحًا يقول إن الناتج موقَّع بـdebug وغير صالح للنشر. لفرض الفشل في
// CI أو قبل النشر عيّن TARTEEL_REQUIRE_SIGNING=true فيفشل البناء بدل التوقيع debug.
//
// لا تُطبع أي كلمة سر في اللوج في أي حال.
val signingEnv = System.getenv()

val keystoreProperties = Properties()
val keystorePropertiesCandidates = buildList {
    signingEnv["TARTEEL_KEY_PROPERTIES"]?.takeIf { it.isNotBlank() }?.let { add(File(it)) }
    add(rootProject.file("key.properties"))
    add(file("key.properties"))
}
val keystorePropertiesFile: File? = keystorePropertiesCandidates.firstOrNull { it.isFile }
if (keystorePropertiesFile != null) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

fun signingValue(envKey: String, propKey: String): String? =
    signingEnv[envKey]?.takeIf { it.isNotBlank() }
        ?: keystoreProperties.getProperty(propKey)?.takeIf { it.isNotBlank() }

val signingStorePath = signingValue("TARTEEL_STORE_FILE", "storeFile")
val signingStorePassword = signingValue("TARTEEL_STORE_PASSWORD", "storePassword")
val signingKeyAlias = signingValue("TARTEEL_KEY_ALIAS", "keyAlias")
val signingKeyPassword = signingValue("TARTEEL_KEY_PASSWORD", "keyPassword") ?: signingStorePassword

// مسار نسبي داخل key.properties يُفسَّر بالنسبة لمجلد الملف نفسه.
val signingStoreFile: File? = signingStorePath?.let { raw ->
    val candidate = File(raw)
    when {
        candidate.isAbsolute -> candidate
        keystorePropertiesFile != null -> File(keystorePropertiesFile.parentFile, raw)
        else -> file(raw)
    }
}

val hasReleaseKey = signingStoreFile?.isFile == true &&
    !signingStorePassword.isNullOrBlank() &&
    !signingKeyAlias.isNullOrBlank()

val requireSigning = signingEnv["TARTEEL_REQUIRE_SIGNING"]?.equals("true", ignoreCase = true) == true

if (requireSigning && !hasReleaseKey) {
    throw GradleException(
        "TARTEEL_REQUIRE_SIGNING=true لكن مفتاح التوقيع غير متاح: " +
            "عيّن TARTEEL_KEY_PROPERTIES أو TARTEEL_STORE_FILE مع كلمة السر والـalias. " +
            "راجع docs/phase-5-signing.md."
    )
}

android {
    namespace = "com.tarteel.app"
    // flutter_local_notifications (FR-31) يُترجم ضد Android SDK 37، فرفع
    // compileSdk مطلوب لبناء APK. سبب التغيير: ١٠ ديسمبر ٢٠٢٦.
    compileSdk = 37
    ndkVersion = "30.0.14904198"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // مطلوب لحزمة الإشعارات المحلية (FR-31)
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.tarteel.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = signingStoreFile
                storePassword = signingStorePassword
                keyAlias = signingKeyAlias
                keyPassword = signingKeyPassword
            }
        }
    }

    buildTypes {
        getByName("release") {
            // بدون مفتاح: توقيع debug مع تحذير صريح في اللوج، لا فشل صامت.
            // مع TARTEEL_REQUIRE_SIGNING=true يكون الفشل قد حدث أعلى الملف.
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

}

if (hasReleaseKey) {
    logger.lifecycle(
        "[Tarteel] التوقيع: مفتاح release من " +
            (keystorePropertiesFile?.absolutePath ?: "متغيرات البيئة") +
            " (alias=${signingKeyAlias}); لن تُطبع كلمة السر."
    )
} else {
    logger.warn(
        "[Tarteel] ⚠ تنبيه: لا يوجد مفتاح release (لا TARTEEL_KEY_PROPERTIES ولا key.properties). " +
            "هذا البناء موقَّع بمفتاح DEBUG وليس نسخة توزيع، ولا يصلح للنشر على Google Play."
    )
}

dependencies {
    implementation("com.google.android.material:material:1.12.0")
    // إشعار الأذان: MediaSessionCompat + MediaStyle. حزمة audio_service
    // بتستخدمها جوه نفسها لكنها مش بتصدّرها لموديول التطبيق، فلازم نعلنها.
    implementation("androidx.media:media:1.7.0")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // اختبار جدول آية اليوم في الـnative (منطق pure، من غير أندرويد).
    // ملاحظة: مفيش خطوة `gradlew test` في الـCI لحد دلوقتي.
    testImplementation("junit:junit:4.13.2")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
