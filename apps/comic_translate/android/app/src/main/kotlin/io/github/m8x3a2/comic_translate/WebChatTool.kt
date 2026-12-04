package io.github.m8x3a2.comic_translate

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.webkit.CookieManager
import android.webkit.GeolocationPermissions
import android.webkit.PermissionRequest
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebStorage
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import androidx.webkit.Profile
import androidx.webkit.ProfileStore
import androidx.webkit.ScriptHandler
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The chat sites' browser window on Android (channel comic_translate/web_chat,
 * lib/web_chat/android_browser.dart): one WebView (Android System WebView) per
 * profile, each with its own cookies and sign-ins where the WebView can keep
 * profiles apart (androidx.webkit MULTI_PROFILE). The page agent goes into
 * every document before the site's own scripts (DOCUMENT_START_SCRIPT).
 *
 * Shown, the window covers the screen with a bar of its own (back, load
 * again, hide, close); hidden, the page keeps working in a window of one
 * see-through pixel that takes no touches, laid out at the screen's size (the
 * site sees a whole page and keeps drawing). Over other apps (the Screen
 * Translator over a game) when the app may draw over them, else in the app.
 */
class WebChatTool(private val activity: Activity, private val channel: MethodChannel) {
    private val main = Handler(Looper.getMainLooper())
    private val wm = activity.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val pages = HashMap<String, Page>()

    private enum class Host { OVERLAY, ACTIVITY }

    private inner class Page(val profile: String, val view: WebView, val script: ScriptHandler?) {
        val root = Root(this)
        val bar = LinearLayout(activity)
        val title = TextView(activity)
        val frame = FrameLayout(activity)
        var host: Host? = null
        var shown = false
        var loading = false
        var loadError: String? = null
        var back: Any? = null
        var params: WindowManager.LayoutParams? = null
    }

