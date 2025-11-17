package dev.xamldart.intellij.registry

import com.google.gson.Gson
import com.google.gson.JsonArray
import com.google.gson.JsonObject
import com.intellij.openapi.components.Service
import com.intellij.openapi.diagnostic.Logger
import com.intellij.openapi.project.Project
import java.io.InputStreamReader
import java.nio.file.Files
import java.nio.file.Path

@Service(Service.Level.PROJECT)
class WidgetRegistryService(private val project: Project) {
    private val logger = Logger.getInstance(WidgetRegistryService::class.java)
    private val gson = Gson()
    @Volatile
    private var snapshot: WidgetRegistrySnapshot = WidgetRegistrySnapshot.EMPTY
    @Volatile
    private var configuredSpecs: List<String> = emptyList()

    init {
        reload()
    }

    fun current(): WidgetRegistrySnapshot = snapshot

    fun reload(specs: List<String> = configuredSpecs) {
        configuredSpecs = specs
        val registries = mutableListOf<RawRegistry>()
        val resolvedSpecs = specs.filter { it.isNotBlank() }
        if (resolvedSpecs.isEmpty()) {
            loadDefaultRegistry()?.let(registries::add)
        } else {
            for (spec in resolvedSpecs) {
                val path = resolveSpec(spec)
                if (path == null) {
                    logger.warn("Unable to resolve registry path: $spec")
                    continue
                }
                loadRegistryFromPath(path)?.let(registries::add)
            }
            if (registries.isEmpty()) {
                logger.warn("Falling back to bundled registry after failing to load custom specs")
                loadDefaultRegistry()?.let(registries::add)
            }
        }
        snapshot = WidgetRegistrySnapshot.from(registries)
        logger.info("Loaded ${snapshot.widgetCount} widget entries across ${snapshot.namespaces.size} namespaces")
    }

    private fun resolveSpec(spec: String): Path? {
        val trimmed = spec.trim()
        if (trimmed.isEmpty()) {
            return null
        }
        val candidate = Path.of(trimmed)
        if (candidate.isAbsolute && Files.exists(candidate)) {
            return candidate.normalize()
        }
        val base = project.basePath?.let { Path.of(it) } ?: return null
        val resolved = base.resolve(trimmed).normalize()
        return resolved.takeIf { Files.exists(it) }
    }

    private fun loadRegistryFromPath(path: Path): RawRegistry? {
        return try {
            Files.newBufferedReader(path).use { reader ->
                parseRegistry(gson.fromJson(reader, JsonObject::class.java))
            }
        } catch (error: Throwable) {
            logger.warn("Failed to load registry from $path", error)
            null
        }
    }

    private fun loadDefaultRegistry(): RawRegistry? {
        val resource = javaClass.classLoader.getResourceAsStream("assets/default-registry.json")
        if (resource == null) {
            logger.warn("Bundled registry asset missing")
            return null
        }
        return resource.use {
            InputStreamReader(it).use { reader ->
                parseRegistry(gson.fromJson(reader, JsonObject::class.java))
            }
        }
    }

    private fun parseRegistry(root: JsonObject?): RawRegistry? {
        if (root == null) {
            return null
        }
        val namespaces = mutableListOf<RegistryNamespace>()
        val rawNamespaces = root.getAsJsonArray("namespaces") ?: JsonArray()
        rawNamespaces.mapNotNull { it as? JsonObject }.forEach { json ->
            val prefix = json.get("prefix")?.asString ?: ""
            val uri = json.get("uri")?.asString ?: return@forEach
            val importUri = json.get("package")?.asString ?: ""
            namespaces.add(RegistryNamespace(prefix, uri, importUri))
        }
        val defaultNamespace = namespaces.firstOrNull { it.prefix.isEmpty() }?.uri
            ?: root.get("defaultNamespace")?.asString
        val widgetEntries = mutableListOf<WidgetEntry>()
        val rawWidgets = root.getAsJsonArray("widgets") ?: JsonArray()
        rawWidgets.mapNotNull { it as? JsonObject }.forEach { json ->
            val tag = json.get("tag")?.asString ?: return@forEach
            val namespaceId = json.get("namespace")?.asString
            val namespaceUri = resolveWidgetNamespace(namespaceId, namespaces, defaultNamespace)
            val metadata = WidgetEntry(
                namespaceUri = namespaceUri ?: "",
                tag = tag,
                dartClass = json.get("class")?.asString ?: tag,
                importUri = json.get("import")?.asString ?: "",
                constFriendly = json.get("constFriendly")?.asBoolean ?: false,
                canAcceptChildren = json.get("canAcceptChildren")?.asBoolean ?: true,
                properties = buildPropertyMap(json.getAsJsonObject("properties")),
                attachedProperties = buildPropertyMap(json.getAsJsonObject("attachedProperties")),
            )
            widgetEntries.add(metadata)
        }
        if (widgetEntries.isEmpty()) {
            logger.warn("Registry contained zero widget entries")
        }
        return RawRegistry(namespaces, widgetEntries, defaultNamespace)
    }

