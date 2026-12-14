package com.lastparcel.app

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.IOException

private const val VIEW_TYPE = "last_parcel/godot_map"
private const val ASSET_HOST = "last-parcel-map.invalid"

internal class GodotMapViewFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        GodotMapView(context, messenger, viewId, args as? String ?: "{}")

    companion object {
        const val type = VIEW_TYPE
    }
}

private class GodotMapView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    initialScene: String,
) : PlatformView {
    private val container = FrameLayout(context)
    private val web = WebView(context)
    private val channel = MethodChannel(messenger, "$VIEW_TYPE/$viewId")
    private val main = Handler(Looper.getMainLooper())
    private var scene = initialScene
    private var progress: Double? = null
    private var ready = false
    private var failed = false
    private var connected = false
    private var destroyed = false

    init {
        configureWebView(context)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "attach" -> {
                    connected = true
                    if (failed) channel.invokeMethod("failed", null)
                    else if (ready) channel.invokeMethod("ready", null)
                }
                "scene" -> {
                    scene = call.arguments as? String ?: scene
                    showScene()
                }
                "camera" -> {
                    val command = call.arguments as? String
                    if (command != null && command in cameraCommands) showCamera(command)
                }
                "progress" -> {
                    progress = (call.arguments as? Number)?.toDouble()
                        ?.takeIf { it.isFinite() && it in 0.0..1.0 }
                    showProgress()
                }
                else -> {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
            }
            result.success(null)
        }
        container.addView(
            web,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT),
        )
        web.loadUrl("https://$ASSET_HOST/index.html")
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun configureWebView(context: Context) {
        with(web.settings) {
            javaScriptEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            setSupportMultipleWindows(false)
        }
        web.isHorizontalScrollBarEnabled = false
        web.isVerticalScrollBarEnabled = false
        web.addJavascriptInterface(Bridge(), "LastParcelAndroid")
        web.webViewClient = object : WebViewClient() {
            // The document and every resource are served from this APK. Page navigations are blocked.
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true

            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse {
                val url = request.url
                val name = url.lastPathSegment
                val type = assetTypes[name]
                if (request.method != "GET" || url.scheme != "https" || url.host != ASSET_HOST ||
                    url.port != -1 || url.path != "/$name" || type == null
                ) {
                    return notFound()
                }
                return try {
                    WebResourceResponse(
                        type,
                        if (type.startsWith("text/") || type == "application/javascript") "UTF-8" else null,
                        context.assets.open("godot-map/$name"),
                    )
                } catch (_: IOException) {
                    notFound()
                }
            }

            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame) reportFailure()
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                reportFailure()
                destroyWebView()
                return true
            }
        }
    }

    private inner class Bridge {
        @JavascriptInterface
        fun ready() {
            main.post {
                if (destroyed || failed || ready) return@post
                ready = true
                showScene()
                showProgress()
                if (connected) channel.invokeMethod("ready", null)
            }
        }

        @JavascriptInterface
        fun failed() {
            main.post { reportFailure() }
        }

        @JavascriptInterface
        fun toggle(orderId: String) {
            main.post {
                if (!destroyed && ready && !failed && connected && orderId.length <= 128) {
                    channel.invokeMethod("toggle", orderId)
                }
            }
        }
    }

    private fun showScene() {
        if (ready && !failed && !destroyed) {
            web.evaluateJavascript("window.lastParcel.setScene(${JSONObject.quote(scene)})", null)
        }
    }

    private fun showProgress() {
        if (ready && !failed && !destroyed) {
            web.evaluateJavascript("window.lastParcel.setProgress($progress)", null)
        }
    }

    private fun showCamera(command: String) {
        if (ready && !failed && !destroyed) {
            web.evaluateJavascript("window.lastParcel.setCamera?.(${JSONObject.quote(command)})", null)
        }
    }

    private fun reportFailure() {
        if (failed || destroyed) return
        failed = true
        if (connected) channel.invokeMethod("failed", null)
    }

    override fun getView(): View = container

    override fun dispose() {
        channel.setMethodCallHandler(null)
        destroyWebView()
    }

    private fun destroyWebView() {
        if (destroyed) return
        destroyed = true
        container.removeView(web)
        web.removeJavascriptInterface("LastParcelAndroid")
        web.destroy()
    }

    private fun notFound() = WebResourceResponse(
        "text/plain", "UTF-8", 404, "Not Found", emptyMap(),
        ByteArrayInputStream(byteArrayOf()),
    )

    companion object {
        private val cameraCommands = setOf("in", "out", "left", "right", "reset")
        private val assetTypes = mapOf(
            "index.html" to "text/html",
            "map.css" to "text/css",
            "bridge.js" to "application/javascript",
            "godot.js" to "application/javascript",
            "godot.wasm" to "application/wasm",
            "godot.audio.worklet.js" to "application/javascript",
            "godot.audio.position.worklet.js" to "application/javascript",
            "map.pck" to "application/octet-stream",
        )
    }
}
