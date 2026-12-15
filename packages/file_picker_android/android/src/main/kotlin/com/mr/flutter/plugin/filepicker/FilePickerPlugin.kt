package com.mr.flutter.plugin.filepicker

import android.app.Activity
import android.app.Application
import android.os.Bundle
import android.provider.DocumentsContract
import android.util.Log
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import com.mr.flutter.plugin.filepicker.FileUtils.clearCache
import com.mr.flutter.plugin.filepicker.FileUtils.getFileExtension
import com.mr.flutter.plugin.filepicker.FileUtils.resolveMimeFilter
import com.mr.flutter.plugin.filepicker.FileUtils.maybeRenameGenericMimeDuplicate
import com.mr.flutter.plugin.filepicker.FileUtils.saveFile
import com.mr.flutter.plugin.filepicker.FileUtils.startFileExplorer
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.EventChannel.EventSink
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * FilePickerPlugin
 */
class FilePickerPlugin : MethodCallHandler, FlutterPlugin,
    ActivityAware {

    companion object {
        private const val TAG = "FilePicker"
        private const val CHANNEL = "miguelruivo.flutter.plugins.filepicker"
        private const val EVENT_CHANNEL = "miguelruivo.flutter.plugins.filepickerevent"

        private fun resolveType(type: String): String? {
            return when (type) {
                "audio" -> "audio/*"
                "image" -> "image/*"
                "video" -> "video/*"
                "media" -> "media"
                "any", "custom" -> "*/*"
                "dir" -> "dir"
                else -> null
            }
        }
    }

    private inner class LifeCycleObserver
        (private val thisActivity: Activity) : Application.ActivityLifecycleCallbacks,
        DefaultLifecycleObserver {
        override fun onCreate(owner: LifecycleOwner) {
        }

        override fun onStart(owner: LifecycleOwner) {
        }

        override fun onResume(owner: LifecycleOwner) {
        }

        override fun onPause(owner: LifecycleOwner) {
        }

        override fun onStop(owner: LifecycleOwner) {
            this.onActivityStopped(this.thisActivity)
        }

        override fun onDestroy(owner: LifecycleOwner) {
            this.onActivityDestroyed(this.thisActivity)
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {
        }

        override fun onActivityStarted(activity: Activity) {
        }

        override fun onActivityResumed(activity: Activity) {
        }

        override fun onActivityPaused(activity: Activity) {
        }

        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) {
        }

        override fun onActivityDestroyed(activity: Activity) {
            // Use getApplicationContext() to avoid casting failures
            if (this.thisActivity === activity && activity.applicationContext != null) {
                (activity.applicationContext as Application).unregisterActivityLifecycleCallbacks(
                    this
                )
            }
        }

        override fun onActivityStopped(activity: Activity) {
        }
    }

    private var activityBinding: ActivityPluginBinding? = null
    private var delegate: FilePickerDelegate? = null
    private var application: Application? = null
    private var pluginBinding: FlutterPluginBinding? = null

    private var lifecycle: Lifecycle? = null
    private var observer: LifeCycleObserver? = null
    private var activity: Activity? = null
    private var channel: MethodChannel? = null
    private var eventChannel: EventChannel? = null

    override fun onMethodCall(call: MethodCall, rawResult: MethodChannel.Result) {
        if (this.activity == null) {
            rawResult.error(
                "no_activity",
                "file picker plugin requires a foreground activity",
                null
            )
            return
        }

        val result: MethodChannel.Result = MethodResultWrapper(rawResult)
        val arguments = call.arguments as? HashMap<*, *>
        val method = call.method

        when (method) {
            "clear" -> {
                activity?.applicationContext?.let { clearCache(it) }
                result.success(null)
            }

            "retrieveLostData" -> {
                val context = activity?.applicationContext
                if (context == null) {
                    result.success(null)
                } else {
                    LostDataStore.retrieve(context, result)
                }
            }

            "releaseSafGrant" -> {
                val uriStr = arguments?.get("uri") as? String
                if (uriStr == null) {
                  result.success(null)
                  return
                }
                
                try {
                    val uri = android.net.Uri.parse(uriStr)
                    val flags = android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            android.content.Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    activity?.applicationContext?.contentResolver?.releasePersistableUriPermission(uri, flags)
                } catch (e: SecurityException) {
                    // Ignore if we didn't have the permission or it was already released
                    android.util.Log.e(TAG, "Failed to release SAF permission for $uriStr", e)
                }
                result.success(null)
            }

            "save" -> {
                val type = resolveType(arguments?.get("fileType") as String)
                val initialDirectory = arguments?.get("initialDirectory") as String?
                val bytes = arguments?.get("bytes") as ByteArray?
                val fileNameWithoutExtension = "${arguments?.get("fileName")}"
                val fileName =
                    if (fileNameWithoutExtension.isNotEmpty() && !fileNameWithoutExtension.contains(
                            "."
                        )
                    ) "$fileNameWithoutExtension.${getFileExtension(bytes)}" else fileNameWithoutExtension
                delegate?.saveFile(fileName, type, initialDirectory, bytes, result)
            }

            "openSaveStream" -> {
                val type = resolveType(arguments?.get("fileType") as String)
                val initialDirectory = arguments?.get("initialDirectory") as String?
                val fileName = (arguments?.get("fileName") as? String).orEmpty()
                delegate?.saveFile(fileName, type, initialDirectory, null, result, asStream = true)
            }

            "writeSaveStream" -> {
                val id = arguments?.get("id") as? Int
                val bytes = arguments?.get("bytes") as? ByteArray
                if (id == null || bytes == null) {
                    result.error("invalid_arguments", "A save id and the bytes are required.", null)
                } else {
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            SaveStreams.write(id, bytes)
                            result.success(null)
                        } catch (e: Exception) {
                            Log.e(TAG, "Error while writing the file to save", e)
                            result.error("Error while saving file", e.message, null)
                        }
                    }
                }
            }

            "closeSaveStream" -> {
                val id = arguments?.get("id") as? Int
                val context = activity?.applicationContext
                if (id == null || context == null) {
                    result.error("invalid_arguments", "A save id is required.", null)
                } else {
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            val session = SaveStreams.close(id) { target ->
                                DocumentStream.open(context.contentResolver, target)
                            }
                            val saved = maybeRenameGenericMimeDuplicate(
                                context = context,
                                uri = session.target,
                                originalFileName = session.fileName,
                                mimeType = session.mimeType
                            )
                            result.success(saved.toString())
                        } catch (e: Exception) {
                            Log.e(TAG, "Error while closing the file to save", e)
                            result.error("Error while saving file", e.message, null)
                        }
                    }
                }
            }

            "abortSaveStream" -> {
                val id = arguments?.get("id") as? Int
                val context = activity?.applicationContext
                CoroutineScope(Dispatchers.IO).launch {
                    // The document the picker created for this save is
                    // removed. One that already had content is left alone.
                    val session = id?.let { SaveStreams.abort(it) }
                    if (session != null && session.isNewDocument && context != null) {
                        try {
                            DocumentsContract.deleteDocument(context.contentResolver, session.target)
                        } catch (e: Exception) {
                            Log.w(TAG, "Could not remove the document of a failed save", e)
                        }
                    }
                    result.success(null)
                }
            }

            "custom" -> {
                val allowedExtensions = try {
                    resolveMimeFilter(
                        arguments?.get("mimeTypes") as List<String>?,
                        arguments?.get("allowedExtensions") as List<String>?
                    )
                } catch (e: IllegalArgumentException) {
                    result.error("unsupported_extension", e.message, null)
                    return
                }
                val androidSafOptions = arguments?.get("androidSafOptions") as? java.util.HashMap<*, *>
                delegate?.startFileExplorer(
                    resolveType(method),
                    arguments?.get("allowMultipleSelection") as Boolean?,
                    allowedExtensions,
                    arguments?.get("compressionQuality") as Int?,
                    androidSafOptions,
                    result
                )
            }

            else -> {
                val fileType = resolveType(method)
                if (fileType == null) {
                    result.notImplemented()
                    return
                }

                val androidSafOptions = arguments?.get("androidSafOptions") as? java.util.HashMap<*, *>
                delegate?.startFileExplorer(
                    fileType,
                    arguments?.get("allowMultipleSelection") as Boolean?,
                    arrayListOf(),
                    arguments?.get("compressionQuality") as Int?,
                    androidSafOptions,
                    result
                )
            }
        }
    }

    private fun setup(
        messenger: BinaryMessenger,
        application: Application,
        activity: Activity,
        activityBinding: ActivityPluginBinding
    ) {
        this.activity = activity
        this.application = application
        this.delegate = FilePickerDelegate(activity)
        this.channel = MethodChannel(messenger, CHANNEL)
        channel?.setMethodCallHandler(this)
        delegate?.let { it ->
            this.eventChannel = EventChannel(messenger, EVENT_CHANNEL)
            eventChannel?.setStreamHandler(object :
                EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventSink?) {
                    it.setEventHandler(events)
                }

                override fun onCancel(arguments: Any?) {
                    it.setEventHandler(null)
                }
            })
            this.observer = LifeCycleObserver(activity)

            // V2 embedding setup for activity listeners.
            activityBinding.addActivityResultListener(it)
            this.lifecycle = (activityBinding.activity as? LifecycleOwner)?.lifecycle
            observer?.let { it -> lifecycle?.addObserver(it) }
        }
    }

    private fun tearDown() {
        delegate?.let { it ->
            activityBinding?.removeActivityResultListener(it)
        }
        this.activityBinding = null
        observer?.let { it ->
            lifecycle?.removeObserver(it)
            application?.unregisterActivityLifecycleCallbacks(it)
        }
        this.observer = null
        this.lifecycle = null
        eventChannel?.setStreamHandler(null)
        this.eventChannel = null
        delegate?.setEventHandler(null)
        this.delegate = null
        channel?.setMethodCallHandler(null)
        this.channel = null
        this.activity = null
        this.application = null
    }

    override fun onAttachedToEngine(binding: FlutterPluginBinding) {
        this.pluginBinding = binding
    }

    override fun onDetachedFromEngine(binding: FlutterPluginBinding) {
        this.pluginBinding = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.activityBinding = binding
        pluginBinding?.let { it ->
            this.setup(
                it.binaryMessenger,
                it.applicationContext as Application,
                activityBinding!!.activity,
                activityBinding!!
            )
        }
    }

    override fun onDetachedFromActivityForConfigChanges() {
        this.onDetachedFromActivity()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        this.onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivity() {
        this.tearDown()
    }
}