    /** The window's root: Back goes back in the page, else hides it. */
    @SuppressLint("ViewConstructor")
    private inner class Root(val page: Page) : LinearLayout(activity) {
        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (event.keyCode == KeyEvent.KEYCODE_BACK && page.shown) {
                if (event.action == KeyEvent.ACTION_UP) goBackOrHide(page)
                return true
            }
            return super.dispatchKeyEvent(event)
        }
    }

    private var labels: Map<String, String> = emptyMap()

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "available" -> result.success(available())
                "open" -> open(call, result)
                "evaluate" -> evaluate(call, result)
                "load" -> {
                    val page = page(call) ?: return closed(result)
                    page.loadError = null
                    page.view.loadUrl(call.argument<String>("url") ?: "about:blank")
                    result.success(null)
                }
                "show" -> {
                    val page = page(call) ?: return closed(result)
                    show(page, true)
                    result.success(null)
                }
                "hide" -> {
                    page(call)?.let { show(it, false) }
                    result.success(null)
                }
                "url" -> result.success(page(call)?.view?.url)
                "state" -> {
                    val page = page(call)
                    result.success(
                        if (page == null) null else mapOf(
                            "url" to page.view.url,
                            "loading" to page.loading,
                            "progress" to page.view.progress,
                            "loadError" to page.loadError,
                            "shown" to page.shown,
                            "host" to page.host?.name?.lowercase(),
                        )
                    )
                }
                "clearLoadError" -> {
                    page(call)?.loadError = null
                    result.success(null)
                }
                "close" -> {
                    close(call.argument<String>("profile") ?: "", tell = false)
                    result.success(null)
                }
                "reset" -> reset(call.argument<String>("profile") ?: "", result)
                // The sign-in of a site: its cookies read and put back by the
                // browser itself (protected ones too, which a page cannot set).
                "getCookies" -> {
                    val manager = cookiesOf(call.argument<String>("profile") ?: "") ?: return result.error("shared", "one profile for all windows", null)
                    val urls = call.argument<List<String>>("urls") ?: emptyList()
                    result.success(urls.associateWith { manager.getCookie(it) ?: "" })
                }
                "setCookies" -> {
                    val manager = cookiesOf(call.argument<String>("profile") ?: "") ?: return result.error("shared", "one profile for all windows", null)
                    val cookies = call.argument<List<Map<String, String>>>("cookies") ?: emptyList()
                    var left = cookies.size
                    var taken = 0
                    if (left == 0) return result.success(0)
                    for (c in cookies) {
                        manager.setCookie(c["url"] ?: "", c["line"] ?: "") { ok ->
                            if (ok) taken++
                            left--
                            if (left == 0) {
                                manager.flush()
                                result.success(taken)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("failed", e.message ?: e.javaClass.simpleName, null)
        }
    }

    private fun page(call: MethodCall): Page? = pages[call.argument<String>("profile") ?: ""]

    private fun closed(result: MethodChannel.Result) = result.error("closed", "The browser window was closed.", null)

    private fun available(): Map<String, Any?> = mapOf(
        "docStart" to WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT),
        "profiles" to WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE),
        "webview" to try {
            WebViewCompat.getCurrentWebViewPackage(activity)?.let { "${it.packageName} ${it.versionName}" }
        } catch (e: Exception) {
            null
        },
        "overlay" to (Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(activity)),
    )

    /** The profile's name in the WebView: "main" is the default profile. */
    private fun profileName(profile: String) = if (profile == "main") Profile.DEFAULT_PROFILE_NAME else "cts_$profile"

    @SuppressLint("SetJavaScriptEnabled")
    private fun open(call: MethodCall, result: MethodChannel.Result) {
        val profile = call.argument<String>("profile") ?: return result.error("args", "no profile", null)
        call.argument<Map<String, String>>("labels")?.let { labels = it }
        val hidden = call.argument<Boolean>("hidden") ?: false
        pages[profile]?.let {
            show(it, !hidden)
            return result.success(false)
        }
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            return result.error("unsupported", "This Android System WebView cannot run the page agent.", null)
        }
        // Without profiles of their own "Clean" would show what "Mine" signed in to.
        if (profile != "main" && !WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
            return result.error("shared", "This Android System WebView keeps one profile for all windows.", null)
        }
        val agent = call.argument<String>("agent") ?: return result.error("args", "no agent", null)
        val view = WebView(activity)
        // Before anything else of the WebView: the profile's own cookies.
        if (WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
            val name = profileName(profile)
            ProfileStore.getInstance().getOrCreateProfile(name)
            WebViewCompat.setProfile(view, name)
        }
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            setSupportMultipleWindows(false)
            javaScriptCanOpenWindowsAutomatically = false
            useWideViewPort = true
            loadWithOverviewMode = true
            setGeolocationEnabled(false)
            mediaPlaybackRequiresUserGesture = true
            // As the Chrome of the phone: sites that turn WebViews away
            // ("; wv") give their usual page.
            userAgentString = userAgentString.replace("; wv", "")
        }
        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(view, true)
        // In every document, before the site's scripts (the agent as Dart
        // sends it keeps to the page itself, not its frames).
        val script = WebViewCompat.addDocumentStartJavaScript(view, agent, setOf("*"))
        val page = Page(profile, view, script)
        view.webViewClient = Client(page)
        view.webChromeClient = Chrome()
        build(page, call.argument<String>("title") ?: "")
        pages[profile] = page
        show(page, !hidden)
        result.success(true)
    }

    private inner class Client(val page: Page) : WebViewClient() {
        override fun onPageStarted(view: WebView, url: String?, favicon: android.graphics.Bitmap?) {
            page.loading = true
        }

        override fun onPageFinished(view: WebView, url: String?) {
            page.loading = false
        }

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (!request.isForMainFrame) return
            val detail = if (Build.VERSION.SDK_INT >= 23) "${error.description} (${error.errorCode})" else "error"
            page.loadError = detail
            channel.invokeMethod("loadError", mapOf("profile" to page.profile, "detail" to detail))
        }

        // Only web pages here: no other app opens from a site's link.
        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
            val scheme = request.url.scheme ?: return true
            return scheme != "https" && scheme != "http"
        }

        // The page's process ended (memory, a crash): the window goes, the
        // app stays.
        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            main.post { close(page.profile, tell = true) }
            return true
        }
    }

    private class Chrome : WebChromeClient() {
        override fun onPermissionRequest(request: PermissionRequest) = request.deny()
        override fun onGeolocationPermissionsShowPrompt(origin: String?, callback: GeolocationPermissions.Callback) =
            callback.invoke(origin, false, false)
    }

    private fun dp(v: Int) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), activity.resources.displayMetrics).toInt()

    private fun build(page: Page, title: String) {
        val root = page.root
        root.orientation = LinearLayout.VERTICAL
        // In the app the window lies under the status bar, the cutout and the
        // navigation bar (and the keyboard): kept clear of them. Over other
        // apps the window itself is placed clear of them (overlayParams).
        root.setOnApplyWindowInsetsListener { v, insets ->
            if (page.host == Host.ACTIVITY && page.shown) {
                if (Build.VERSION.SDK_INT >= 30) {
                    val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
                    val ime = insets.getInsets(WindowInsets.Type.ime())
                    v.setPadding(bars.left, bars.top, bars.right, maxOf(bars.bottom, ime.bottom))
                } else {
                    @Suppress("DEPRECATION")
                    v.setPadding(insets.systemWindowInsetLeft, insets.systemWindowInsetTop, insets.systemWindowInsetRight, insets.systemWindowInsetBottom)
                }
            } else {
                v.setPadding(0, 0, 0, 0)
            }
            insets
        }
        root.setBackgroundColor(Color.WHITE)
        page.bar.apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.rgb(0x20, 0x21, 0x24))
            setPadding(dp(4), 0, dp(4), 0)
        }
        page.title.apply {
            text = title
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
            setPadding(dp(8), 0, dp(8), 0)
        }
        fun button(label: String, name: String, action: () -> Unit) = TextView(activity).apply {
            text = label
            contentDescription = name
            if (Build.VERSION.SDK_INT >= 26) tooltipText = name
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            minWidth = dp(48)
            setPadding(dp(10), 0, dp(10), 0)
            isClickable = true
            isFocusable = false
            val ripple = TypedValue()
            activity.theme.resolveAttribute(android.R.attr.selectableItemBackground, ripple, true)
            if (ripple.resourceId != 0) setBackgroundResource(ripple.resourceId)
            setOnClickListener { action() }
        }
        page.bar.addView(button("←", labels["back"] ?: "Back") { goBack(page) }, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.MATCH_PARENT))
        page.bar.addView(page.title, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        page.bar.addView(button("↻", labels["reload"] ?: "Reload") { page.loadError = null; page.view.reload() }, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.MATCH_PARENT))
        page.bar.addView(button(labels["hide"] ?: "Hide", labels["hide"] ?: "Hide") { show(page, false) }, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.MATCH_PARENT))
        page.bar.addView(button("✕", labels["close"] ?: "Close") { close(page.profile, tell = true) }, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.MATCH_PARENT))
        root.addView(page.bar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(48)))
        page.frame.addView(page.view, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        root.addView(page.frame, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
    }

    private fun goBack(page: Page) {
        if (page.view.canGoBack()) page.view.goBack()
    }

    private fun goBackOrHide(page: Page) {
        if (page.view.canGoBack()) page.view.goBack() else show(page, false)
    }

    private fun mayOverlay() = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(activity)

    /** Shows [page]'s window in front ([on]) or hides it, the page kept working. */
    private fun show(page: Page, on: Boolean) {
        val want = if (mayOverlay()) Host.OVERLAY else Host.ACTIVITY
        // Hidden already (each question hides it first): nothing to change.
        if (!on && !page.shown && page.host == want) return
        // Hidden: the page keeps the size it had (else the screen's), drawn
        // into one see-through pixel.
        val size = hiddenSize(page)
        // Shown over other apps again: added anew, on top of the windows
        // (translations, the ball) added since.
        val raise = on && !page.shown && want == Host.OVERLAY
        if (page.host != null && (page.host != want || raise)) detach(page)
        page.shown = on
        page.bar.visibility = if (on) View.VISIBLE else View.GONE
        page.view.layoutParams = if (on) {
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        } else {
            FrameLayout.LayoutParams(size.first, size.second)
        }
        when (want) {
            Host.OVERLAY -> {
                val p = overlayParams(on)
                if (page.host == null) wm.addView(page.root, p) else wm.updateViewLayout(page.root, p)
                page.params = p
            }
            Host.ACTIVITY -> {
                val lp = if (on) {
                    FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
                } else {
                    FrameLayout.LayoutParams(1, 1)
                }
                if (page.host == null) activity.addContentView(page.root, lp) else page.root.layoutParams = lp
                // Next to invisible, still drawn (a page not drawn stops its animations).
                page.root.alpha = if (on) 1f else 0.01f
                page.root.isClickable = on
            }
        }
        page.host = want
        page.root.requestApplyInsets()
        if (on) {
            page.root.bringToFront()
            page.view.requestFocus()
            watchBack(page, true)
        } else {
            watchBack(page, false)
            flush()
        }
    }

    private fun hiddenSize(page: Page): Pair<Int, Int> {
        val w = page.frame.width
        val h = page.frame.height
        if (page.shown && w > 1 && h > 1) return w to h
        val m = activity.resources.displayMetrics
        return m.widthPixels to (m.heightPixels - dp(48)).coerceAtLeast(1)
    }

    private fun overlayParams(on: Boolean): WindowManager.LayoutParams {
        val type = if (Build.VERSION.SDK_INT >= 26) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        var flags = WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
        if (!on) {
            flags = flags or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
        }
        val size = if (on) ViewGroup.LayoutParams.MATCH_PARENT else 1
        val p = WindowManager.LayoutParams(size, size, type, flags, PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.TOP or Gravity.START
        if (on) {
            @Suppress("DEPRECATION")
            p.softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
            // Below the status bar, above the navigation bar and the keyboard.
            if (Build.VERSION.SDK_INT >= 30) {
                p.fitInsetsTypes = WindowInsets.Type.systemBars() or WindowInsets.Type.ime()
            }
        } else {
            p.alpha = 0f
        }
        return p
    }

    /**
     * Back (Android 13+, the system's back gesture) goes back in the shown
     * page, else hides it: over other apps through the window's own
     * dispatcher, in the app ahead of the app's own Back (which would close
     * the settings under the window).
     */
    private fun watchBack(page: Page, on: Boolean) {
        if (Build.VERSION.SDK_INT < 33) return
        (page.back as? Pair<*, *>)?.let { (dispatcher, callback) ->
            (dispatcher as OnBackInvokedDispatcher).unregisterOnBackInvokedCallback(callback as OnBackInvokedCallback)
        }
        page.back = null
        if (!on) return
        val dispatcher = when (page.host) {
            Host.OVERLAY -> page.root.findOnBackInvokedDispatcher()
            Host.ACTIVITY -> activity.onBackInvokedDispatcher
            null -> null
        } ?: return
        val callback = OnBackInvokedCallback { goBackOrHide(page) }
        dispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_OVERLAY, callback)
        page.back = dispatcher to callback
    }

    /**
     * Back as a key (before Android 13, or the app not on the system's back
     * gesture), from the activity: true when a shown window in the app took it.
     */
    fun onBackKey(event: KeyEvent): Boolean {
        if (event.keyCode != KeyEvent.KEYCODE_BACK) return false
        val page = pages.values.firstOrNull { it.shown && it.host == Host.ACTIVITY } ?: return false
        if (event.action == KeyEvent.ACTION_UP) goBackOrHide(page)
        return true
    }

    private fun detach(page: Page) {
        watchBack(page, false)
        try {
            when (page.host) {
                Host.OVERLAY -> wm.removeViewImmediate(page.root)
                Host.ACTIVITY -> (page.root.parent as? ViewGroup)?.removeView(page.root)
                null -> {}
            }
        } catch (e: Exception) {
            // Already gone with its window.
        }
        page.host = null
    }

    /** [script] in [profile]'s page; its result as JSON ("null" for none). */
    private fun evaluate(call: MethodCall, result: MethodChannel.Result) {
        val page = page(call) ?: return closed(result)
        val script = call.argument<String>("script") ?: return result.error("args", "no script", null)
        var answered = false
        val timeout = Runnable {
            if (answered) return@Runnable
            answered = true
            result.error("busy", "The page did not answer in time.", null)
        }
        main.postDelayed(timeout, EVALUATE_TIMEOUT_MS)
        page.view.evaluateJavascript(script) { json ->
            if (answered) return@evaluateJavascript
            answered = true
            main.removeCallbacks(timeout)
            if (pages[page.profile] !== page) result.error("closed", "The browser window was closed.", null) else result.success(json)
        }
    }

    private fun close(profile: String, tell: Boolean) {
        val page = pages.remove(profile) ?: return
        detach(page)
        try {
            page.script?.remove()
        } catch (e: Exception) {
            // The WebView may be gone already.
        }
        page.view.stopLoading()
        page.view.destroy()
        flush()
        if (tell) channel.invokeMethod("closed", mapOf("profile" to profile))
    }

    /** Closes [profile]'s window and deletes its cookies, storage and history. */
    private fun reset(profile: String, result: MethodChannel.Result) {
        close(profile, tell = true)
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
            return result.error("shared", "This Android System WebView keeps one profile for all windows.", null)
        }
        val name = profileName(profile)
        fun attempt(left: Int) {
            try {
                ProfileStore.getInstance().deleteProfile(name)
                result.success(true)
            } catch (e: IllegalStateException) {
                // Still in use a moment after its WebView went.
                if (left > 0) {
                    main.postDelayed({ attempt(left - 1) }, 300)
                } else {
                    // At least everything in it goes.
                    try {
                        val p = ProfileStore.getInstance().getProfile(name)
                        p?.cookieManager?.removeAllCookies(null)
                        p?.webStorage?.deleteAllData()
                        result.success(true)
                    } catch (e2: Exception) {
                        result.error("failed", e2.message ?: "the profile is in use", null)
                    }
                }
            } catch (e: Exception) {
                result.error("failed", e.message ?: e.javaClass.simpleName, null)
            }
        }
        if (name == Profile.DEFAULT_PROFILE_NAME) {
            // The default profile cannot be deleted: everything in it goes.
            CookieManager.getInstance().removeAllCookies(null)
            WebStorage.getInstance().deleteAllData()
            return result.success(true)
        }
        attempt(10)
    }

    /** The cookie store of [profile] (null: "Clean" on a WebView with one profile for both). */
    private fun cookiesOf(profile: String): CookieManager? {
        if (WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
            return ProfileStore.getInstance().getOrCreateProfile(profileName(profile)).cookieManager
        }
        return if (profile == "main") CookieManager.getInstance() else null
    }

    /** The activity stops: sign-ins are written down. */
    fun onPause() {
        if (pages.isNotEmpty()) flush()
    }

    /** The cookies of every profile written to disk (sign-ins kept). */
    private fun flush() {
        try {
            if (WebViewFeature.isFeatureSupported(WebViewFeature.MULTI_PROFILE)) {
                val store = ProfileStore.getInstance()
                for (name in store.allProfileNames) store.getProfile(name)?.cookieManager?.flush()
            } else {
                CookieManager.getInstance().flush()
            }
        } catch (e: Exception) {
            // Written later by the WebView itself.
        }
    }

    fun dispose() {
        for (profile in pages.keys.toList()) close(profile, tell = false)
    }

    companion object {
        private const val EVALUATE_TIMEOUT_MS = 20_000L
    }
}
