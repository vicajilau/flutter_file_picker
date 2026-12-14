package com.mr.flutter.plugin.filepicker

import java.io.FileNotFoundException
import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class PickedFilesTest {
    private fun file(name: String) = FileInfo.Builder().withName(name).withPath("/cache/$name").build()

    private fun failure(index: Int, name: String, error: Exception) =
        PickedFiles.Failure(index, name, "content://docs/document/$name", error)

    // `read` stands in for the copy: it throws for the names in [unreadable].
    private fun pick(names: List<String>, unreadable: Map<String, Exception> = emptyMap()) =
        PickedFiles.of(
            names,
            read = { name -> unreadable[name]?.let { throw it } ?: file(name) },
            failure = ::failure
        )

    @Test
    fun filesThatAreAllReadAreAnsweredInPickOrder() {
        val outcome = pick(listOf("a", "b", "c"))

        assertEquals(listOf("a", "b", "c"), outcome.files.map { it.name })
        assertEquals(emptyList<PickedFiles.Failure>(), outcome.failures)
    }

    @Test
    fun aFileThatCannotBeReadIsAFailure() {
        val gone = FileNotFoundException("No such document")

        val outcome = pick(listOf("a", "b", "c"), mapOf("b" to gone))

        assertEquals(listOf(failure(1, "b", gone)), outcome.failures)
        assertEquals(listOf("a", "c"), outcome.files.map { it.name })
        assertEquals(3, outcome.picked)
    }

    // Reading goes on past a failure, so that every file that failed is named.
    @Test
    fun everyFileThatCannotBeReadIsListedInPickOrder() {
        val denied = SecurityException("Permission denied")
        val failed = IOException("Connection reset")

        val outcome = pick(listOf("a", "b", "c"), mapOf("c" to failed, "a" to denied))

        assertEquals(listOf(failure(0, "a", denied), failure(2, "c", failed)), outcome.failures)
    }

    // The caller fails it with unknown_path, "Failed to retrieve path.", and
    // no details, as before.
    @Test
    fun aPickOfNothingIsReadAsNothing() {
        assertEquals(PickedFiles.Outcome(arrayListOf(), emptyList()), pick(emptyList()))
    }

    // The caller answers running out of memory as `out_of_memory` for the
    // whole pick, so it is not taken for one unreadable file.
    @Test
    fun anErrorIsNotTakenForAnUnreadableFile() {
        assertThrows(OutOfMemoryError::class.java) {
            PickedFiles.of(listOf("a"), read = { throw OutOfMemoryError() }, failure = ::failure)
        }
    }

    @Test
    fun aFailureIsSentWithItsPositionNameUriAndCause() {
        val map = failure(1, "b.pdf", FileNotFoundException("No such document")).toMap()

        assertEquals(
            mapOf(
                "index" to 1,
                "name" to "b.pdf",
                "uri" to "content://docs/document/b.pdf",
                "error" to "FileNotFoundException",
                "message" to "No such document"
            ),
            map
        )
    }

    @Test
    fun theMessageSaysHowManyFailedWhichAndWhy() {
        val outcome = PickedFiles.Outcome(
            arrayListOf(),
            listOf(
                failure(0, "a.pdf", FileNotFoundException("No such document")),
                PickedFiles.Failure(1, null, "content://docs/document/9", IOException("Connection reset")),
                PickedFiles.Failure(2, null, null, IllegalArgumentException("No URI"))
            )
        )

        assertEquals(
            "Could not read 3 of 3 picked files: a.pdf (FileNotFoundException: No such document), " +
                "content://docs/document/9 (IOException: Connection reset), " +
                "item 2 (IllegalArgumentException: No URI)",
            outcome.message
        )
        assertEquals(listOf(0, 1, 2), outcome.details.map { it["index"] })
    }

    // How many were picked decides "file" or "files", not how many failed.
    @Test
    fun theMessageCountsThePickedFiles() {
        val failures = listOf(failure(0, "a.pdf", IOException("Disk full")))

        assertEquals(
            "Could not read 1 of 1 picked file: a.pdf (IOException: Disk full)",
            PickedFiles.Outcome(arrayListOf(), failures).message
        )
        assertEquals(
            "Could not read 1 of 3 picked files: a.pdf (IOException: Disk full)",
            PickedFiles.Outcome(arrayListOf(file("b"), file("c")), failures).message
        )
    }
}
