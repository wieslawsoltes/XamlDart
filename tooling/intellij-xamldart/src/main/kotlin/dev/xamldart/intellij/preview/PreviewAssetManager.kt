package dev.xamldart.intellij.preview

import com.intellij.openapi.application.PathManager
import com.intellij.openapi.util.io.FileUtil
import java.io.IOException
import java.net.URI
import java.nio.file.FileSystems
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.Paths
import java.nio.file.StandardCopyOption

object PreviewAssetManager {
    private val lock = Any()
    private var extractedPath: Path? = null

    fun ensureAssets(): Path {
        synchronized(lock) {
            extractedPath?.let { return it }
            val target = Paths.get(PathManager.getSystemPath(), "xamlPreviewHost")
            if (Files.exists(target)) {
                FileUtil.delete(target.toFile())
            }
            Files.createDirectories(target)
            copyResources("preview", target)
            extractedPath = target
            return target
        }
    }

    private fun copyResources(resourceRoot: String, target: Path) {
        val resourceUrl = javaClass.classLoader.getResource(resourceRoot)
            ?: throw IllegalStateException("Missing preview assets: $resourceRoot")
        val uri = resourceUrl.toURI()
        if (uri.scheme == "jar") {
            copyFromJar(uri, resourceRoot, target)
        } else {
            val dir = Paths.get(uri)
            FileUtil.copyDir(dir.toFile(), target.toFile())
        }
    }

    private fun copyFromJar(uri: URI, resourceRoot: String, target: Path) {
        FileSystems.newFileSystem(uri, emptyMap<String, Any>()).use { fs ->
            val root = fs.getPath(resourceRoot)
            Files.walk(root).use { paths ->
                paths.forEach { path ->
                    val relative = root.relativize(path)
                    val destination = target.resolve(relative.toString())
                    if (Files.isDirectory(path)) {
                        Files.createDirectories(destination)
                    } else {
                        Files.createDirectories(destination.parent)
                        Files.copy(path, destination, StandardCopyOption.REPLACE_EXISTING)
                    }
                }
            }
        }
    }
}
