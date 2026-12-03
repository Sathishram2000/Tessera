import org.jetbrains.compose.desktop.application.dsl.TargetFormat

plugins {
    kotlin("jvm") version "2.2.0"
    kotlin("plugin.serialization") version "2.2.0"
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.0"
    id("org.jetbrains.compose") version "1.8.2"
}

dependencies {
    implementation(compose.desktop.currentOs)
    implementation(compose.material3)
    implementation(compose.materialIconsExtended)
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.8.1")
    implementation("com.google.zxing:core:3.5.3")
    implementation("net.java.dev.jna:jna-platform:5.17.0")
}

// the models, crypto, TOTP, sync and the comic components are shared with the Android app
sourceSets["main"].kotlin.srcDirs("src/main/kotlin", "../shared/core", "../shared/ui")

kotlin { jvmToolchain(17) }

compose.desktop {
    application {
        mainClass = "app.tessera.android.MainKt"
        nativeDistributions {
            targetFormats(TargetFormat.Msi, TargetFormat.Exe)
            packageName = "Tessera"
            packageVersion = "1.0.0"
            description = "Offline vault for notes, cards, passwords and 2FA codes"
            vendor = "Tessera"
            modules("jdk.crypto.ec")
            windows {
                iconFile.set(project.file("icon.ico"))
                menu = true
                shortcut = true
                dirChooser = true
                perUserInstall = true
                upgradeUuid = "6C3F2E5A-8B1D-4C7E-9A2F-3D5B7E9C1A4F"
            }
        }
    }
}

