package io.github.m8x3a2.comic_translate

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.File
import java.io.FileNotFoundException

/**
 * Files of the app given to another app for a moment, read only: "Send to
 * the chat" of the exchange window shares the instructions and the pictures
 * with a chat app through the system's share sheet (the phone has no
 * clipboard of files). Only files inside the app's own folders (and its
 * folder of the shared storage) are served.
 * A provider of its own: no androidx dependency for one class.
 */
class SharedFiles : ContentProvider() {
    override fun onCreate() = true

    private fun fileOf(uri: Uri): File {
        val path = uri.path ?: throw FileNotFoundException("no path")
        val file = File(path).canonicalFile
        val ctx = context ?: throw FileNotFoundException("no context")
        // The program's folder in the shared storage too: its data may be
        // there (Settings → About), the exchange's pictures with them.
        @Suppress("DEPRECATION")
        val shared = File(android.os.Environment.getExternalStorageDirectory(), SHARED_FOLDER)
        val roots = listOfNotNull(ctx.filesDir, ctx.cacheDir, ctx.getExternalFilesDir(null), shared).map { it.canonicalPath }
        if (roots.none { file.path == it || file.path.startsWith(it + File.separator) } || !file.isFile) {
            throw FileNotFoundException("not shared: $path")
        }
        return file
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor =
        ParcelFileDescriptor.open(fileOf(uri), ParcelFileDescriptor.MODE_READ_ONLY)

    override fun getType(uri: Uri): String = mimeOf(uri.lastPathSegment ?: "")

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        val file = fileOf(uri)
        val columns = projection ?: arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        val row = columns.map {
            when (it) {
                OpenableColumns.DISPLAY_NAME -> file.name
                OpenableColumns.SIZE -> file.length()
                else -> null
            }
        }
        return MatrixCursor(columns).apply { addRow(row) }
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?) = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?) = 0

    companion object {
        /** The program's folder in the shared storage (`services/models_move.dart`). */
        const val SHARED_FOLDER = "ComicTranslateScreen"

        fun authority(context: Context) = "${context.packageName}.shared"

        fun mimeOf(name: String): String = when (name.substringAfterLast('.', "").lowercase()) {
            "png" -> "image/png"
            "jpg", "jpeg" -> "image/jpeg"
            "webp" -> "image/webp"
            "txt" -> "text/plain"
            "zip" -> "application/zip"
            else -> "application/octet-stream"
        }

        /**
         * The share sheet with [paths] attached and [text] as the message
         * (the chat app puts it into its field). The pictures go as images,
         * anything else as files.
         */
        fun share(context: Context, paths: List<String>, text: String?, title: String?) {
            val uris = ArrayList(paths.map {
                Uri.Builder().scheme("content").authority(authority(context)).path(File(it).absolutePath).build()
            })
            val types = paths.map { mimeOf(it) }.toSet()
            val type = when {
                types.isEmpty() -> "text/plain"
                types.size == 1 -> types.first()
                types.all { it.startsWith("image/") } -> "image/*"
                else -> "*/*"
            }
            val intent = if (uris.size == 1) {
                Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM, uris.first())
            } else if (uris.isEmpty()) {
                Intent(Intent.ACTION_SEND)
            } else {
                Intent(Intent.ACTION_SEND_MULTIPLE).putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
            }
            intent.type = type
            if (!text.isNullOrEmpty()) intent.putExtra(Intent.EXTRA_TEXT, text)
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (uris.isNotEmpty()) {
                // The receiving app reads every file, not only the first.
                intent.clipData = android.content.ClipData.newRawUri("", uris.first()).apply {
                    uris.drop(1).forEach { addItem(android.content.ClipData.Item(it)) }
                }
            }
            val chooser = Intent.createChooser(intent, title).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(chooser)
        }
    }
}
