package io.github.m8x3a2.comic_translate

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder

/**
 * The Screen Translator's pictures of the screen on Android: a foreground
 * service (Android lets only such a service hold a MediaProjection) with a
 * virtual display mirrored into an ImageReader. The newest frame is kept;
 * [ScreenTool] copies the part it is asked for. The user allows the
 * projection each time the Screen Translator is turned on (the system's own
 * question); the notification says it runs and stops it.
 */
class ScreenCaptureService : Service() {
    companion object {
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"
        const val ACTION_STOP = "io.github.m8x3a2.comic_translate.STOP_SCREEN"
        const val ACTION_BALL = "io.github.m8x3a2.comic_translate.SCREEN_BALL"
        private const val CHANNEL = "screen_translator"
        private const val NOTIFICATION_ID = 7301

        /** The running service, if any (one process, one Screen Translator). */
        @Volatile
        var instance: ScreenCaptureService? = null
            private set

        /**
         * Told once when capturing ends however it ends: "Stop" in the
         * notification, the system's own stop, the service destroyed. Not
         * told when the app itself turned it off (it clears this first).
         */
        @Volatile
        var onStopped: (() -> Unit)? = null

        /** The notification's words in the app's language (Dart sets them). */
        @Volatile
        var texts: Map<String, String> = emptyMap()

        /** "Ball back" in the notification: the ball is placed again. */
        @Volatile
        var onBall: (() -> Unit)? = null

        /** Told once the projection runs (true) or could not start (false). */
        @Volatile
        var onStarted: ((Boolean, String?) -> Unit)? = null
    }

    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private val lock = Object()
    private var latest: Image? = null
    private val stopTold = java.util.concurrent.atomic.AtomicBoolean(false)

