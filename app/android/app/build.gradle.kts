import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 签名配置来自 android/key.properties（不入库，见 android/.gitignore）。
// 密码优先取环境变量，便于 CI 用密钥管理注入，不必把密码落到文件：
//   DISPATCH_STORE_PASSWORD / DISPATCH_KEY_PASSWORD
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}
val storeFileValue = keystoreProperties.getProperty("storeFile")
val hasReleaseKeystore = keystorePropertiesFile.exists() &&
    !storeFileValue.isNullOrBlank() &&
    rootProject.file(storeFileValue).exists()

android {
    namespace = "tech.intematrix.dispatch_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "tech.intematrix.dispatch_app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // 版本号取自 pubspec.yaml 的 version: 1.0.0+1
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = rootProject.file(storeFileValue!!)
                storePassword = System.getenv("DISPATCH_STORE_PASSWORD")
                    ?: keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = System.getenv("DISPATCH_KEY_PASSWORD")
                    ?: keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // 正式包必须用自己的密钥签名：debug 签名的 APK 无法覆盖升级，也不符合交付要求。
            // 缺少密钥时下面 taskGraph 的校验会直接中断构建，不会悄悄产出 debug 签名包。
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

gradle.taskGraph.whenReady {
    val buildingRelease = allTasks.any { it.name.contains("Release") }
    if (buildingRelease && !hasReleaseKeystore) {
        throw GradleException(
            "缺少 release 签名配置：请在 app/android/key.properties 填写 storeFile/storePassword/keyAlias/keyPassword，" +
                "并把 keystore 放到对应路径（参考 key.properties.example）。"
        )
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
