package com.mr.flutter.plugin.filepicker

import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import android.net.Uri
import java.io.OutputStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.Mockito.mock

class SaveStreamsTest {
    private class TrackingStream : ByteArrayOutputStream() {
        var flushed = false
        var closed = false
        override fun flush() {
            flushed = true
            super.flush()
        }
        override fun close() {
            closed = true
            super.close()
        }
    }

    private val temporaryFiles = mutableListOf<File>()

    private fun temporaryFile() =
        File.createTempFile("save", null).apply { deleteOnExit() }.also { temporaryFiles.add(it) }

    private fun open(stream: OutputStream, file: File? = null) = SaveStreams.open(
        SaveStreamSession(stream, file, mock(Uri::class.java), "a.bin", "application/octet-stream")
    )

    private fun openOnFile(): Pair<Int, File> {
        val file = temporaryFile()
        return open(file.outputStream(), file) to file
    }

    private fun discard(id: Int) = SaveStreams.close(id) { ByteArrayOutputStream() }

    @Test
    fun chunksReachAReplacedDocumentInOrderWhenTheSaveIsClosed() {
        val target = TrackingStream()
        val (id, file) = openOnFile()

        SaveStreams.write(id, byteArrayOf(1, 2))
        SaveStreams.write(id, byteArrayOf(3, -1))
        SaveStreams.close(id) { target }

        assertArrayEquals(byteArrayOf(1, 2, 3, -1), target.toByteArray())
        assertTrue(target.flushed)
        assertTrue(target.closed)
        assertFalse(file.exists())
    }

    @Test
    fun aNewDocumentIsWrittenDirectly() {
        val target = TrackingStream()
        val id = open(target)

        SaveStreams.write(id, byteArrayOf(1, 2))
        assertArrayEquals(byteArrayOf(1, 2), target.toByteArray())
        val session = SaveStreams.close(id) { throw AssertionError("opened twice") }

        assertTrue(session.isNewDocument)
        assertTrue(target.flushed)
        assertTrue(target.closed)
    }

    // The data loss this prevents: the document the user chose to replace must
    // not be touched by a save that fails before all of it has arrived.
    @Test
    fun anAbortedSaveNeverOpensTheTarget() {
        val (id, file) = openOnFile()
        SaveStreams.write(id, byteArrayOf(1))

        assertFalse(SaveStreams.abort(id)!!.isNewDocument)

        assertFalse(file.exists())
        assertThrows(IOException::class.java) {
            SaveStreams.close(id) { throw AssertionError("target opened") }
        }
    }

    @Test
    fun aSaveThatCannotOpenItsTargetCanStillBeAborted() {
        val (id, file) = openOnFile()

        assertThrows(IOException::class.java) {
            SaveStreams.close(id) { throw IOException("provider refused") }
        }

        assertNotNull(SaveStreams.abort(id))
        assertFalse(file.exists())
    }

    @Test
    fun saveKeepsTheNameAndMimeType() {
        val (id, _) = openOnFile()
        val session = discard(id)
        assertEquals("a.bin", session.fileName)
        assertEquals("application/octet-stream", session.mimeType)
    }

    @Test
    fun savesAreIndependent() {
        val first = TrackingStream()
        val second = TrackingStream()
        val (firstId, _) = openOnFile()
        val (secondId, _) = openOnFile()
        assertNotEquals(firstId, secondId)

        SaveStreams.write(firstId, byteArrayOf(1))
        SaveStreams.write(secondId, byteArrayOf(2))
        SaveStreams.close(firstId) { first }
        SaveStreams.close(secondId) { second }

        assertArrayEquals(byteArrayOf(1), first.toByteArray())
        assertArrayEquals(byteArrayOf(2), second.toByteArray())
    }

    @Test
    fun unknownIdIsAnError() {
        assertThrows(IOException::class.java) { SaveStreams.write(-1, byteArrayOf(1)) }
        assertThrows(IOException::class.java) { discard(-1) }
    }

    @Test
    fun aClosedSaveCannotBeWrittenTo() {
        val (id, _) = openOnFile()
        discard(id)
        assertThrows(IOException::class.java) { SaveStreams.write(id, byteArrayOf(1)) }
    }

    @Test
    fun abortClosesWithoutFlushingAndForgetsTheSave() {
        val stream = TrackingStream()
        val id = open(stream)
        SaveStreams.write(id, byteArrayOf(1))

        assertNotNull(SaveStreams.abort(id))

        assertTrue(stream.closed)
        assertTrue(!stream.flushed)
        assertNull(SaveStreams.abort(id))
    }

    @Test
    fun abortSurvivesAStreamThatFailsToClose() {
        val stream = object : OutputStream() {
            override fun write(b: Int) {}
            override fun close() {
                throw IOException("provider close failed")
            }
        }
        val id = open(stream)
        assertNotNull(SaveStreams.abort(id))
    }

    @Test
    fun writeErrorsReachTheCaller() {
        val stream = object : OutputStream() {
            override fun write(b: Int) {
                throw IOException("provider write failed")
            }
        }
        val id = open(stream)
        assertThrows(IOException::class.java) { SaveStreams.write(id, byteArrayOf(1)) }
        SaveStreams.abort(id)
    }
}
