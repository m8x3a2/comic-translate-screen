package io.github.m8x3a2.comic_translate

import android.content.ClipData
import android.content.ClipboardManager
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
import java.util.UUID

/**
 * Files of the app given to another app for a moment, read only: "Send to
 * the chat" of the exchange window shares the instructions and the pictures
 * with a chat app through the system's share sheet or clipboard.
 * Only files inside the app's own folders (and the
 * phone's storage, where the user may keep the program's data) are served.
 * A provider of its own: no androidx dependency for one class.
 */
class SharedFiles : ContentProvider() {
    override fun onCreate() = true

    private fun fileOf(uri: Uri): File {
        val path = uri.path ?: throw FileNotFoundException("no path")
        val file = File(path).canonicalFile
        val ctx = context ?: throw FileNotFoundException("no context")
        // The phone's storage too: the program's data may be in a folder the
        // user chose there (Settings → About), the exchange's pictures with
        // them. The provider is not exported: only the files the program
        // itself lends are ever asked for.
        val roots = listOfNotNull(ctx.filesDir, ctx.cacheDir, ctx.getExternalFilesDir(null), File("/storage"))
            .map { it.canonicalPath }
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
        fun authority(context: Context) = "${context.packageName}.shared"

        private fun uriFor(context: Context, file: File): Uri =
            Uri.Builder().scheme("content").authority(authority(context)).path(file.absolutePath).build()

        /** The exchange can regenerate its pictures before the user pastes them. */
        @Synchronized
        fun copyPictures(context: Context, paths: List<String>) {
            require(paths.isNotEmpty())
            val cache = File(context.cacheDir, "picture_clipboard")
            val batch = File(cache, UUID.randomUUID().toString())
            check(batch.mkdirs())
            try {
                val items = paths.map { path ->
                    val source = File(path)
                    val type = mimeOf(source.name)
                    require(type.startsWith("image/"))
                    val snapshot = source.copyTo(File(batch, source.name))
                    type to ClipData.Item(uriFor(context, snapshot))
                }
                val types = items.map { it.first }.distinct().toTypedArray()
                val clip = ClipData(File(paths.first()).name, types, items.first().second)
                items.drop(1).forEach { clip.addItem(it.second) }
                val clipboard = checkNotNull(context.getSystemService(ClipboardManager::class.java))
                clipboard.setPrimaryClip(clip)
            } catch (e: Exception) {
                batch.deleteRecursively()
                throw e
            }
            cache.listFiles()?.filter { it != batch }?.forEach { it.deleteRecursively() }
        }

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
            val uris = ArrayList(paths.map { uriFor(context, File(it)) })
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
