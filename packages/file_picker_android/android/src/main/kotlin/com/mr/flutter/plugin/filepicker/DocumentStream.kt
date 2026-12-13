package com.mr.flutter.plugin.filepicker

import android.content.ContentResolver
import android.net.Uri
import java.io.FileOutputStream
import java.io.IOException
import java.io.OutputStream

/**
 * Opens a document to replace everything it holds.
 *
 * The default `w` mode does not truncate on Android 10 and newer, so writing
 * less than the document held left the end of the old content behind (#2387).
 */
internal object DocumentStream {
    @Throws(IOException::class)
    fun open(resolver: ContentResolver, uri: Uri): OutputStream {
        try {
            resolver.openOutputStream(uri, "wt")?.let { return it }
        } catch (_: Exception) {
            // Not every provider supports `wt`. A real failure is thrown again
            // by the call below.
        }
        val stream = resolver.openOutputStream(uri, "w")
            ?: throw IOException("Document provider did not return a writable output stream.")
        try {
            (stream as? FileOutputStream)?.channel?.truncate(0)
        } catch (_: IOException) {
            // A provider that streams through a pipe has nothing to truncate.
        }
        return stream
    }
}
