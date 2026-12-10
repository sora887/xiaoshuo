import com.android.build.api.dsl.CommonExtension

allprojects {
    repositories {
        maven { url = uri("https://maven.aliyun.com/repository/google") }
        maven { url = uri("https://maven.aliyun.com/repository/central") }
        maven { url = uri("https://maven.aliyun.com/repository/public") }
        google()
        mavenCentral()
    }
}

// 统一各插件子项目的 compileSdk，避免 file_picker(34) 与 flutter_plugin_android_lifecycle(36) 的元数据冲突。
subprojects {
    afterEvaluate {
        val androidExt = extensions.findByType(CommonExtension::class.java)
        androidExt?.compileSdk = 36
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// webview_flutter_android 的 Kotlin 源码会触发 AGP 9.3 的 lint 崩溃
// （"Unexpected failure during lint analysis"，lint 自身的 bug），直接关掉 lint 任务。
subprojects {
    tasks.configureEach {
        val n = name.lowercase()
        if (n.contains("lintvital") || n.contains("lintanalyze") || n == "lint") {
            enabled = false
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
