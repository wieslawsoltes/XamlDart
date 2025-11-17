package dev.xamldart.intellij.preview

import com.google.gson.Gson
import com.intellij.openapi.Disposable
import com.intellij.openapi.diagnostic.Logger
import com.intellij.ui.jcef.JBCefBrowser
import com.intellij.ui.jcef.JBCefJSQuery
import java.nio.file.Path
import javax.swing.JComponent

data class PreviewHostMessage(
    val kind: String,
    val panelId: String? = null,
    val payload: Map<String, Any?>? = null,
)

class XamlPreviewPanel : Disposable {
    private val logger = Logger.getInstance(XamlPreviewPanel::class.java)
    private val gson = Gson()
    private val browser = JBCefBrowser()
    private val messageHandlers = mutableListOf<(PreviewHostMessage) -> Unit>()
    private val outgoingBridge: JBCefJSQuery = JBCefJSQuery.create(browser)

    init {
        outgoingBridge.addHandler { json ->
            handleIncoming(json)
            null
        }
        val assetsPath = PreviewAssetManager.ensureAssets()
        loadHtml(assetsPath)
    }

    val component: JComponent
        get() = browser.component

    fun onMessage(handler: (PreviewHostMessage) -> Unit) {
        messageHandlers += handler
    }

    fun send(command: String, payload: Map<String, Any?>) {
        val envelope = mapOf(
            "command" to command,
            "panelId" to "intellij",
            "payload" to payload,
        )
        val json = gson.toJson(envelope)
        browser.cefBrowser.executeJavaScript(
            "window.__previewHostReceive($json);",
            browser.cefBrowser.url,
            0,
        )
    }

    private fun handleIncoming(json: String) {
        try {
            val message = gson.fromJson(json, PreviewHostMessage::class.java)
            messageHandlers.forEach { it(message) }
        } catch (error: Throwable) {
            logger.warn("Failed to parse preview message", error)
        }
    }

    private fun loadHtml(assets: Path) {
        val html = buildHtml(assets)
        val baseUri = assets.toUri().toString()
        browser.loadHTML(html, baseUri)
    }

    private fun buildHtml(assets: Path): String {
        val frameSrc = assets.resolve("index.html").toUri().toString()
        val scriptContent = loadScript("/webview/previewPanel.js")
        val postMessage = outgoingBridge.inject("JSON.stringify(message)")
        return """
            <!DOCTYPE html>
            <html lang="en">
            <head>
              <meta charset="UTF-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0">
              <style>
                body, html {
                  margin: 0;
                  padding: 0;
                  height: 100%;
                  background: #1e1e1e;
                  color: #fff;
                  font-family: sans-serif;
                }
                iframe {
                  border: 0;
                  width: 100%;
                  height: 100%;
                }
              </style>
              <script>
                window.previewBootstrap = { panelId: 'intellij' };
                window.__previewHostReceive = function(message) {
                  window.postMessage(message, '*');
                };
                function acquireVsCodeApi() {
                  return {
                    postMessage: function(message) {
                      $postMessage;
                    }
                  };
                }
              </script>
              <script>
                $scriptContent
              </script>
            </head>
            <body>
              <iframe
                id="preview-frame"
                sandbox="allow-scripts allow-same-origin allow-pointer-lock"
                src="$frameSrc">
              </iframe>
            </body>
            </html>
        """.trimIndent()
    }

    private fun loadScript(resourcePath: String): String {
        val stream = javaClass.getResourceAsStream(resourcePath)
            ?: throw IllegalStateException("Missing script: $resourcePath")
        return stream.bufferedReader().use { it.readText() }
    }

    override fun dispose() {
        outgoingBridge.dispose()
        browser.dispose()
    }
}
