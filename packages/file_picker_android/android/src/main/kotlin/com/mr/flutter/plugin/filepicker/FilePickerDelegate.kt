package com.mr.flutter.plugin.filepicker

import java.io.FileOutputStream
import java.io.File
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.mr.flutter.plugin.filepicker.FileUtils.maybeRenameGenericMimeDuplicate
import com.mr.flutter.plugin.filepicker.FileUtils.processFiles
import io.flutter.plugin.common.EventChannel.EventSink
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

class FilePickerDelegate(
    val activity: Activity,
    var pendingResult: MethodChannel.Result? = null
) : ActivityResultListener {

    companion object {
        const val TAG = "FilePickerDelegate"
        const val REQUEST_CODE = 0x4F50
        const val SAVE_FILE_CODE = 0x4F51

        fun finishWithAlreadyActiveError(result: MethodChannel.Result) {
            result.error("already_active", "File picker is already active", null)
        }
    }

    var isMultipleSelection = false
    var type: String? = null
    var compressionQuality = 0
    var allowedExtensions: ArrayList<String>? = null
    var eventSink: EventSink? = null
    var bytes: ByteArray? = null
    var saveFileName: String? = null
    var saveMimeType: String? = null
    /** Whether the pending save writes chunk by chunk, see [SaveStreams]. */
    var saveAsStream = false
    var androidSafOptions: java.util.HashMap<*, *>? = null

    fun setEventHandler(eventSink: EventSink?) {
        this.eventSink = eventSink
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        return when (requestCode) {
            SAVE_FILE_CODE -> handleSaveFileResult(resultCode, data)
            REQUEST_CODE -> {
                // A result with no pending call belongs to a pick whose activity
                // was destroyed while the picker was open.
                val restore = if (pendingResult == null) restoreLostRequest() else null
                if (pendingResult == null && restore == null) {
                    false
                } else {
                    handleFilePickerResult(resultCode, data, restore)
                }
            }
            // Results of activities this plugin did not start, such as
            // those of other plugins, are not ours to answer.
            else -> false
        }
    }

    private fun handleSaveFileResult(resultCode: Int, data: Intent?): Boolean {
        val uri = data?.data
        when (ResultOutcome.of(resultCode, hasData = uri != null)) {
            ResultOutcome.DELIVER -> if (saveAsStream) openSaveStream(uri!!) else saveFile(uri!!)
            ResultOutcome.CANCEL -> finishWithSuccess(null)
            ResultOutcome.FAIL -> finishWithError(
                "unknown_result",
                "The save dialog ended without a location, with result code $resultCode."
            )
        }
        return true
    }

    private fun saveFile(uri: Uri) {
        dispatchEventStatus(true)
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val savedUri = FileUtils.writeBytesData(context = activity, uri, bytes) ?: uri
                val renamedUri = maybeRenameGenericMimeDuplicate(
                    context = activity,
                    uri = savedUri,
                    originalFileName = saveFileName,
                    mimeType = saveMimeType
                )
                Handler(Looper.getMainLooper()).post {
                    finishWithSuccess(renamedUri.path)
                }
            } catch (e: Exception) {
                // Not only IOException: a SecurityException from the provider
                // would otherwise escape the coroutine and crash the app.
                Log.e(TAG, "Error while saving file", e)
                Handler(Looper.getMainLooper()).post {
                    finishWithError("Error while saving file", e.message)
                }
            }
        }
    }

    /**
     * Starts a save to the document the user picked and answers with the id
     * Dart sends its chunks to, see [SaveStreamSession]. The save ends with
     * `closeSaveStream` or `abortSaveStream`.
     */
    private fun openSaveStream(uri: Uri) {
        val fileName = saveFileName
        val mimeType = saveMimeType
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val context = activity.applicationContext
                // A new document is written directly. One the user chose to
                // replace, or of unknown size, is only written at the end, so
                // the chunks go to a temporary file first. Not in the directory
                // clearTemporaryFiles() empties, since that may be called while
                // a save is still receiving them.
                val temporaryFile = if (FileUtils.getFileSize(uri, context) == 0L) {
                    null
                } else {
                    val directory = File(context.cacheDir, "file_picker_save").apply { mkdirs() }
                    File.createTempFile("save", null, directory)
                }
                val stream = temporaryFile?.let { FileOutputStream(it) }
                    ?: DocumentStream.open(context.contentResolver, uri)
                val id = SaveStreams.open(
                    SaveStreamSession(stream, temporaryFile, uri, fileName, mimeType)
                )
                Handler(Looper.getMainLooper()).post { finishWithSuccess(id) }
            } catch (e: Exception) {
                Log.e(TAG, "Error while opening the file to save", e)
                Handler(Looper.getMainLooper()).post {
                    finishWithError("Error while saving file", e.message)
                }
            }
        }
    }

    private fun handleFilePickerResult(
        resultCode: Int,
        data: Intent?,
        restore: LostDataStore.Restore?
    ): Boolean {
        when (ResultOutcome.of(resultCode)) {
            ResultOutcome.DELIVER -> {
                // The status events belong to the call of the pick in progress,
                // not to a restored one.
                if (restore == null) {
                    dispatchEventStatus(true)
                }
                processFiles(
                    activity,
                    data,
                    compressionQuality,
                    type.orEmpty(),
                    androidSafOptions,
                    restore
                )
            }

            ResultOutcome.CANCEL -> finishWithSuccess(null, restore)
            ResultOutcome.FAIL -> finishWithError(
                "unknown_result",
                "The picker ended with result code $resultCode.",
                restore
            )
        }
        return true
    }

    /**
     * Restores the options of a request whose activity was destroyed while the
     * picker was open. Returns `null` when there is nothing to restore.
     */
    private fun restoreLostRequest(): LostDataStore.Restore? {
        val restore = LostDataStore.beginRestore(activity.applicationContext) ?: return null
        type = restore.request.type
        compressionQuality = restore.request.compressionQuality
        androidSafOptions = restore.request.androidSafOptions
        return restore
    }

    fun setPendingMethodCallResult(result: MethodChannel.Result): Boolean {
        return if (pendingResult == null) {
            pendingResult = result
            true
        } else {
            false
        }
    }

    /**
     * Ends the pick in progress with [data]. The result of a restored pick
     * ([restore] is not `null`) goes to LostDataStore and never to the pending
     * call, which belongs to a newer pick.
     */
    fun finishWithSuccess(data: Any?, restore: LostDataStore.Restore? = null) {
        val context = activity.applicationContext
        if (restore != null) {
            val files = (data as? ArrayList<*>)?.filterIsInstance<FileInfo>()
            LostDataStore.finishRestore(context, restore, files)
            return
        }
        dispatchEventStatus(false)
        LostDataStore.clearRequest(context)
        pendingResult?.let {
            // An Int is the id of a save opened for streaming, see [SaveStreams].
            it.success(data?.takeIf { it is String || it is Int }
                ?: (data as? ArrayList<*>)?.mapNotNull { (it as? FileInfo)?.toMap() })
        }
        clearPendingResult()
    }

    fun finishWithError(
        errorCode: String,
        errorMessage: String?,
        restore: LostDataStore.Restore? = null
    ) {
        val context = activity.applicationContext
        if (restore != null) {
            LostDataStore.finishRestoreWithError(context, restore, errorCode, errorMessage)
            return
        }
        dispatchEventStatus(false)
        LostDataStore.clearRequest(context)
        pendingResult?.error(errorCode, errorMessage, null)
        clearPendingResult()
    }

    private fun dispatchEventStatus(status: Boolean) {
        if (eventSink != null && type != "dir") {
            Handler(Looper.getMainLooper()).post { eventSink?.success(status) }
        }
    }

    private fun clearPendingResult() {
        pendingResult = null
        // The delegate outlives each export; release the complete byte payload.
        bytes = null
        saveFileName = null
        saveMimeType = null
        androidSafOptions = null
        saveAsStream = false
    }
}