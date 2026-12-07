group = "ai.qazsmartvision.qsvface.pro"
version = "1.0.0"

buildscript {
    val kotlinVersion = "2.4.20"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.3.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

// The Face SDK Pro AAR ships inside this plugin as a local Maven repository.
val qsvSdkRepository = file("libs/maven")

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.allprojects {
    repositories {
        maven {
            name = "qsvface_pro"
            url = uri(qsvSdkRepository)
        }
    }
}

plugins {
    id("com.android.library")
}

android {
    namespace = "ai.qazsmartvision.qsvface.pro"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }


    sourceSets {
        getByName("main") { java.srcDirs("src/main/kotlin") }
    }

    defaultConfig {
        minSdk = 24
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("ai.qazsmartvision:qsvface-pro:1.0.0")
    implementation("androidx.exifinterface:exifinterface:1.4.1")
}
