package io.github.m8x3a2.comic_translate

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Files the user picks through the system's own document picker (channel
 * `comic_translate/files`): Android lets an app write only where the user
 * chose. `save` {name, mime, bytes} → whether saved; `open` {mimes} → the
 * bytes, or null when nothing was chosen.
 */
class DocumentFiles(private val activity: Activity) {
    companion object {
        const val SAVE_REQUEST = 7304
        const val OPEN_REQUEST = 7305
    }

    private var pending: MethodChannel.Result? = null
    private var bytesToSave: ByteArray? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        // One choice at a time: a second one is refused, the first keeps its
        // answer (it would otherwise come to the second).
        if (pending != null && (call.method == "save" || call.method == "open")) {
            result.error("busy", "a file is being chosen already", null)
            return
        }
        when (call.method) {
            "save" -> {
                bytesToSave = call.argument<ByteArray>("bytes")
                pending = result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType(call.argument<String>("mime") ?: "application/octet-stream")
                    .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "file")
                activity.startActivityForResult(intent, SAVE_REQUEST)
            }
            "open" -> {
                pending = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                activity.startActivityForResult(intent, OPEN_REQUEST)
            }
            else -> result.notImplemented()
        }
    }

    /** The picker's answer; true when it was one of ours. */
    fun onResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE_REQUEST && requestCode != OPEN_REQUEST) return false
        val result = pending ?: return true
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE_REQUEST) false else null)
            return true
        }
        try {
            if (requestCode == SAVE_REQUEST) {
                val bytes = bytesToSave ?: ByteArray(0)
                bytesToSave = null
                activity.contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
                result.success(true)
            } else {
                val bytes = activity.contentResolver.openInputStream(uri)!!.use { it.readBytes() }
                result.success(bytes)
            }
        } catch (e: Exception) {
            result.error("files", e.message ?: e.javaClass.simpleName, null)
        }
        return true
    }
}
