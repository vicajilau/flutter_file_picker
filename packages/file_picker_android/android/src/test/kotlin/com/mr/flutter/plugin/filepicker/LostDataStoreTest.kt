package com.mr.flutter.plugin.filepicker

import android.content.Context
import android.content.SharedPreferences
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.Mockito.mock
import org.mockito.Mockito.`when`

class LostDataStoreTest {
    @Test
    fun decodeRequestRoundTrip() {
        val request = LostDataStore.PendingRequest(
            type = "image",
            compressionQuality = 50,
            androidSafOptions = hashMapOf("grant" to "lifetime", "access" to "readWrite")
        )

        val restored = LostDataStore.decodeRequest(LostDataStore.encodeRequest(request))

        assertEquals(request, restored)
    }

    @Test
    fun decodeRequestWithoutSafOptionsRoundTrip() {
        val request = LostDataStore.PendingRequest("any", 0, null)

        val restored = LostDataStore.decodeRequest(LostDataStore.encodeRequest(request))

        assertEquals(request, restored)
    }

    @Test
    fun filesRoundTrip() {
        val raw = LostDataStore.encodeFiles(
            listOf(
                mapOf(
                    "path" to "/cache/file_picker/1/a.pdf",
                    "name" to "a.pdf",
                    "size" to 3L,
                    "identifier" to "content://docs/a",
                    "safHandle" to hashMapOf("uri" to "content://docs/a", "access" to "readWrite"),
                ),
            )
        )

        val files = LostDataStore.decodeResult(raw)!!["files"] as List<*>
        val file = files.single() as Map<*, *>

        assertEquals("/cache/file_picker/1/a.pdf", file["path"])
        assertEquals("a.pdf", file["name"])
        assertEquals(3L, (file["size"] as Number).toLong())
        assertEquals(mapOf("uri" to "content://docs/a", "access" to "readWrite"), file["safHandle"])
    }

    @Test
    fun errorRoundTrip() {
        val raw = LostDataStore.encodeError("out_of_memory", "Too large.")

        val result = LostDataStore.decodeResult(raw)!!

        assertEquals("out_of_memory", result["errorCode"])
        assertEquals("Too large.", result["errorMessage"])
    }

    @Test
    fun unreadableRequestIsIgnored() {
        assertNull(LostDataStore.decodeRequest("not json"))
    }

    @Test
    fun unreadableResultIsIgnored() {
        assertNull(LostDataStore.decodeResult("not json"))
    }

    private val request = LostDataStore.PendingRequest("image", 0, null)

    @Test
    fun startingAPickDropsALostResultThatWasNeverRetrieved() {
        val prefs = FakePreferences()
        val context = contextWith(prefs)
        LostDataStore.saveRequest(context, request)
        val restore = LostDataStore.beginRestore(context)!!
        LostDataStore.finishRestoreWithError(context, restore, "load_failed", "an older pick")
        assertTrue(prefs.values.containsKey("lost_result"))

        LostDataStore.saveRequest(context, request)

        assertTrue(!prefs.values.containsKey("lost_result"))
        assertTrue(prefs.values.containsKey("pending_request"))
    }

    @Test
    fun aLostResultStaysUntilAnotherPickStarts() {
        val prefs = FakePreferences()
        val context = contextWith(prefs)
        LostDataStore.saveRequest(context, request)
        val restore = LostDataStore.beginRestore(context)!!

        LostDataStore.finishRestoreWithError(context, restore, "load_failed", "an older pick")

        assertTrue(prefs.values.containsKey("lost_result"))
        assertTrue(!prefs.values.containsKey("pending_request"))
    }

    @Test
    fun beginRestoreTakesTheRequestOutOfTheStore() {
        val prefs = FakePreferences()
        val context = contextWith(prefs)
        LostDataStore.saveRequest(context, request)

        val restore = LostDataStore.beginRestore(context)

        assertEquals(request, restore!!.request)
        assertTrue(!prefs.values.containsKey("pending_request"))
        assertNull(LostDataStore.beginRestore(context))
        LostDataStore.finishRestoreWithError(context, restore, "load_failed", null)
    }

    @Test
    fun aRestoredResultIsDroppedWhenANewerPickStartedMeanwhile() {
        val prefs = FakePreferences()
        val context = contextWith(prefs)
        LostDataStore.saveRequest(context, request)
        val restore = LostDataStore.beginRestore(context)!!
        val newerRequest = LostDataStore.PendingRequest("video", 0, null)

        // A new pick starts while the files of the lost one are being copied.
        LostDataStore.saveRequest(context, newerRequest)
        LostDataStore.finishRestoreWithError(context, restore, "load_failed", "an older pick")

        assertTrue(!prefs.values.containsKey("lost_result"))
        // The request of the newer pick is still there to recover it.
        assertEquals(
            newerRequest,
            LostDataStore.decodeRequest(prefs.values.getValue("pending_request"))
        )
    }

    @Test
    fun aNewerPickKeepsItsResultWhenTheOlderRestoreEndsAfterIt() {
        val prefs = FakePreferences()
        val context = contextWith(prefs)
        LostDataStore.saveRequest(context, request)
        val older = LostDataStore.beginRestore(context)!!
        LostDataStore.saveRequest(context, request)
        val newer = LostDataStore.beginRestore(context)!!

        LostDataStore.finishRestoreWithError(context, newer, "load_failed", "the newer pick")
        LostDataStore.finishRestoreWithError(context, older, "load_failed", "the older pick")

        assertTrue(prefs.values.getValue("lost_result").contains("the newer pick"))
    }

    private fun contextWith(prefs: SharedPreferences): Context {
        val context = mock(Context::class.java)
        `when`(context.getSharedPreferences("flutter_file_picker_lost_data", Context.MODE_PRIVATE))
            .thenReturn(prefs)
        return context
    }

    /** A SharedPreferences that keeps its strings in memory. */
    private class FakePreferences : SharedPreferences {
        val values = mutableMapOf<String, String>()

        override fun getString(key: String, defValue: String?): String? = values[key] ?: defValue

        override fun edit(): SharedPreferences.Editor = object : SharedPreferences.Editor {
            override fun putString(key: String, value: String?) = apply { values[key] = value!! }
            override fun remove(key: String) = apply { values.remove(key) }
            override fun apply() {}
            override fun commit() = true
            override fun putStringSet(key: String, set: MutableSet<String>?) = this
            override fun putInt(key: String, value: Int) = this
            override fun putLong(key: String, value: Long) = this
            override fun putFloat(key: String, value: Float) = this
            override fun putBoolean(key: String, value: Boolean) = this
            override fun clear() = this
        }

        override fun getAll(): MutableMap<String, *> = values
        override fun getStringSet(key: String, defValues: MutableSet<String>?) = defValues
        override fun getInt(key: String, defValue: Int) = defValue
        override fun getLong(key: String, defValue: Long) = defValue
        override fun getFloat(key: String, defValue: Float) = defValue
        override fun getBoolean(key: String, defValue: Boolean) = defValue
        override fun contains(key: String) = values.containsKey(key)
        override fun registerOnSharedPreferenceChangeListener(
            listener: SharedPreferences.OnSharedPreferenceChangeListener
        ) {}
        override fun unregisterOnSharedPreferenceChangeListener(
            listener: SharedPreferences.OnSharedPreferenceChangeListener
        ) {}
    }
}
