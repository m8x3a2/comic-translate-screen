package io.github.m8x3a2.comic_translate

import android.content.Intent
import android.os.Build
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The program's activity. "Full screen" (Settings → General) hides the status
 * and navigation bars through the window's insets controller: on Android 16
 * and later, with the target API 36, Flutter's SystemChrome immersive mode no
 * longer does. The app stays edge to edge; a swipe from the edge shows the
 * bars (they take their room, the app lays out around them) and the app hides
 * them again a moment later (lib/ui/system_bars.dart).
 */
class MainActivity : FlutterActivity() {
    private var fullScreen = false

    /** The Screen Translator's native half (channel comic_translate/screen). */
    private var screen: ScreenTool? = null

    /** The chat sites' browser window (channel comic_translate/web_chat). */
    private var webChat: WebChatTool? = null

    /** Files picked through the system's document picker. */
    private val files by lazy { DocumentFiles(this) }

    /** Set once the app asked for a mode: until then the bars are Flutter's. */
    private var asked = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val screenChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "comic_translate/screen")
        val tool = ScreenTool(this, screenChannel)
        screen = tool
        screenChannel.setMethodCallHandler { call, result -> tool.handle(call, result) }
        val webChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "comic_translate/web_chat")
        val web = WebChatTool(this, webChannel)
        webChat = web
        webChannel.setMethodCallHandler { call, result -> web.handle(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "comic_translate/files").setMethodCallHandler { call, result ->
            files.handle(call, result)
        }
        // "Delete the program…": the system's uninstall dialog (its own app
        // settings where that does not open).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cts/app").setMethodCallHandler { call, result ->
            when (call.method) {
                "uninstall" -> {
                    val pkg = android.net.Uri.parse("package:$packageName")
                    try {
                        @Suppress("DEPRECATION")
                        startActivity(Intent(Intent.ACTION_DELETE, pkg).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    } catch (e: Exception) {
                        startActivity(
                            Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cts/system_bars").setMethodCallHandler { call, result ->
            when (call.method) {
                "setFullScreen" -> {
                    fullScreen = call.arguments as? Boolean ?: false
                    asked = true
                    applyBars()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("The activity result API needs androidx; this is the platform's own.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == ScreenTool.PROJECTION_REQUEST) screen?.onProjectionResult(resultCode, data)
        files.onResult(requestCode, resultCode, data)
    }

    // Back while the chat site's window is shown in the app goes to it, not to
    // the screen under it.
    override fun dispatchKeyEvent(event: android.view.KeyEvent): Boolean {
        if (webChat?.onBackKey(event) == true) return true
        return super.dispatchKeyEvent(event)
    }

    override fun onPause() {
        webChat?.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        screen?.dispose()
        screen = null
        webChat?.dispose()
        webChat = null
        super.onDestroy()
    }

    override fun onPostResume() {
        super.onPostResume()
        // Flutter sets its own overlays when the activity resumes.
        if (asked) applyBars()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus && fullScreen) applyBars()
    }

    private fun applyBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
            val controller = window.insetsController ?: return
            if (fullScreen) {
                // Swiped in, the bars stay (and take their room) until hidden again.
                controller.systemBarsBehavior = WindowInsetsController.BEHAVIOR_DEFAULT
                controller.hide(WindowInsets.Type.systemBars())
            } else {
                controller.show(WindowInsets.Type.systemBars())
            }
        } else {
            @Suppress("DEPRECATION")
            val layout = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = if (fullScreen) {
                layout or View.SYSTEM_UI_FLAG_IMMERSIVE or
                    View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_FULLSCREEN
            } else {
                layout
            }
        }
    }
}