    private fun buildPropertyMap(source: JsonObject?): Map<String, PropertyMetadata> {
        if (source == null) {
            return emptyMap()
        }
        val map = LinkedHashMap<String, PropertyMetadata>()
        for ((key, value) in source.entrySet()) {
            val obj = value.asJsonObject
            map[key] = PropertyMetadata(
                name = obj.get("name")?.asString ?: key,
                type = obj.get("type")?.asString ?: "dynamic",
                required = obj.get("required")?.asBoolean ?: false,
                isList = obj.get("isList")?.asBoolean ?: false,
                isChildProperty = obj.get("isChildProperty")?.asBoolean ?: false,
                supportsBinding = obj.get("supportsBinding")?.asBoolean ?: true,
                supportsExpression = obj.get("supportsExpression")?.asBoolean ?: true,
            )
        }
        return map
    }
}

data class RegistryNamespace(val prefix: String, val uri: String, val importUri: String)

data class PropertyMetadata(
    val name: String,
    val type: String,
    val required: Boolean,
    val isList: Boolean,
    val isChildProperty: Boolean,
    val supportsBinding: Boolean,
    val supportsExpression: Boolean,
)

data class WidgetEntry(
    val namespaceUri: String,
    val tag: String,
    val dartClass: String,
    val importUri: String,
    val constFriendly: Boolean,
    val canAcceptChildren: Boolean,
    val properties: Map<String, PropertyMetadata>,
    val attachedProperties: Map<String, PropertyMetadata>,
)

data class RawRegistry(
    val namespaces: List<RegistryNamespace>,
    val entries: List<WidgetEntry>,
    val defaultNamespaceUri: String?,
)

class WidgetRegistrySnapshot private constructor(
    val namespaces: Map<String, RegistryNamespace>,
    private val entriesByKey: Map<String, WidgetEntry>,
    val defaultNamespace: String?,
) {
    val widgetCount: Int = entriesByKey.size

    fun lookup(tagName: String, namespaceUri: String? = null): WidgetEntry? {
        val key = keyFor(namespaceUri ?: defaultNamespace, tagName)
        return entriesByKey[key]
    }

    fun list(namespaceUri: String? = defaultNamespace): List<WidgetEntry> {
        val target = namespaceUri ?: defaultNamespace
        return entriesByKey.values.filter { it.namespaceUri == target }
    }

    companion object {
        val EMPTY = WidgetRegistrySnapshot(emptyMap(), emptyMap(), null)

        fun from(registries: List<RawRegistry>): WidgetRegistrySnapshot {
            if (registries.isEmpty()) {
                return EMPTY
            }
            val namespaces = LinkedHashMap<String, RegistryNamespace>()
            val entries = LinkedHashMap<String, WidgetEntry>()
            var defaultNamespace: String? = null
            for (registry in registries) {
                for (namespace in registry.namespaces) {
                    namespaces.putIfAbsent(namespace.uri, namespace)
                    if (defaultNamespace == null && namespace.prefix.isEmpty()) {
                        defaultNamespace = namespace.uri
                    }
                }
                for (entry in registry.entries) {
                    entries[keyFor(entry.namespaceUri, entry.tag)] = entry
                }
                if (defaultNamespace == null && registry.defaultNamespaceUri != null) {
                    defaultNamespace = registry.defaultNamespaceUri
                }
            }
            return WidgetRegistrySnapshot(namespaces, entries, defaultNamespace)
        }

        private fun keyFor(namespaceUri: String?, tag: String): String {
            return "${namespaceUri ?: ""}::$tag"
        }
    }
}

private fun resolveWidgetNamespace(
    namespaceId: String?,
    namespaces: List<RegistryNamespace>,
    fallback: String?,
): String? {
    val trimmed = namespaceId?.trim()
    if (trimmed.isNullOrEmpty()) {
        return fallback
    }
    namespaces.firstOrNull { it.uri == trimmed }?.let { return it.uri }
    namespaces.firstOrNull { it.prefix == trimmed }?.let { return it.uri }
    return trimmed
}
