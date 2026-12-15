package com.mr.flutter.plugin.filepicker

import android.net.Uri
import java.io.File
import java.io.IOException
import java.io.OutputStream
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger

/**
 * A save written chunk by chunk, after the user picked where to save it.
 *
 * For a new document [stream] is the document itself. For one the user chose
 * to replace, [stream] is [temporaryFile], and the document at [target] is
 * only opened once all the chunks have arrived, so a save that fails before
 * that leaves it as it was.
 */
internal class SaveStreamSession(
    val stream: OutputStream,
    val temporaryFile: File?,
    val target: Uri,
    val fileName: String?,
    val mimeType: String?,
) {
    /** Whether the document was created for this save, so a failure may remove it. */
    val isNewDocument: Boolean get() = temporaryFile == null
}

/**
 * The saves that are open, keyed by an id Dart sends back with every chunk.
 *
 * The output stream stays here, and not in the activity, so a chunk written
 * after the activity was recreated still reaches the same file.
 */
internal object SaveStreams {
    private val sessions = ConcurrentHashMap<Int, SaveStreamSession>()
    private val nextId = AtomicInteger(1)

    fun open(session: SaveStreamSession): Int {
        val id = nextId.getAndIncrement()
        sessions[id] = session
        return id
    }

    @Throws(IOException::class)
    fun write(id: Int, bytes: ByteArray) {
        session(id).stream.write(bytes)
    }

    /**
     * Flushes what was received, copies it to the document that [openTarget]
     * opens if it went to a temporary file, and forgets the save. A save that
     * fails here is kept, so [abort] can clean up after it.
     */
    @Throws(IOException::class)
    fun close(id: Int, openTarget: (Uri) -> OutputStream): SaveStreamSession {
        val session = session(id)
        session.stream.use { it.flush() }
        session.temporaryFile?.let { file ->
            openTarget(session.target).use { output ->
                file.inputStream().use { it.copyTo(output, bufferSize = 64 * 1024) }
                output.flush()
            }
            file.delete()
        }
        sessions.remove(id)
        return session
    }

    /**
     * Closes a save that failed, drops its temporary file, and returns its session.
     * `null` if the save is already gone.
     */
    fun abort(id: Int): SaveStreamSession? {
        val session = sessions.remove(id) ?: return null
        try {
            session.stream.close()
        } catch (_: IOException) {
            // The save already failed, there is nothing left to report.
        }
        session.temporaryFile?.delete()
        return session
    }

    private fun session(id: Int): SaveStreamSession = sessions[id] ?: throw unknown(id)

    private fun unknown(id: Int) = IOException("There is no save in progress with id $id.")
}
