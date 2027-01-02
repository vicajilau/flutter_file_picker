package com.mr.flutter.plugin.filepicker

import android.content.Context
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * Persists the in-flight pick request and its result, so a pick survives
 * Android destroying the activity (or the whole process) while the system
 * picker is open.
 *
 * The request options are stored before the picker opens. When a result
 * arrives with no pending request, the delegate restores those options,
 * processes the files as usual and stores the result here instead of dropping
 * it. Dart later reads it once through `retrieveLostData`.
 */
object LostDataStore {
    private const val PREFS_NAME = "flutter_file_picker_lost_data"
    private const val KEY_REQUEST = "pending_request"
    private const val KEY_RESULT = "lost_result"

    /** The options of a pick request, enough to process its result later. */
    data class PendingRequest(
        val type: String,
        val compressionQuality: Int,
        val androidSafOptions: HashMap<*, *>?
    )

    /**
     * A request being restored. It remembers the pick it belongs to, so its
     * result can be dropped if a newer pick has started since.
     */
    class Restore internal constructor(
        val request: PendingRequest,
        internal val generation: Int
    )

    // Counts the picks started. A restored result is only kept while no newer
    // pick has started, as only the most recent lost pick is kept.
    private var generation = 0

    // How many restored results are being processed, which includes copying
    // the picked files and can take a while.
    private var restoring = 0

    // The retrieveLostData calls that arrived while restoring. They are
    // answered once the restored results have been stored.
    private val waitingResults = mutableListOf<MethodChannel.Result>()

    /**
     * Stores the request of a pick that is starting. A lost result that was
     * never retrieved belongs to an older pick, so it is dropped, as only the
     * most recent lost pick is kept.
     */
    @Synchronized
    fun saveRequest(context: Context, request: PendingRequest) {
        generation++
        prefs(context).edit()
            .putString(KEY_REQUEST, encodeRequest(request))
            .remove(KEY_RESULT)
            .apply()
    }

    fun clearRequest(context: Context) {
        prefs(context).edit().remove(KEY_REQUEST).apply()
    }

    /**
     * Starts restoring the request whose activity was destroyed while the
     * picker was open, or returns `null` if there is none. The request is
     * removed here, so it cannot be mistaken for the one of a newer pick.
     */
    @Synchronized
    fun beginRestore(context: Context): Restore? {
        val request = loadRequest(context) ?: return null
        clearRequest(context)
        restoring++
        return Restore(request, generation)
    }

    /**
     * Stores the files of the restored request, or nothing if the pick was
     * cancelled ([files] is `null`) or a newer pick has started, and finishes
     * restoring.
     */
    @Synchronized
    fun finishRestore(context: Context, restore: Restore, files: List<FileInfo>?) {
        if (files != null && !isSuperseded(restore)) {
            saveFiles(context, files)
        }
        endRestore(context)
    }

    /**
     * Stores the error of the restored request, unless a newer pick has
     * started, and finishes restoring.
     */
    @Synchronized
    fun finishRestoreWithError(
        context: Context,
        restore: Restore,
        code: String,
        message: String?
    ) {
        if (!isSuperseded(restore)) {
            saveError(context, code, message)
        }
        endRestore(context)
    }

    /**
     * Answers [result] with the stored outcome of a lost pick, or `null`.
     * Waits if a restored result is still being processed.
     */
    @Synchronized
    fun retrieve(context: Context, result: MethodChannel.Result) {
        if (restoring > 0) {
            waitingResults.add(result)
        } else {
            result.success(takeResult(context))
        }
    }

    private fun isSuperseded(restore: Restore): Boolean = restore.generation != generation

    private fun endRestore(context: Context) {
        restoring = (restoring - 1).coerceAtLeast(0)
        if (restoring == 0 && waitingResults.isNotEmpty()) {
            // The first call gets the result, which is delivered once.
            val waiting = waitingResults.toList()
            waitingResults.clear()
            waiting.forEach { it.success(takeResult(context)) }
        }
    }

    private fun loadRequest(context: Context): PendingRequest? {
        val raw = prefs(context).getString(KEY_REQUEST, null) ?: return null
        return decodeRequest(raw)
    }

    /** Stores the files of an orphaned pick, replacing any previous one. */
    private fun saveFiles(context: Context, files: List<FileInfo>) {
        storeResult(context, encodeFiles(files.map { it.toMap() }))
    }

    /** Stores the error of an orphaned pick, replacing any previous one. */
    private fun saveError(context: Context, code: String, message: String?) {
        storeResult(context, encodeError(code, message))
    }

    /**
     * Returns the stored result as a map for the method channel, or `null`
     * when there is none, and clears it so it is only delivered once.
     */
    private fun takeResult(context: Context): HashMap<String, Any?>? {
        val prefs = prefs(context)
        val raw = prefs.getString(KEY_RESULT, null) ?: return null
        prefs.edit().remove(KEY_RESULT).apply()
        return decodeResult(raw)
    }

    private fun storeResult(context: Context, raw: String) {
        prefs(context).edit().putString(KEY_RESULT, raw).apply()
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    // The encoding below only needs org.json, so it is unit tested on the JVM.

    internal fun encodeRequest(request: PendingRequest): String = JSONObject()
        .put("type", request.type)
        .put("compressionQuality", request.compressionQuality)
        .put("androidSafOptions", request.androidSafOptions?.let { JSONObject(it) })
        .toString()

    /** Reads a stored request back, or `null` if it is unreadable. */
    internal fun decodeRequest(raw: String): PendingRequest? = try {
        val json = JSONObject(raw)
        PendingRequest(
            type = json.getString("type"),
            compressionQuality = json.optInt("compressionQuality", 0),
            androidSafOptions = json.optJSONObject("androidSafOptions")?.let { toMap(it) }
        )
    } catch (e: Exception) {
        null
    }

    internal fun encodeFiles(files: List<Map<String, Any?>>): String {
        val array = JSONArray()
        files.forEach { array.put(JSONObject(it)) }
        return JSONObject().put("files", array).toString()
    }

    internal fun encodeError(code: String, message: String?): String =
        JSONObject().put("errorCode", code).put("errorMessage", message).toString()

    /** Reads a stored result back as a method channel map, or `null`. */
    internal fun decodeResult(raw: String): HashMap<String, Any?>? = try {
        toMap(JSONObject(raw))
    } catch (e: Exception) {
        null
    }

    private fun toMap(json: JSONObject): HashMap<String, Any?> {
        val map = HashMap<String, Any?>()
        json.keys().forEach { key -> map[key] = fromJson(json.get(key)) }
        return map
    }

    private fun fromJson(value: Any?): Any? = when (value) {
        JSONObject.NULL -> null
        is JSONObject -> toMap(value)
        is JSONArray -> (0 until value.length()).map { fromJson(value.get(it)) }
        else -> value
    }
}
