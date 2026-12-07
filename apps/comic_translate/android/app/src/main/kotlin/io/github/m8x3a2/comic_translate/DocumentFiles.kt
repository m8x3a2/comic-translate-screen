package io.github.m8x3a2.comic_translate

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Files the user picks through the system's own document picker (channel
 * `comic_translate/files`): Android lets an app write only where the user
 * chose. `save` {name, mime, bytes} → whether saved; `open` {mimes} → the
 * bytes, or null when nothing was chosen. For files the program makes first
 * (an export): `pickFolder` → a folder's address (or null), `pickFile`
 * {name, mime} → a new file's address (or null), then `copyInto` {folder,
 * dir} copies a folder of ours into the chosen one (sub-folders too) and
 * `copyTo` {uri, path} one file into the chosen file; `delete` {uri}.
 */
class DocumentFiles(private val activity: Activity) {
    companion object {
        const val SAVE_REQUEST = 7304
        const val OPEN_REQUEST = 7305
        const val FOLDER_REQUEST = 7306
        const val FILE_REQUEST = 7307
    }

    private var pending: MethodChannel.Result? = null
    private var bytesToSave: ByteArray? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        // One choice at a time: a second one is refused, the first keeps its
        // answer (it would otherwise come to the second).
        val picks = call.method == "save" || call.method == "open" || call.method == "pickFolder" ||
            call.method == "pickFile"
        if (pending != null && picks) {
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
            "pickFolder" -> {
                pending = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    .addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                activity.startActivityForResult(intent, FOLDER_REQUEST)
            }
            "pickFile" -> {
                pending = result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType(call.argument<String>("mime") ?: "application/octet-stream")
                    .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "file")
                activity.startActivityForResult(intent, FILE_REQUEST)
            }
            // Copying may take a while (a whole chapter): off the main thread.
            "copyInto", "copyTo", "copyOut", "delete" -> Thread {
                try {
                    val answer: Any? = when (call.method) {
                        "copyInto" -> copyInto(
                            Uri.parse(call.argument<String>("folder")!!),
                            java.io.File(call.argument<String>("dir")!!),
                        )
                        "copyOut" -> copyOut(
                            Uri.parse(call.argument<String>("folder")!!),
                            DocumentsContract.getTreeDocumentId(Uri.parse(call.argument<String>("folder")!!)),
                            java.io.File(call.argument<String>("dir")!!),
                        )
                        "copyTo" -> {
                            copyFile(java.io.File(call.argument<String>("path")!!), Uri.parse(call.argument<String>("uri")!!))
                            true
                        }
                        else -> DocumentsContract.deleteDocument(
                            activity.contentResolver,
                            Uri.parse(call.argument<String>("uri")!!),
                        )
                    }
                    activity.runOnUiThread { result.success(answer) }
                } catch (e: Exception) {
                    activity.runOnUiThread { result.error("files", e.message ?: e.javaClass.simpleName, null) }
                }
            }.start()
            else -> result.notImplemented()
        }
    }

    private fun mimeOf(name: String): String =
        MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase())
            ?: "application/octet-stream"

    private fun copyFile(from: java.io.File, to: Uri) {
        activity.contentResolver.openOutputStream(to, "wt")!!.use { out ->
            from.inputStream().use { it.copyTo(out) }
        }
    }

    /** The children of [parent] (a document of a tree) by their names. */
    private fun children(tree: Uri, parent: String): Map<String, Pair<String, Boolean>> {
        val found = mutableMapOf<String, Pair<String, Boolean>>()
        val uri = DocumentsContract.buildChildDocumentsUriUsingTree(tree, parent)
        val columns = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        activity.contentResolver.query(uri, columns, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                found[c.getString(1)] = c.getString(0) to (c.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR)
            }
        }
        return found
    }

    /**
     * Copies everything in [dir] into the folder [tree] the user chose: a
     * file of the same name is written over, a sub-folder is reused. Returns
     * how many files were written.
     */
    private fun copyInto(tree: Uri, dir: java.io.File): Int {
        val root = DocumentsContract.getTreeDocumentId(tree)
        return copyLevel(tree, root, dir)
    }

    /**
     * Copies the folder the user chose ([tree]) into [dir] of ours, sub-folders
     * too: the program reads files by their paths, which Android does not give
     * for a chosen folder. Returns how many files were copied.
     */
    private fun copyOut(tree: Uri, parentId: String, dir: java.io.File): Int {
        dir.mkdirs()
        var copied = 0
        for ((name, child) in children(tree, parentId)) {
            val (id, folder) = child
            val to = java.io.File(dir, name.replace('/', '_'))
            if (folder) {
                copied += copyOut(tree, id, to)
            } else {
                val from = DocumentsContract.buildDocumentUriUsingTree(tree, id)
                activity.contentResolver.openInputStream(from)!!.use { input ->
                    to.outputStream().use { input.copyTo(it) }
                }
                copied++
            }
        }
        return copied
    }

    private fun copyLevel(tree: Uri, parentId: String, dir: java.io.File): Int {
        var written = 0
        val there = children(tree, parentId)
        val parent = DocumentsContract.buildDocumentUriUsingTree(tree, parentId)
        for (f in dir.listFiles()?.sortedBy { it.name } ?: emptyList()) {
            val old = there[f.name]
            if (f.isDirectory) {
                val id = if (old != null && old.second) {
                    old.first
                } else {
                    val made = DocumentsContract.createDocument(
                        activity.contentResolver, parent, DocumentsContract.Document.MIME_TYPE_DIR, f.name,
                    ) ?: throw java.io.IOException("could not make the folder ${f.name}")
                    DocumentsContract.getDocumentId(made)
                }
                written += copyLevel(tree, id, f)
            } else {
                val target = if (old != null && !old.second) {
                    DocumentsContract.buildDocumentUriUsingTree(tree, old.first)
                } else {
                    DocumentsContract.createDocument(activity.contentResolver, parent, mimeOf(f.name), f.name)
                        ?: throw java.io.IOException("could not make the file ${f.name}")
                }
                copyFile(f, target)
                written++
            }
        }
        return written
    }

    /** The picker's answer; true when it was one of ours. */
    fun onResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE_REQUEST && requestCode != OPEN_REQUEST && requestCode != FOLDER_REQUEST &&
            requestCode != FILE_REQUEST
        ) {
            return false
        }
        val result = pending ?: return true
        pending = null
        val uri = data?.data
        if (requestCode == FOLDER_REQUEST || requestCode == FILE_REQUEST) {
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result.success(null)
                return true
            }
            if (requestCode == FOLDER_REQUEST) {
                try {
                    activity.contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                    )
                } catch (e: SecurityException) {
                    // Only for this run then: enough for one export.
                }
            }
            // The name to tell the user: the folder's last part or the file's.
            val shown = (uri.lastPathSegment ?: "").substringAfterLast('/').substringAfterLast(':')
            result.success(mapOf("uri" to uri.toString(), "name" to shown))
            return true
        }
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
