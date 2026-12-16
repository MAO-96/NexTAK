import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.nextak.nextak"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.nextak.nextak"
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

    // 正式發佈簽章（ADR-024，docs/SETUP.md §4.6）：金鑰只在 CI 由 GitHub Secrets 提供，不進倉庫。
    // NEXTAK_KEYSTORE_BASE64：PKCS12 keystore 的 Base64；NEXTAK_KEYSTORE_PASSWORD：keystore 與金鑰共用的密碼；
    // 金鑰別名固定為 nextak。沒有設定時 release 改用 debug 金鑰（只能自己測試，不能發佈，也收不到 App 內更新）。
    val releaseKeystore = System.getenv("NEXTAK_KEYSTORE_BASE64")?.trim()?.takeIf { it.isNotEmpty() }
    val releasePassword = System.getenv("NEXTAK_KEYSTORE_PASSWORD")
    signingConfigs {
        if (releaseKeystore != null && releasePassword != null) {
            create("release") {
                val file = layout.buildDirectory.file("nextak-release.p12").get().asFile
                file.parentFile.mkdirs()
                file.writeBytes(Base64.getMimeDecoder().decode(releaseKeystore))
                storeFile = file
                storeType = "PKCS12"
                storePassword = releasePassword
                keyAlias = "nextak"
                keyPassword = releasePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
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
