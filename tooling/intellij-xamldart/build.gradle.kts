import org.gradle.jvm.toolchain.JavaLanguageVersion

plugins {
  kotlin("jvm") version "1.9.22"
  id("org.jetbrains.intellij") version "1.17.3"
}

group = "dev.xamldart"
version = "0.1.0"

repositories {
  mavenCentral()
}

dependencies {
  implementation("com.google.code.gson:gson:2.10.1")
}

kotlin {
  jvmToolchain(17)
}

java {
  toolchain {
    languageVersion.set(JavaLanguageVersion.of(17))
  }
}

intellij {
  version.set("2023.3")
  type.set("IC")
  plugins.set(listOf("com.intellij.java"))
  instrumentCode.set(false)
}

tasks {
  patchPluginXml {
    sinceBuild.set("233")
    untilBuild.set("")
  }
  buildSearchableOptions {
    enabled = false
  }
}
