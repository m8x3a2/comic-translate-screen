package io.github.m8x3a2.comic_translate

import android.content.Intent
import android.os.Build
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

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

    /** Channel cts/system_bars: the app is told when the bars come and go. */
    private var barsChannel: MethodChannel? = null
    private var barsShown: Boolean? = null

    /** The Screen Translator's native half (channel comic_translate/screen). */
    private var screen: ScreenTool? = null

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
        // Copying large sheets to the clipboard cache must not block drawing.
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(
            messenger, "cts/picture_clipboard", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            if (call.method == "copyPictures") {
                try {
                    SharedFiles.copyPictures(this, call.arguments<List<String>>() ?: emptyList())
                    result.success(true)
                } catch (e: Exception) {
                    result.error("copyPictures", e.toString(), null)
                }
            } else {
                result.notImplemented()
            }
        }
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
                // "Send to the chat": the share sheet with files and a message.
                "share" -> {
                    try {
                        @Suppress("UNCHECKED_CAST")
                        val paths = (call.argument<List<String>>("paths") ?: emptyList())
                        SharedFiles.share(this, paths, call.argument<String>("text"), call.argument<String>("title"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("share", e.toString(), null)
                    }
                }
                // Models in a folder of the shared storage (the owner, 2026-12-08:
                // "a plain folder I can see in the file manager"): reading and
                // writing there takes "All files access" (Android 11+).
                "allFilesAccess" -> result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.R ||
                        android.os.Environment.isExternalStorageManager()
                )
                "askAllFilesAccess" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        val pkg = android.net.Uri.parse("package:$packageName")
                        try {
                            startActivity(Intent(android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, pkg))
                        } catch (e: Exception) {
                            startActivity(Intent(android.provider.Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                        }
                    }
                    result.success(null)
                }
                "sharedStorage" -> {
                    @Suppress("DEPRECATION")
                    result.success(android.os.Environment.getExternalStorageDirectory().absolutePath)
                }
                // Settings → Storage: the room left on the disk of a folder.
                "freeSpace" -> {
                    try {
                        val path = call.argument<String>("path") ?: filesDir.path
                        result.success(android.os.StatFs(path).availableBytes)
                    } catch (e: Exception) {
                        result.success(null)
                    }
                }
                // The data folder moved (Settings → About): the program starts
                // again from the new one. A fresh task of the launcher's
                // activity, then this process ends.
                "restart" -> {
                    val launch = packageManager.getLaunchIntentForPackage(packageName)
                    val component = launch?.component
                    if (component == null) {
                        result.error("restart", "no launch activity", null)
                    } else {
                        result.success(null)
                        startActivity(Intent.makeRestartActivityTask(component))
                        Runtime.getRuntime().exit(0)
                    }
                }
                else -> result.notImplemented()
            }
        }
        val bars = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cts/system_bars")
        barsChannel = bars
        // Full screen as in games: the window goes under the camera's cutout
        // too (otherwise Android leaves a black strip there).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        // Whether the status or the navigation bar is on the screen: the app
        // keeps its buttons out from under them only then.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.decorView.setOnApplyWindowInsetsListener { v, insets ->
                val shown = insets.isVisible(WindowInsets.Type.statusBars()) ||
                    insets.isVisible(WindowInsets.Type.navigationBars())
                if (shown != barsShown) {
                    barsShown = shown
                    barsChannel?.invokeMethod("bars", shown)
                }
                v.onApplyWindowInsets(insets)
            }
        }
        bars.setMethodCallHandler { call, result ->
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

    override fun onDestroy() {
        screen?.dispose()
        screen = null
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
