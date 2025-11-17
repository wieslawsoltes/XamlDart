package dev.xamldart.intellij.preview

import com.google.gson.Gson
import com.intellij.ide.ui.LafManagerListener
import com.intellij.openapi.components.Service
import com.intellij.openapi.diagnostic.Logger
import com.intellij.openapi.editor.Document
import com.intellij.openapi.editor.event.DocumentEvent
import com.intellij.openapi.editor.event.DocumentListener
import com.intellij.openapi.fileEditor.FileDocumentManager
import com.intellij.openapi.editor.EditorFactory
import com.intellij.openapi.fileEditor.FileEditorManager
import com.intellij.openapi.fileEditor.FileEditorManagerEvent
import com.intellij.openapi.fileEditor.FileEditorManagerListener
import com.intellij.openapi.project.Project
import com.intellij.openapi.wm.ToolWindow
import com.intellij.util.ui.update.MergingUpdateQueue
import com.intellij.util.ui.update.Update
import javax.swing.JComponent

@Service(Service.Level.PROJECT)
class XamlPreviewManager(private val project: Project) : FileEditorManagerListener, DocumentListener {
    private val logger = Logger.getInstance(XamlPreviewManager::class.java)
    private val gson = Gson()
    private val updateQueue = MergingUpdateQueue(
        "xamlPreviewUpdates",
        200,
        true,
        null,
        project,
        null,
        true,
    )
    private var panel: XamlPreviewPanel? = null
    private var activeDocument: Document? = null
    private var connection: com.intellij.util.messages.MessageBusConnection? = null

    fun attach(toolWindow: ToolWindow) {
        if (panel != null) {
            return
        }
        val previewPanel = XamlPreviewPanel().also { preview ->
            preview.onMessage { handlePanelMessage(it) }
        }
        panel = previewPanel
        val contentComponent: JComponent = previewPanel.component
        val content = toolWindow.contentManager.factory.createContent(contentComponent, "", false)
        content.setDisposer(previewPanel)
        toolWindow.contentManager.addContent(content)
        subscribe()
        sendBootstrap()
        refreshActiveEditor()
    }

    private fun subscribe() {
        connection = project.messageBus.connect().apply {
            subscribe(FileEditorManagerListener.FILE_EDITOR_MANAGER, this@XamlPreviewManager)
            subscribe(LafManagerListener.TOPIC, LafManagerListener {
                panel?.send("preview.update", mapOf("theme" to currentTheme()))
            })
        }
        EditorFactory.getInstance().eventMulticaster.addDocumentListener(this, project)
    }

    private fun handlePanelMessage(message: PreviewHostMessage) {
        when (message.kind) {
            "renderError" -> logger.warn("Preview error: ${message.payload}")
        }
    }

    private fun sendBootstrap() {
        val sources = listOf(
            mapOf(
                "uri" to "embedded://default-registry",
                "contents" to loadBundledRegistry(),
            ),
        )
        val payload = mapOf(
            "registry" to mapOf("sources" to sources),
            "theme" to currentTheme(),
        )
        panel?.send("preview.bootstrap", payload)
    }

    private fun refreshActiveEditor() {
        val editorManager = FileEditorManager.getInstance(project)
        val file = editorManager.selectedEditor?.file ?: return
        val document = FileDocumentManager.getInstance().getDocument(file) ?: return
        activeDocument = document
        queueUpdate(document)
    }

    override fun selectionChanged(event: FileEditorManagerEvent) {
        val file = event.newFile ?: return
        val document = FileDocumentManager.getInstance().getDocument(file) ?: return
        activeDocument = document
        queueUpdate(document)
    }

    override fun documentChanged(event: DocumentEvent) {
        if (event.document == activeDocument) {
            queueUpdate(event.document)
        }
    }

    private fun queueUpdate(document: Document) {
        updateQueue.queue(object : Update(document) {
            override fun run() {
                pushDocumentUpdate(document)
            }
        })
    }

    private fun pushDocumentUpdate(document: Document) {
        val file = FileDocumentManager.getInstance().getFile(document) ?: return
        if (!file.name.endsWith(".xaml")) {
            return
        }
        val payload = mutableMapOf<String, Any?>(
            "document" to mapOf(
                "text" to document.text,
                "path" to file.path,
                "uri" to file.url,
                "displayName" to file.presentableName,
            ),
            "theme" to currentTheme(),
        )
        loadPreviewData(file.path)?.let { payload["viewModel"] = it }
        panel?.send("preview.update", payload)
    }

    private fun loadPreviewData(path: String): Map<String, Any?>? {
        val primary = "$path.preview.json"
        val fallback = path.removeSuffix(".xaml") + ".preview.json"
        for (candidate in listOf(primary, fallback)) {
            val file = java.io.File(candidate)
            if (file.exists()) {
                return runCatching {
                    gson.fromJson(file.readText(), Map::class.java) as Map<String, Any?>
                }.getOrNull()
            }
        }
        return null
    }

    private fun loadBundledRegistry(): String {
        val stream = javaClass.classLoader.getResourceAsStream("assets/default-registry.json")
            ?: return "{}"
        return stream.bufferedReader().use { it.readText() }
    }

    private fun currentTheme(): String {
        return if (com.intellij.util.ui.UIUtil.isUnderDarcula()) "dark" else "light"
    }
}
