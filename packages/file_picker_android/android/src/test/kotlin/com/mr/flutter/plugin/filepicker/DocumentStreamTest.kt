package com.mr.flutter.plugin.filepicker

import android.content.ContentResolver
import android.net.Uri
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Test
import org.mockito.Mockito.`when`
import org.mockito.Mockito.mock

class DocumentStreamTest {
    private val uri = mock(Uri::class.java)
    private val resolver = mock(ContentResolver::class.java)

    @Test
    fun theDocumentIsOpenedToBeTruncated() {
        val stream = mock(FileOutputStream::class.java)
        `when`(resolver.openOutputStream(uri, "wt")).thenReturn(stream)

        assertSame(stream, DocumentStream.open(resolver, uri))
    }

    @Test
    fun aProviderWithoutWtIsTruncatedByHand() {
        val file = File.createTempFile("document", null).apply { deleteOnExit() }
        file.writeText("a longer old content")
        `when`(resolver.openOutputStream(uri, "wt")).thenThrow(FileNotFoundException("unsupported mode"))
        // Appending does not truncate on its own, as `w` does not on Android.
        `when`(resolver.openOutputStream(uri, "w")).thenReturn(FileOutputStream(file, true))

        DocumentStream.open(resolver, uri).use { it.write("new".toByteArray()) }

        assertEquals("new", file.readText())
    }

    @Test
    fun aProviderWithNoStreamIsAnError() {
        assertThrows(IOException::class.java) { DocumentStream.open(resolver, uri) }
    }
}
