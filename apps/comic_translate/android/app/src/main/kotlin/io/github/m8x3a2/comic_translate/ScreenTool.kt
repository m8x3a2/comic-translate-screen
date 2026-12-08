package io.github.m8x3a2.comic_translate

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.PointF
import android.graphics.Rect
import android.graphics.RectF
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import java.util.concurrent.Executors
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * The native half of the Screen Translator on Android, channel
 * `comic_translate/screen` (the same calls as `windows/runner/screen_tool.cpp`;
 * see `lib/screen/screen_native.dart`). Dart draws everything (the ball, the
 * menu, the frames' buttons, the translations) as pictures; here they become
 * windows over other apps (TYPE_APPLICATION_OVERLAY), touches on them come
 * back as the mouse events Dart knows, and pictures of the screen come from
 * [ScreenCaptureService]. Coordinates are physical pixels of the screen.
 *
 * What a phone does not have: global hot keys (none are registered), the
 * right button and hovering (a held press shows the original, as on the
 * ball), keeping our windows out of screen pictures (they are hidden while
 * the screen is pictured: Dart is told so by [showOverlay]'s answer).
 */
class ScreenTool(private val activity: Activity, private val channel: MethodChannel) {
    companion object {
        const val PROJECTION_REQUEST = 7302
        private const val OVERLAY_TYPE_OLD = 2002 // TYPE_PHONE, before Android 8.

        /**
         * The ball, its menu and the bar over the chooser (ballOverlayId and
         * the two after it, lib/screen/overlay_painter.dart and
         * screen_controller.dart): kept above the translations, which are
         * added later and would cover them.
         */
        private val ON_TOP = setOf(3000000, 3000001, 3000002)

        /** The whole screen's touches (catcherOverlayId, lib/screen/overlay_painter.dart). */
        private const val CATCHER = 3000010

        /** A chooser nobody touches goes by itself (a way out, whatever happens). */
        private const val CHOOSER_IDLE_MS = 90_000L
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val wm = activity.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private val overlays = LinkedHashMap<Int, Overlay>()
    private var visible = true
    private var outsideId = -1
    private var chooser: ChooserView? = null
    private var pendingActive: MethodChannel.Result? = null

    /** The screen's size when last told to Dart: turned, it is told again. */
    private var lastBounds: Rect? = null
    // The application's: its configuration follows the screen in the
    // background too (the activity's stays as it was when it stopped).
    private val displays =
        activity.applicationContext.getSystemService(Context.DISPLAY_SERVICE) as android.hardware.display.DisplayManager
    private val displayListener = object : android.hardware.display.DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) {}
        override fun onDisplayRemoved(displayId: Int) {}
        override fun onDisplayChanged(displayId: Int) {
            if (displayId != android.view.Display.DEFAULT_DISPLAY) return
            val now = screenBounds()
            val before = lastBounds
            lastBounds = now
            // hotKey 12: screenChangedKey (lib/screen/screen_controller.dart).
            if (before != null && before != now) channel.invokeMethod("hotKey", 12)
        }
    }

    // Declared before init: init reads the screen's size through it (a
    // property declared later is not made yet when init runs).
    /** A window context for overlays (Android 11+): it follows the display, not the activity. */
    // createWindowContext(display, …) is Android 12+; any failure: none (the
    // display's own size is used then).
    private val overlayWm: WindowManager? by lazy {
        if (Build.VERSION.SDK_INT >= 31) {
            try {
                val display = displays.getDisplay(android.view.Display.DEFAULT_DISPLAY)
                activity.applicationContext
                    .createWindowContext(display, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, null)
                    .getSystemService(WindowManager::class.java)
            } catch (e: Exception) {
                null
            }
        } else {
            null
        }
    }

    init {
        lastBounds = screenBounds()
        displays.registerDisplayListener(displayListener, main)
    }

    /** When our windows last changed (System.nanoTime): a picture must be newer. */
    @Volatile
    private var changedAt = 0L

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "permissions" -> result.success(permissions())
                "openOverlaySettings" -> {
                    activity.startActivity(
                        Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + activity.packageName)),
                    )
                    result.success(null)
                }
                "requestNotifications" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7303)
                    }
                    result.success(null)
                }
                "notificationTexts" -> {
                    @Suppress("UNCHECKED_CAST")
                    ScreenCaptureService.texts = (call.arguments as? Map<String, String>) ?: emptyMap()
                    result.success(null)
                }
                "monitor" -> result.success(monitor())
                "capture" -> capture(call, result)
                "active" -> active(call.arguments as Boolean, result)
                "program" -> {
                    val show = (call.arguments as Map<*, *>)["show"] == true
                    if (show) {
                        activity.startActivity(
                            Intent(activity, activity.javaClass).addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT),
                        )
                    } else {
                        activity.moveTaskToBack(true)
                    }
                    result.success(null)
                }
                "overlay" -> result.success(showOverlay(call))
                "overlayScroll" -> {
                    // A taller picture shown from another row (the menu scrolled).
                    val o = overlays[call.argument<Number>("id")!!.toInt()]
                    if (o != null) {
                        o.top = call.argument<Number>("top")!!.toInt().coerceIn(0, max(0, o.fullH - o.rect.height()))
                        o.view.invalidate()
                    }
                    result.success(o != null)
                }
                "overlayShown" -> {
                    val id = (call.argument<Number>("id"))!!.toInt()
                    overlays[id]?.let {
                        it.shown = call.argument<Boolean>("visible") == true
                        applyVisibility(it)
                    }
                    result.success(null)
                }
                "dragOverlay" -> dragOverlay(call, result)
                "outside" -> {
                    outsideId = (call.argument<Number>("id"))?.toInt() ?: -1
                    for (o in overlays.values) setOutsideWatch(o, o.id == outsideId)
                    result.success(null)
                }
                "escape" -> result.success(null)
                "openChooser" -> result.success(openChooser(call))
                "setChooserRects" -> {
                    // A step back or forth, or a frame to change brought in.
                    val list = (call.argument<List<*>>("rects") ?: emptyList<Any>()).mapNotNull { m ->
                        val map = m as? Map<*, *> ?: return@mapNotNull null
                        val x = (map["x"] as? Number)?.toInt() ?: return@mapNotNull null
                        val y = (map["y"] as? Number)?.toInt() ?: return@mapNotNull null
                        val w = (map["w"] as? Number)?.toInt() ?: return@mapNotNull null
                        val h = (map["h"] as? Number)?.toInt() ?: return@mapNotNull null
                        Rect(x, y, x + w, y + h)
                    }
                    chooser?.setRects(list)
                    result.success(null)
                }
                "closeChooser" -> {
                    closeChooser()
                    result.success(null)
                }
                "removeOverlay" -> {
                    remove((call.argument<Number>("id"))!!.toInt())
                    result.success(null)
                }
                "removeAllOverlays" -> {
                    for (id in overlays.keys.toList()) remove(id)
                    // A new start shows its translations.
                    translationsHidden = false
                    result.success(null)
                }
                "overlaysHiddenIn" -> {
                    // A part of the screen pictured: only our windows over it
                    // go (the ball elsewhere does not blink).
                    val x = call.argument<Number>("x")!!.toInt()
                    val y = call.argument<Number>("y")!!.toInt()
                    val area = Rect(x, y, x + call.argument<Number>("w")!!.toInt(), y + call.argument<Number>("h")!!.toInt())
                    val before = overlays.values.filter { it.view.parent != null }.map { it.id }.toSet()
                    hiddenIn = area
                    zLog("hiddenIn start area=$area")
                    for (o in overlays.values) applyVisibility(o, raise = false)
                    zLog("hiddenIn done")
                    changedAt = System.nanoTime()
                    // The ids it hid (the log tells when the ball was one).
                    result.success(before.filter { overlays[it]?.view?.parent == null })
                }
                "overlaysHiddenInEnd" -> {
                    hiddenIn = null
                    zLog("hiddenInEnd start")
                    showBackInLayers()
                    zLog("hiddenInEnd done")
                    changedAt = System.nanoTime()
                    result.success(null)
                }
                "translationsVisible" -> {
                    // "Original" (a menu item, or the ball held): only the
                    // translations go; the ball, its menu and the frames'
                    // buttons stay. Before, all our windows went — the ball
                    // under the finger too, so its "up" never came and nothing
                    // brought them back: the ball was gone while the program
                    // said the translator was on (2026-12-08).
                    translationsHidden = !(call.arguments as Boolean)
                    zLog("translationsVisible ${!translationsHidden}")
                    if (translationsHidden) for (o in overlays.values) applyVisibility(o, raise = false) else showBackInLayers()
                    changedAt = System.nanoTime()
                    result.success(null)
                }
                "overlaysVisible" -> {
                    visible = call.arguments as Boolean
                    hiddenIn = null
                    zLog("overlaysVisible $visible")
                    if (visible) showBackInLayers() else for (o in overlays.values) applyVisibility(o, raise = false)
                    changedAt = System.nanoTime()
                    result.success(null)
                }
                // A phone has no global keys: none registered, none refused.
                "hotKeys" -> result.success(emptyList<Int>())
                // Android cannot keep a window out of a screen picture without
                // blacking it: ours are hidden while the screen is pictured.
                "excludeFromCapture" -> result.success(null)
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("screen", e.message ?: e.javaClass.simpleName, null)
        }
    }

    // ---- Permissions and the projection ------------------------------------

    private fun permissions(): Map<String, Any> = mapOf(
        "overlay" to (Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(activity)),
        "notifications" to (
            Build.VERSION.SDK_INT < 33 ||
                activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
            ),
        "sdk" to Build.VERSION.SDK_INT,
    )

    private fun active(on: Boolean, result: MethodChannel.Result) {
        if (!on) {
            // Off: none of our windows stays, whatever Dart managed to take away.
            closeChooser()
            for (id in overlays.keys.toList()) remove(id)
            ScreenCaptureService.onStopped = null
            ScreenCaptureService.onBall = null
            activity.stopService(Intent(activity, ScreenCaptureService::class.java))
            result.success(null)
            return
        }
        if (Build.VERSION.SDK_INT >= 23 && !Settings.canDrawOverlays(activity)) {
            result.error("overlay", "the program may not show windows over other apps", null)
            return
        }
        if (ScreenCaptureService.instance != null) {
            result.success(null)
            return
        }
        // The system asks the user; the answer comes to the activity.
        pendingActive?.error("screen", "asked again", null)
        pendingActive = result
        val manager = activity.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        activity.startActivityForResult(manager.createScreenCaptureIntent(), PROJECTION_REQUEST)
    }

    /** The answer to the system's question about capturing the screen. */
    fun onProjectionResult(resultCode: Int, data: Intent?) {
        val pending = pendingActive ?: return
        pendingActive = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            pending.error("projection", "capturing the screen was not allowed", null)
            return
        }
        ScreenCaptureService.onStarted = { ok, why ->
            main.post {
                ScreenCaptureService.onStarted = null
                if (ok) pending.success(null) else pending.error("projection", why ?: "the screen cannot be captured", null)
            }
        }
        ScreenCaptureService.onStopped = {
            // Stopped from the notification or by the system: Dart turns off.
            main.post { channel.invokeMethod("hotKey", 11) }
        }
        // hotKey 13: ballBackKey (lib/screen/screen_controller.dart).
        ScreenCaptureService.onBall = { channel.invokeMethod("hotKey", 13) }
        val intent = Intent(activity, ScreenCaptureService::class.java)
            .putExtra(ScreenCaptureService.EXTRA_RESULT_CODE, resultCode)
            .putExtra(ScreenCaptureService.EXTRA_DATA, data)
        if (Build.VERSION.SDK_INT >= 26) activity.startForegroundService(intent) else activity.startService(intent)
    }

    // ---- The screen ---------------------------------------------------------

    /**
     * The screen as it is now, from the display itself. Not the activity's
     * window metrics: in the background the activity is stopped and keeps
     * its old configuration, so after a turn it told the old size (the ball
     * went off the screen, the menu and the buttons of a frame were placed
     * by the wrong size).
     */
    private fun screenBounds(): Rect = sizes().chosen

    /**
     * The screen's size now, and what each source told (for the log: a
     * turned phone whose size was told wrong put the ball off the screen).
     * The size comes from the overlay window context (Android 11+) or the
     * display; whichever told it, its orientation is made the display's
     * rotation's now (the display's own mode says which way is natural).
     */
    private data class Sizes(val chosen: Rect, val debug: Map<String, Any>)

    private fun sizes(): Sizes {
        val d = displays.getDisplay(android.view.Display.DEFAULT_DISPLAY)
        val real = android.util.DisplayMetrics()
        @Suppress("DEPRECATION")
        d.getRealMetrics(real)
        var w = real.widthPixels
        var h = real.heightPixels
        val ctx = if (Build.VERSION.SDK_INT >= 30) overlayWm?.currentWindowMetrics?.bounds else null
        if (ctx != null && ctx.width() > 0 && ctx.height() > 0) {
            w = ctx.width()
            h = ctx.height()
        }
        val mode = d.mode
        val naturalPortrait = mode.physicalWidth < mode.physicalHeight
        val rotation = d.rotation
        val turned = rotation == android.view.Surface.ROTATION_90 || rotation == android.view.Surface.ROTATION_270
        val wantPortrait = naturalPortrait != turned
        var swapped = false
        if ((w < h) != wantPortrait && w != h) {
            val t = w
            w = h
            h = t
            swapped = true
        }
        val act = if (Build.VERSION.SDK_INT >= 30) wm.currentWindowMetrics.bounds else null
        return Sizes(
            Rect(0, 0, w, h),
            mapOf(
                "real" to "${real.widthPixels}x${real.heightPixels}",
                "ctx" to (ctx?.let { "${it.width()}x${it.height()}" } ?: "-"),
                "activity" to (act?.let { "${it.width()}x${it.height()}" } ?: "-"),
                "rotation" to rotation,
                "natural" to "${mode.physicalWidth}x${mode.physicalHeight}",
                "swapped" to swapped,
            ),
        )
    }

    /** How often Dart was told again while the window context lagged behind a turn. */
    private var staleTold = 0


    private fun workArea(bounds: Rect): Rect {
        val owm = overlayWm
        if (Build.VERSION.SDK_INT >= 30 && owm != null) {
            val metrics = owm.currentWindowMetrics
            // Right after a turn the context may still have the old size: the
            // whole screen then, and Dart is told again a moment later.
            if (metrics.bounds.width() != bounds.width() || metrics.bounds.height() != bounds.height()) {
                if (staleTold++ < 3) main.postDelayed({ channel.invokeMethod("hotKey", 12) }, 400)
                return bounds
            }
            staleTold = 0
            val insets = metrics.windowInsets.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
            )
            return Rect(bounds.left + insets.left, bounds.top + insets.top, bounds.right - insets.right, bounds.bottom - insets.bottom)
        }
        return bounds
    }

    private fun monitor(): Map<String, Any> {
        val sizes = sizes()
        val b = sizes.chosen
        val w = workArea(b)
        // Dart sizes its buttons by dpi / 96 (as on Windows): a phone's
        // density-independent pixel (1/160 inch) is that unit here, so the
        // ball is as large as the app's own buttons.
        val dpi = (activity.resources.displayMetrics.densityDpi * 96.0 / 160.0).roundToInt()
        return mapOf(
            "x" to b.left, "y" to b.top, "w" to b.width(), "h" to b.height(),
            "work" to mapOf("x" to w.left, "y" to w.top, "w" to w.width(), "h" to w.height()),
            "dpi" to dpi,
            "debug" to sizes.debug,
        )
    }

    private fun capture(call: MethodCall, result: MethodChannel.Result) {
        val x = call.argument<Number>("x")!!.toInt()
        val y = call.argument<Number>("y")!!.toInt()
        val w = call.argument<Number>("w")!!.toInt()
        val h = call.argument<Number>("h")!!.toInt()
        val service = ScreenCaptureService.instance
        if (service == null) {
            result.error("projection", "the screen is not being captured", null)
            return
        }
        // A frame shown after our windows last changed (hidden for it).
        val after = changedAt + 34_000_000L
        worker.execute {
            val shot = try {
                service.capture(x, y, w, h, after, 700)
            } catch (e: Exception) {
                null
            }
            main.post {
                if (shot == null) {
                    result.error("capture", "no picture of the screen came", null)
                } else {
                    result.success(mapOf("w" to shot.first, "h" to shot.second, "bgra" to shot.third))
                }
            }
        }
    }

    // ---- Overlays -----------------------------------------------------------

    private inner class Overlay(val id: Int) {
        var rect = Rect()
        var bitmap: Bitmap? = null
        var interactive = false
        var shown = true
        var watchOutside = false
        lateinit var view: OverlayView
        lateinit var params: WindowManager.LayoutParams

        // A drag in progress: where the window and the finger started.
        var dragResult: MethodChannel.Result? = null
        var dragFrame: Rect? = null
        var dragStartRaw = Pair(0f, 0f)
        var dragStartPos = Pair(0, 0)
        var fingerDown = false
        var lastRaw = Pair(0f, 0f)
        var outline: OutlineView? = null

        // A picture taller than the window ([fullH] rows) shown from row [top].
        var fullH = 0
        var top = 0
    }

    private fun baseParams(rect: Rect, touchable: Boolean): WindowManager.LayoutParams {
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else OVERLAY_TYPE_OLD
        var flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
        if (!touchable) flags = flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
        val p = WindowManager.LayoutParams(rect.width(), rect.height(), type, flags, PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.TOP or Gravity.START
        p.x = rect.left
        p.y = rect.top
        if (Build.VERSION.SDK_INT >= 30) {
            p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        } else if (Build.VERSION.SDK_INT >= 28) {
            p.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        // Touches go through see-through windows to the app below (Android 12+
        // blocks touches through overlays that are not fully see-through).
        if (!touchable && Build.VERSION.SDK_INT >= 31) p.alpha = 0.8f.coerceAtMost(wmMaxObscuringOpacity())
        return p
    }

    private fun wmMaxObscuringOpacity(): Float = if (Build.VERSION.SDK_INT >= 31) {
        (activity.getSystemService(Context.INPUT_SERVICE) as android.hardware.input.InputManager).maximumObscuringOpacityForTouch
    } else {
        1f
    }

    private fun showOverlay(call: MethodCall): Boolean {
        val id = call.argument<Number>("id")!!.toInt()
        val x = call.argument<Number>("x")!!.toInt()
        val y = call.argument<Number>("y")!!.toInt()
        val w = max(1, call.argument<Number>("w")!!.toInt())
        val h = max(1, call.argument<Number>("h")!!.toInt())
        val rgba = call.argument<ByteArray>("rgba")!!
        val interactive = call.argument<Boolean>("interactive") == true
        val rect = Rect(x, y, x + w, y + h)
        // A taller picture (the menu on a short screen): kept whole, the
        // window shows rows from [top] and scrolls without a new picture.
        val fullH = max(h, call.argument<Number>("fullH")?.toInt() ?: h)
        val top = (call.argument<Number>("top")?.toInt() ?: 0).coerceIn(0, fullH - h)
        val bitmap = Bitmap.createBitmap(w, fullH, Bitmap.Config.ARGB_8888)
        if (rgba.size >= w * fullH * 4) {
            // Premultiplied RGBA, as an ARGB_8888 bitmap keeps it in memory.
            bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgba, 0, w * fullH * 4))
        }
        val existing = overlays[id]
        if (existing != null && existing.interactive == interactive && existing.dragResult == null) {
            existing.bitmap?.recycle()
            existing.bitmap = bitmap
            existing.fullH = fullH
            existing.top = top
            existing.view.bitmap = bitmap
            if (existing.rect != rect) {
                existing.rect = rect
                existing.params.x = x
                existing.params.y = y
                existing.params.width = w
                existing.params.height = h
                if (existing.view.isAttachedToWindow) wm.updateViewLayout(existing.view, existing.params)
            }
            existing.view.invalidate()
        } else {
            if (existing != null) remove(id)
            val o = Overlay(id)
            o.rect = rect
            o.bitmap = bitmap
            o.fullH = fullH
            o.top = top
            o.interactive = interactive
            o.params = baseParams(rect, interactive)
            o.view = OverlayView(activity, o)
            o.view.bitmap = bitmap
            overlays[id] = o
            setOutsideWatch(o, id == outsideId, apply = false)
            applyVisibility(o)
        }
        changedAt = System.nanoTime()
        // Not kept out of screen pictures: Dart hides our windows for them.
        return false
    }

    /** While a part of the screen is pictured: our windows over it are hidden. */
    private var hiddenIn: Rect? = null

    /** "Original": the translations (the lowest layer) are hidden. */
    private var translationsHidden = false

    private fun applyVisibility(o: Overlay, raise: Boolean = true) {
        val over = hiddenIn
        // The whole screen's catcher (not seen) stays while the screen is
        // pictured: taken away and put back it would raise the ball anew.
        val want = visible && o.shown && !(translationsHidden && layerOf(o.id) == 0) &&
            (over == null || o.id == CATCHER || !Rect.intersects(over, o.rect))
        val attached = o.view.isAttachedToWindow || o.view.parent != null
        if (want && !attached) {
            wm.addView(o.view, o.params)
            zAdd(o.id, "show")
            if (raise) raiseAbove(listOf(o))
        } else if (!want && attached) {
            wm.removeViewImmediate(o.view)
            zDel(o.id, "hide")
        }
        changedAt = System.nanoTime()
    }

    /**
     * The layer of our window [id] (2026-12-07): a window added later is drawn
     * over the earlier ones and takes their touches, so every window must stay
     * above all of a lower layer — the translations (and outlines, notices,
     * windows of translations) at the bottom, the whole screen's catcher over
     * them, the frames' buttons over that, and the ball, its menu and the bar
     * on top. Before, only the ball's layer was kept on top, and only when the
     * window added was a new one: a frame's buttons stayed under the frame's
     * own translations (a whole-screen frame covers them all), and windows put
     * back after a picture of a part of the screen covered the ball.
     */
    private fun layerOf(id: Int): Int = when {
        id in ON_TOP -> 3
        id in 2000000 until 3000000 -> 2
        id == CATCHER -> 1
        else -> 0
    }

    /**
     * Every window of a higher layer than one of [added] (just put on the
     * screen, so on top of everything) that it covers goes over it again;
     * windows raised so cover more, and those of a still higher layer go over
     * them too. Only windows that cross: one elsewhere keeps its place (the
     * ball does not blink for a translation far from it).
     */
    private fun raiseAbove(added: List<Overlay>) {
        if (added.isEmpty()) return
        val moved = added.map { Rect(it.rect) }.toMutableList()
        val from = added.minOf { layerOf(it.id) }
        for (layer in (from + 1)..3) {
            // In their present order, bottom to top.
            for (id in zOrder.toList()) {
                val t = overlays[id] ?: continue
                if (layerOf(id) != layer || t.view.parent == null) continue
                if (added.any { it.id == id }) continue
                if (moved.none { Rect.intersects(it, t.rect) }) continue
                // Not while a finger is on it: taking the window away would end
                // the touch. Done when the finger is lifted ([touchEnded]).
                if (t.fingerDown || t.dragResult != null) {
                    zLog("raise put off $id fingerDown=${t.fingerDown} drag=${t.dragResult != null}")
                    raiseLater = true
                    continue
                }
                wm.removeViewImmediate(t.view)
                wm.addView(t.view, t.params)
                zDel(id, "raise"); zAdd(id, "raise")
                moved.add(Rect(t.rect))
            }
        }
    }

    /** Our windows back on the screen (after a picture, or shown again): in their layers' order. */
    private fun showBackInLayers() {
        val back = mutableListOf<Overlay>()
        for (layer in 0..3) {
            for (o in overlays.values.toList()) {
                if (layerOf(o.id) != layer) continue
                val was = o.view.parent != null
                applyVisibility(o, raise = false)
                if (!was && o.view.parent != null) back.add(o)
            }
        }
        raiseAbove(back)
    }

    /** Every window over all of a lower layer (a raise put off for a finger). */
    private fun restackAll() {
        raiseLater = false
        raiseAbove(overlays.values.filter { it.view.parent != null && layerOf(it.id) == 0 }.ifEmpty {
            overlays.values.filter { it.view.parent != null }
        })
    }

    /** A raise put off while a finger was on one of our windows. */
    private var raiseLater = false

    /** A finger left one of our windows: a raise put off for it is done now. */
    private fun touchEnded() {
        if (raiseLater) main.post { if (raiseLater) restackAll() }
    }

    private fun setOutsideWatch(o: Overlay, on: Boolean, apply: Boolean = true) {
        o.watchOutside = on
        val f = WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH
        o.params.flags = if (on) o.params.flags or f else o.params.flags and f.inv()
        if (apply && o.view.parent != null) wm.updateViewLayout(o.view, o.params)
    }

    private fun remove(id: Int) {
        val o = overlays.remove(id) ?: return
        o.dragResult?.success(rectMap(o.dragFrame ?: o.rect))
        o.dragResult = null
        o.outline?.let { if (it.parent != null) wm.removeViewImmediate(it) }
        if (o.view.parent != null) {
            wm.removeViewImmediate(o.view)
            zDel(id, "remove")
        }
        o.bitmap?.recycle()
        changedAt = System.nanoTime()
    }

    // ---- Window order (2026-12-06, owner's request: find by the log why the
    // ball and the frames' buttons stopped taking touches; kept — [raiseAbove]
    // goes by it). Tag CTS-Z in the device log: our windows bottom to top,
    // each with its rect and whether it takes touches (T).
    private val zOrder = mutableListOf<Int>()

    private fun zAdd(id: Int, why: String) {
        zOrder.remove(id)
        zOrder.add(id)
        zLog("+$id ($why)")
    }

    private fun zDel(id: Int, why: String) {
        zOrder.remove(id)
        zLog("-$id ($why)")
    }

    private fun zLog(what: String) {
        val order = zOrder.joinToString(" < ") { id ->
            val o = overlays[id]
            if (o == null) "$id" else "$id${if (o.interactive) "T" else ""}${o.rect.toShortString()}"
        }
        Log.d("CTS-Z", "$what | $order")
    }

    private fun rectMap(r: Rect) = mapOf("x" to r.left, "y" to r.top, "w" to r.width(), "h" to r.height())

    private fun emit(id: Int, event: String, x: Int, y: Int) {
        channel.invokeMethod("widget", mapOf("id" to id, "event" to event, "x" to x, "y" to y, "delta" to 0))
    }

    /** Whether the screen point (x, y) is on one of our touchable windows. */
    private fun onOurs(x: Int, y: Int): Boolean =
        overlays.values.any { it.interactive && it.view.parent != null && it.rect.contains(x, y) }

    @SuppressLint("ViewConstructor")
    private inner class OverlayView(context: Context, val o: Overlay) : View(context) {
        var bitmap: Bitmap? = null
        private val paint = Paint(Paint.FILTER_BITMAP_FLAG)
        private val dst = Rect()
        private val src = Rect()

        override fun onDraw(canvas: Canvas) {
            val b = bitmap ?: return
            dst.set(0, 0, width, height)
            if (b.height > o.rect.height()) {
                src.set(0, o.top, b.width, o.top + o.rect.height())
                canvas.drawBitmap(b, src, dst, paint)
            } else {
                canvas.drawBitmap(b, null, dst, paint)
            }
        }

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(e: MotionEvent): Boolean {
            if (e.actionMasked == MotionEvent.ACTION_OUTSIDE) {
                val rx = e.rawX.roundToInt()
                val ry = e.rawY.roundToInt()
                if (o.watchOutside && !onOurs(rx, ry)) emit(o.id, "outside", 0, 0)
                return false
            }
            if (!o.interactive) return false
            val x = e.x.roundToInt()
            val y = e.y.roundToInt()
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    o.fingerDown = true
                    o.lastRaw = Pair(e.rawX, e.rawY)
                    emit(o.id, "down", x, y)
                }
                MotionEvent.ACTION_MOVE -> {
                    o.lastRaw = Pair(e.rawX, e.rawY)
                    if (o.dragResult != null) dragTo(o, e.rawX, e.rawY) else emit(o.id, "move", x, y)
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    o.fingerDown = false
                    if (o.dragResult != null) endDrag(o) else emit(o.id, "up", x, y)
                    touchEnded()
                }
            }
            return true
        }
    }

    // ---- Dragging -----------------------------------------------------------

    private fun dragOverlay(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<Number>("id")!!.toInt()
        val o = overlays[id]
        if (o == null) {
            result.error("screen", "no overlay $id", null)
            return
        }
        val frame = (call.argument<Map<String, Any>>("frame"))?.let {
            val fx = (it["x"] as Number).toInt()
            val fy = (it["y"] as Number).toInt()
            Rect(fx, fy, fx + (it["w"] as Number).toInt(), fy + (it["h"] as Number).toInt())
        }
        o.dragResult?.success(rectMap(o.dragFrame ?: o.rect))
        o.dragResult = result
        o.dragFrame = frame
        o.dragStartRaw = o.lastRaw
        o.dragStartPos = Pair(o.rect.left, o.rect.top)
        if (frame != null) {
            val outline = OutlineView(activity)
            val p = baseParams(frame, false)
            wm.addView(outline, p)
            o.outline = outline
        }
        // The finger was lifted before the call came: the drag is over.
        if (!o.fingerDown) endDrag(o)
    }

    private fun dragTo(o: Overlay, rawX: Float, rawY: Float) {
        val dx = (rawX - o.dragStartRaw.first).roundToInt()
        val dy = (rawY - o.dragStartRaw.second).roundToInt()
        val b = screenBounds()
        val nx = (o.dragStartPos.first + dx).coerceIn(b.left - o.rect.width() / 2, b.right - o.rect.width() / 2)
        val ny = (o.dragStartPos.second + dy).coerceIn(b.top, b.bottom - o.rect.height() / 2)
        val ox = nx - o.rect.left
        val oy = ny - o.rect.top
        o.rect.offset(ox, oy)
        o.params.x = o.rect.left
        o.params.y = o.rect.top
        if (o.view.parent != null) wm.updateViewLayout(o.view, o.params)
        val frame = o.dragFrame
        val outline = o.outline
        if (frame != null) {
            frame.offset(ox, oy)
            if (outline != null && outline.parent != null) {
                val p = outline.layoutParams as WindowManager.LayoutParams
                p.x = frame.left
                p.y = frame.top
                wm.updateViewLayout(outline, p)
            }
        }
        changedAt = System.nanoTime()
    }

    private fun endDrag(o: Overlay) {
        val r = o.dragResult ?: return
        o.dragResult = null
        o.outline?.let { if (it.parent != null) wm.removeViewImmediate(it) }
        o.outline = null
        val frame = o.dragFrame
        o.dragFrame = null
        r.success(rectMap(frame ?: o.rect))
        touchEnded()
    }

    @SuppressLint("ViewConstructor")
    private class OutlineView(context: Context) : View(context) {
        private val paint = Paint().apply {
            style = Paint.Style.STROKE
            color = Color.rgb(57, 73, 171)
            strokeWidth = 3f * context.resources.displayMetrics.density
        }

        override fun onDraw(canvas: Canvas) {
            val s = paint.strokeWidth / 2
            canvas.drawRect(s, s, width - s, height - s, paint)
        }
    }

    // ---- The area chooser ---------------------------------------------------

    private fun openChooser(call: MethodCall): Map<String, Any> {
        closeChooser()
        val multi = call.argument<Boolean>("multi") == true
        val hint = call.argument<String>("hint") ?: ""
        val bar = (call.argument<Number>("bar"))?.toInt() ?: -1
        val edit = multi && call.argument<Boolean>("edit") == true
        val b = screenBounds()
        val view = ChooserView(activity, multi, hint, edit)
        val p = baseParams(b, true)
        p.width = WindowManager.LayoutParams.MATCH_PARENT
        p.height = WindowManager.LayoutParams.MATCH_PARENT
        p.x = 0
        p.y = 0
        // Focusable, so Back (and a volume key) can cancel it: a way out
        // even when nothing else answers.
        p.flags = p.flags and WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE.inv()
        wm.addView(view, p)
        view.isFocusableInTouchMode = true
        view.requestFocus()
        chooser = view
        view.touched()
        // The bar of a choice of several frames stays above the chooser.
        overlays[bar]?.let {
            if (it.view.parent != null) {
                wm.removeViewImmediate(it.view)
                wm.addView(it.view, it.params)
                zDel(bar, "chooser bar"); zAdd(bar, "chooser bar")
            }
        }
        return rectMap(b)
    }

    private fun closeChooser() {
        chooser?.let {
            main.removeCallbacks(it.idle)
            if (it.parent != null) wm.removeViewImmediate(it)
        }
        chooser = null
    }

    /** The chooser is left without frames: told, and it goes. */
    private fun cancelChooser(rects: List<Rect>) {
        if (chooser == null) return
        closeChooser()
        chooserEvent("cancel", rects)
    }

    private fun chooserEvent(event: String, rects: List<Rect>) {
        channel.invokeMethod("chooser", mapOf("event" to event, "rects" to rects.map { rectMap(it) }))
    }

    /**
     * The whole screen, dimmed: a finger draws a frame. One frame: lifted, it
     * is chosen (a tap without drawing cancels). Several: each one drawn is
     * told, the bar (Dart's) ends or cancels. [edit] (several only): a frame
     * drawn is moved by a finger led inside it, stretched by a corner, taken
     * away by its ×; each change is told as "rect".
     */
    @SuppressLint("ViewConstructor")
    private inner class ChooserView(
        context: Context,
        val multi: Boolean,
        val hint: String,
        val edit: Boolean = false,
    ) : View(context) {
        private val rects = ArrayList<Rect>()
        val idle = Runnable { cancelChooser(rects) }

        /** The frames replaced (screen pixels): not told back. */
        fun setRects(list: List<Rect>) {
            rects.clear()
            rects.addAll(list)
            held = -1
            invalidate()
        }

        // Editing: the frame a press holds, the corner it stretches (-1:
        // moved), where the press began and the frame then.
        private var held = -1
        private var corner = -1
        private var grab = PointF()
        private var before = Rect()
        private var removing = false

        /** Touched: the idle way out starts again. */
        fun touched() {
            main.removeCallbacks(idle)
            main.postDelayed(idle, CHOOSER_IDLE_MS)
        }

        override fun dispatchKeyEvent(event: android.view.KeyEvent): Boolean {
            val code = event.keyCode
            val out = code == android.view.KeyEvent.KEYCODE_BACK ||
                code == android.view.KeyEvent.KEYCODE_ESCAPE ||
                code == android.view.KeyEvent.KEYCODE_VOLUME_DOWN ||
                code == android.view.KeyEvent.KEYCODE_VOLUME_UP
            if (!out) return super.dispatchKeyEvent(event)
            if (event.action == android.view.KeyEvent.ACTION_UP) cancelChooser(rects)
            return true
        }

        private var start: Pair<Float, Float>? = null
        private var current: RectF? = null
        private val density = context.resources.displayMetrics.density
        private val dim = Paint().apply { color = Color.argb(70, 0, 0, 0) }
        private val stroke = Paint().apply {
            style = Paint.Style.STROKE
            color = Color.rgb(57, 73, 171)
            strokeWidth = 3f * density
        }
        private val fill = Paint().apply { color = Color.argb(40, 57, 73, 171) }
        private val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 16f * density
            setShadowLayer(4f * density, 0f, 0f, Color.BLACK)
        }

        /** How near a corner a finger stretches the frame. */
        private val reach = 24f * density
        private val closeSize = 28f * density
        private val knob = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        private val closeFill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(230, 32, 32, 32) }
        private val closeMark = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeWidth = 2.5f * density
            strokeCap = Paint.Cap.ROUND
        }

        /** The × of frame [f] (view pixels): inside its top right, clear of the corner. */
        private fun closeBox(f: RectF): RectF {
            val right = f.right - reach * 0.75f
            val top = f.top + 4f * density
            return RectF(right - closeSize, top, right, top + closeSize)
        }

        /** The corners of [f]: top left, top right, bottom right, bottom left. */
        private fun corners(f: RectF) = listOf(
            PointF(f.left, f.top), PointF(f.right, f.top), PointF(f.right, f.bottom), PointF(f.left, f.bottom),
        )

        private fun local(r: Rect, loc: IntArray) =
            RectF(r).apply { offset(-loc[0].toFloat(), -loc[1].toFloat()) }

        /**
         * What a press at [x], [y] (view pixels) takes, the frame on top
         * first: a corner (stretched), its × (taken away) or its inside
         * (moved); false: a new frame is drawn.
         */
        private fun press(x: Float, y: Float, loc: IntArray): Boolean {
            for (i in rects.indices.reversed()) {
                val f = local(rects[i], loc)
                val near = corners(f).indexOfFirst { hypot(it.x - x, it.y - y) <= reach }
                if (near >= 0) {
                    held = i
                    corner = near
                } else if (closeBox(f).contains(x, y)) {
                    rects.removeAt(i)
                    removing = true
                    invalidate()
                    chooserEvent("rect", rects)
                    return true
                } else if (f.contains(x, y)) {
                    held = i
                    corner = -1
                } else {
                    continue
                }
                grab = PointF(x, y)
                before = Rect(rects[i])
                return true
            }
            return false
        }

        /** The frame held, as the finger at [x], [y] makes it (screen pixels). */
        private fun dragged(x: Float, y: Float, loc: IntArray): Rect {
            val dx = (x - grab.x).roundToInt()
            val dy = (y - grab.y).roundToInt()
            val left = loc[0]
            val top = loc[1]
            val right = loc[0] + width
            val bottom = loc[1] + height
            val b = before
            if (corner < 0) {
                // Moved whole, kept on the screen.
                val nx = (b.left + dx).coerceIn(left, max(left, right - b.width()))
                val ny = (b.top + dy).coerceIn(top, max(top, bottom - b.height()))
                return Rect(nx, ny, nx + b.width(), ny + b.height())
            }
            // Stretched: the corner held follows, the opposite one stays.
            val px = ((if (corner == 0 || corner == 3) b.left else b.right) + dx).coerceIn(left, right)
            val py = ((if (corner == 0 || corner == 1) b.top else b.bottom) + dy).coerceIn(top, bottom)
            val ox = if (corner == 0 || corner == 3) b.right else b.left
            val oy = if (corner == 0 || corner == 1) b.bottom else b.top
            return Rect(min(px, ox), min(py, oy), max(px, ox), max(py, oy))
        }

        override fun onDraw(canvas: Canvas) {
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), dim)
            val loc = IntArray(2)
            getLocationOnScreen(loc)
            for (r in rects) {
                val f = RectF(r)
                f.offset(-loc[0].toFloat(), -loc[1].toFloat())
                canvas.drawRect(f, fill)
                canvas.drawRect(f, stroke)
                if (edit) {
                    // The corners to stretch by and the × to take it away.
                    for (c in corners(f)) {
                        canvas.drawCircle(c.x, c.y, 7f * density, knob)
                        canvas.drawCircle(c.x, c.y, 7f * density, stroke)
                    }
                    val x = closeBox(f)
                    canvas.drawOval(x, closeFill)
                    val inset = closeSize * 0.32f
                    canvas.drawLine(x.left + inset, x.top + inset, x.right - inset, x.bottom - inset, closeMark)
                    canvas.drawLine(x.right - inset, x.top + inset, x.left + inset, x.bottom - inset, closeMark)
                }
            }
            current?.let {
                canvas.drawRect(it, fill)
                canvas.drawRect(it, stroke)
            }
            if (hint.isNotEmpty()) {
                val margin = 16f * density
                val tp = android.text.TextPaint(text)
                val layout = android.text.StaticLayout.Builder
                    .obtain(hint, 0, hint.length, tp, (width - 2 * margin).toInt().coerceAtLeast(1))
                    .setAlignment(android.text.Layout.Alignment.ALIGN_CENTER)
                    .build()
                canvas.save()
                canvas.translate(margin, 56f * density)
                layout.draw(canvas)
                canvas.restore()
            }
        }

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(e: MotionEvent): Boolean {
            touched()
            val loc = IntArray(2)
            getLocationOnScreen(loc)
            if (edit && e.actionMasked == MotionEvent.ACTION_DOWN) {
                held = -1
                removing = false
                if (press(e.x, e.y, loc)) return true
            }
            if (edit && (held >= 0 || removing)) {
                when (e.actionMasked) {
                    MotionEvent.ACTION_MOVE -> if (held >= 0) {
                        rects[held] = dragged(e.x, e.y, loc)
                        invalidate()
                    }
                    MotionEvent.ACTION_UP -> {
                        if (held >= 0) {
                            val r = dragged(e.x, e.y, loc)
                            // Too small once stretched: as it was.
                            val ok = r.width() >= 12 * density && r.height() >= 8 * density
                            rects[held] = if (ok) r else before
                            held = -1
                            invalidate()
                            if (rects.isNotEmpty() && (ok && r != before)) chooserEvent("rect", rects)
                        }
                        removing = false
                    }
                    MotionEvent.ACTION_CANCEL -> {
                        if (held >= 0) rects[held] = before
                        held = -1
                        removing = false
                        invalidate()
                    }
                }
                return true
            }
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    start = Pair(e.x, e.y)
                    current = RectF(e.x, e.y, e.x, e.y)
                }
                MotionEvent.ACTION_MOVE -> {
                    val s = start ?: return true
                    current = RectF(min(s.first, e.x), min(s.second, e.y), max(s.first, e.x), max(s.second, e.y))
                    invalidate()
                }
                MotionEvent.ACTION_UP -> {
                    val c = current
                    start = null
                    current = null
                    invalidate()
                    val small = c == null || c.width() < 12 * density || c.height() < 8 * density
                    if (small) {
                        // A tap without drawing: one frame wanted, so none (it goes).
                        if (!multi) cancelChooser(rects)
                        return true
                    }
                    val r = Rect(
                        c!!.left.roundToInt() + loc[0], c.top.roundToInt() + loc[1],
                        c.right.roundToInt() + loc[0], c.bottom.roundToInt() + loc[1],
                    )
                    rects.add(r)
                    if (multi) {
                        chooserEvent("rect", rects)
                    } else {
                        // One frame: chosen, the chooser goes (as on Windows).
                        val chosen = ArrayList(rects)
                        closeChooser()
                        chooserEvent("done", chosen)
                    }
                }
                MotionEvent.ACTION_CANCEL -> {
                    start = null
                    current = null
                    invalidate()
                }
            }
            return true
        }
    }

    fun dispose() {
        displays.unregisterDisplayListener(displayListener)
        closeChooser()
        for (id in overlays.keys.toList()) remove(id)
        worker.shutdown()
    }
}