    /** Tells the app capturing stopped, once (on the main thread). */
    private fun tellStopped() {
        if (!stopTold.compareAndSet(false, true)) return
        val told = onStopped ?: return
        android.os.Handler(android.os.Looper.getMainLooper()).post { told() }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            tellStopped()
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == ACTION_BALL) {
            onBall?.let { told -> android.os.Handler(android.os.Looper.getMainLooper()).post { told() } }
            return START_NOT_STICKY
        }
        startForegroundNow()
        val code = intent?.getIntExtra(EXTRA_RESULT_CODE, 0) ?: 0
        @Suppress("DEPRECATION")
        val data: Intent? = if (Build.VERSION.SDK_INT >= 33) {
            intent?.getParcelableExtra(EXTRA_DATA, Intent::class.java)
        } else {
            intent?.getParcelableExtra(EXTRA_DATA)
        }
        if (data == null) {
            onStarted?.invoke(false, "no permission to capture the screen")
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val p = manager.getMediaProjection(code, data) ?: throw IllegalStateException("the projection was refused")
            projection = p
            thread = HandlerThread("screen-capture").also { it.start() }
            handler = Handler(thread!!.looper)
            p.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() {
                    tellStopped()
                    stopSelf()
                }
            }, handler)
            createDisplay()
            instance = this
            onStarted?.invoke(true, null)
        } catch (e: Exception) {
            onStarted?.invoke(false, e.message ?: e.javaClass.simpleName)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun startForegroundNow() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "Screen Translator", NotificationManager.IMPORTANCE_LOW),
            )
        }
        val open = PendingIntent.getActivity(
            this, 0,
            packageManager.getLaunchIntentForPackage(packageName),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val stop = PendingIntent.getService(
            this, 1,
            Intent(this, ScreenCaptureService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val ball = PendingIntent.getService(
            this, 2,
            Intent(this, ScreenCaptureService::class.java).setAction(ACTION_BALL),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(texts["title"] ?: "Comic Translate Screen")
            .setContentText(texts["text"] ?: "Screen Translator is on. Stop turns it off.")
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, texts["ball"] ?: "Ball back", ball).build())
            .addAction(Notification.Action.Builder(null, texts["stop"] ?: "Stop", stop).build())
            .build()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    /** The screen's size now, in physical pixels, and its density. */
    private fun screenSize(): Triple<Int, Int, Int> {
        // The display as it is now (after a turn too), not a context's old configuration.
        val dm = applicationContext.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        val m = android.util.DisplayMetrics()
        @Suppress("DEPRECATION")
        dm.getDisplay(android.view.Display.DEFAULT_DISPLAY).getRealMetrics(m)
        return Triple(m.widthPixels, m.heightPixels, m.densityDpi)
    }

    private fun createDisplay() {
        val (w, h, dpi) = screenSize()
        val r = ImageReader.newInstance(w, h, PixelFormat.RGBA_8888, 3)
        r.setOnImageAvailableListener({ source ->
            val image = try {
                source.acquireLatestImage()
            } catch (e: IllegalStateException) {
                null
            } ?: return@setOnImageAvailableListener
            synchronized(lock) {
                latest?.close()
                latest = image
                lock.notifyAll()
            }
        }, handler)
        val old = reader
        reader = r
        val d = display
        if (d == null) {
            display = projection!!.createVirtualDisplay(
                "cts-screen", w, h, dpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                r.surface, null, handler,
            )
        } else {
            d.resize(w, h, dpi)
            d.surface = r.surface
        }
        synchronized(lock) {
            latest?.close()
            latest = null
        }
        old?.close()
    }

    /**
     * The newest frame shown after [afterNanos] (System.nanoTime), waiting up
     * to [waitMs] for it; copies the part [x, y, w, h] as BGRA, top row first.
     * Returns null when no frame came.
     */
    fun capture(x: Int, y: Int, w: Int, h: Int, afterNanos: Long, waitMs: Long): Triple<Int, Int, ByteArray>? {
        val (sw, sh, _) = screenSize()
        val r = reader ?: return null
        if (r.width != sw || r.height != sh) {
            // Turned: the mirror follows the screen.
            handler?.post { createDisplay() }
            Thread.sleep(150)
        }
        val until = System.currentTimeMillis() + waitMs
        synchronized(lock) {
            while (true) {
                val img = latest
                if (img != null && img.timestamp > afterNanos) break
                val left = until - System.currentTimeMillis()
                if (left <= 0) break
                lock.wait(left)
            }
            val img = latest ?: return null
            val plane = img.planes[0]
            val buf = plane.buffer
            val rowStride = plane.rowStride
            val pixelStride = plane.pixelStride
            val left = x.coerceIn(0, img.width)
            val top = y.coerceIn(0, img.height)
            val cw = (x + w).coerceIn(0, img.width) - left
            val ch = (y + h).coerceIn(0, img.height) - top
            if (cw <= 0 || ch <= 0) return Triple(0, 0, ByteArray(0))
            val out = ByteArray(cw * ch * 4)
            val row = ByteArray(cw * pixelStride)
            var o = 0
            for (j in 0 until ch) {
                buf.position((top + j) * rowStride + left * pixelStride)
                buf.get(row, 0, row.size)
                var i = 0
                while (i < row.size) {
                    // RGBA in, BGRA out.
                    out[o] = row[i + 2]
                    out[o + 1] = row[i + 1]
                    out[o + 2] = row[i]
                    out[o + 3] = 0xFF.toByte()
                    o += 4
                    i += pixelStride
                }
            }
            return Triple(cw, ch, out)
        }
    }

    private fun release() {
        synchronized(lock) {
            latest?.close()
            latest = null
        }
        display?.release()
        display = null
        reader?.close()
        reader = null
        thread?.quitSafely()
        thread = null
        instance = null
    }

    override fun onDestroy() {
        // Told before anything is let go: the app's windows go with it.
        tellStopped()
        val p = projection
        projection = null
        try {
            p?.stop()
        } catch (e: Exception) {
            // Stopped already.
        }
        release()
        super.onDestroy()
    }
}
