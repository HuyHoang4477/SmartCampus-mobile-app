import org.gradle.api.tasks.compile.JavaCompile
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

allprojects {
    repositories {
        google()
        mavenCentral()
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
    plugins.withId("com.android.library") {
        afterEvaluate {
            tasks.withType<JavaCompile>().configureEach {
                if (sourceCompatibility == "1.8" || sourceCompatibility == "8") {
                    sourceCompatibility = JavaVersion.VERSION_11.toString()
                }
                if (targetCompatibility == "1.8" || targetCompatibility == "8") {
                    targetCompatibility = JavaVersion.VERSION_11.toString()
                }
            }
            tasks.withType<KotlinCompile>().configureEach {
                if (compilerOptions.jvmTarget.orNull == JvmTarget.JVM_1_8) {
                    compilerOptions.jvmTarget.set(JvmTarget.JVM_11)
                }
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
