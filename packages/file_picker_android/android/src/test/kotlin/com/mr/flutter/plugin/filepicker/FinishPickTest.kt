package com.mr.flutter.plugin.filepicker

import android.app.Activity
import android.content.ContentResolver
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException
import java.io.InputStream
import java.nio.file.Files
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.mockito.ArgumentCaptor
import org.mockito.ArgumentMatchers.anyInt
import org.mockito.ArgumentMatchers.anyString
import org.mockito.ArgumentMatchers.eq
import org.mockito.Mockito.RETURNS_SELF
import org.mockito.Mockito.`when`
import org.mockito.Mockito.mock
import org.mockito.Mockito.verify
import org.mockito.Mockito.verifyNoInteractions

/**
 * What a pick answers once its items were read: from a [PickedFiles.Outcome]
 * to the method channel, or to the store of a pick whose activity was lost;
 * and what a copy that fails leaves behind.
 */
class FinishPickTest {
    private val cacheDir: File = Files.createTempDirectory("cache").toFile()
    private val editor = mock(SharedPreferences.Editor::class.java, RETURNS_SELF)
    private val prefs = mock(SharedPreferences::class.java)
    private val context = mock(Context::class.java)
    private val activity = mock(Activity::class.java)
    private val result = mock(MethodChannel.Result::class.java)

    private val unreadable = PickedFiles.Failure(1, "b.pdf", "content://docs/b", FileNotFoundException("gone"))

    @Before
    fun setUp() {
        `when`(prefs.edit()).thenReturn(editor)
        `when`(context.getSharedPreferences(anyString(), anyInt())).thenReturn(prefs)
        `when`(context.cacheDir).thenReturn(cacheDir)
        `when`(activity.applicationContext).thenReturn(context)
        `when`(activity.cacheDir).thenReturn(cacheDir)
    }

    @After
    fun tearDown() {
        // The store is process wide: end a restore a failed test left open.
        if (LostDataStore.isRestoring) LostDataStore.finishRestore(context, null)
        cacheDir.deleteRecursively()
    }

    /** A file copied into the cache, as a pick that read it leaves it. */
    private fun cachedCopy(name: String): FileInfo {
        val copy = PickerPaths.uniqueCachedFile(cacheDir, name)
        copy.parentFile!!.mkdirs()
        copy.writeText("x")
        return FileInfo.Builder().withName(name).withPath(copy.path).build()
    }

    private fun FilePickerDelegate.finish(outcome: PickedFiles.Outcome) = with(FileUtils) { finishPick(outcome) }

    @Test
    fun aPickThatWasReadAnswersWithItsFiles() {
        val copy = cachedCopy("a.pdf")

        FilePickerDelegate(activity, result).finish(PickedFiles.Outcome(arrayListOf(copy), emptyList()))

        verify(result).success(listOf(copy.toMap()))
        assertTrue(File(copy.path!!).exists())
    }

    @Test
    fun aPickWithAFileThatCannotBeReadFailsNamingItAndDiscardsTheOthers() {
        val copy = cachedCopy("a.pdf")
        val outcome = PickedFiles.Outcome(arrayListOf(copy), listOf(unreadable))

        FilePickerDelegate(activity, result).finish(outcome)

        verify(result).error("unknown_path", outcome.message, outcome.details)
        assertFalse(File(copy.path!!).parentFile!!.exists())
    }

    @Test
    fun aLostPickKeepsWhichFilesCouldNotBeRead() {
        `when`(prefs.getString("pending_request", null))
            .thenReturn(LostDataStore.encodeRequest(LostDataStore.PendingRequest("any", 0, null)))
        assertNotNull(LostDataStore.beginRestore(context))
        val outcome = PickedFiles.Outcome(arrayListOf(), listOf(unreadable))

        FilePickerDelegate(activity).finish(outcome)

        val stored = ArgumentCaptor.forClass(String::class.java)
        verify(editor).putString(eq("lost_result"), stored.capture())
        val restored = LostDataStore.decodeResult(stored.value)!!
        assertEquals("unknown_path", restored["errorCode"])
        assertEquals(outcome.message, restored["errorMessage"])
        val failure = (restored["errorDetails"] as List<*>).single() as Map<*, *>
        assertEquals("b.pdf", failure["name"])
        assertEquals("FileNotFoundException", failure["error"])
        assertFalse(LostDataStore.isRestoring)
        verifyNoInteractions(result)
    }

    // Its reason reaches the pick instead of a log line.
    @Test
    fun aCopyThatFailsThrowsAndLeavesNothingBehind() {
        val resolver = mock(ContentResolver::class.java)
        val uri = mock(Uri::class.java)
        `when`(uri.scheme).thenReturn("content")
        `when`(context.contentResolver).thenReturn(resolver)
        `when`(resolver.openInputStream(uri)).thenReturn(object : InputStream() {
            override fun read(): Int = throw IOException("Connection reset")
        })

        val thrown = assertThrows(IOException::class.java) { FileUtils.openFileStream(context, uri) }

        assertEquals("Connection reset", thrown.message)
        assertEquals(emptyList<File>(), File(cacheDir, "file_picker").listFiles().orEmpty().toList())
    }
}
