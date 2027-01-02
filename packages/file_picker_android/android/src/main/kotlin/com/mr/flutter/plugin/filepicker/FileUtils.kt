package com.mr.flutter.plugin.filepicker

import android.app.Activity
import android.content.Context
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Parcelable
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.util.Log
import android.webkit.MimeTypeMap
import androidx.core.net.toUri
import com.mr.flutter.plugin.filepicker.FilePickerDelegate.Companion.REQUEST_CODE
import com.mr.flutter.plugin.filepicker.FilePickerDelegate.Companion.SAVE_FILE_CODE
import com.mr.flutter.plugin.filepicker.FilePickerDelegate.Companion.finishWithAlreadyActiveError
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.io.ByteArrayInputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.net.URLConnection
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object FileUtils {
    private const val TAG = "FilePickerUtils"
    private const val MAX_RENAME_ATTEMPTS = 20
    // On Android, the CSV mime type from getMimeTypeFromExtension() returns
    // "text/comma-separated-values" which is non-standard and doesn't filter
    // CSV files in Google Drive.
    // (see https://developer.mozilla.org/en-US/docs/Web/HTTP/Basics_of_HTTP/MIME_types/Common_types)
    // (see https://android.googlesource.com/platform/frameworks/base/+/61ae88e/core/java/android/webkit/MimeTypeMap.java#439)
    private const val CSV_EXTENSION = "csv"
    private const val CSV_MIME_TYPE = "text/csv"
    // Fallback MIME type used when neither the file name extension nor
    // content sniffing can determine a type, matching the value used by
    // most content-detection libraries for
    // unrecognized binary content.
    private const val DEFAULT_MIME_TYPE = "application/octet-stream"
    // Maximum dimension (width or height) allowed when decoding an image for
    // compression. Images larger than this are subsampled via
    // BitmapFactory.Options.inSampleSize to avoid excessive memory usage
    // (see https://developer.android.com/topic/performance/graphics/load-bitmap).
    // 4096 matches the common GPU texture size limit, so regular photos are
    // decoded at full resolution and only unusually large images are downscaled.
    private const val MAX_COMPRESSED_IMAGE_DIMENSION = 4096

    fun FilePickerDelegate.processFiles(
        activity: Activity,
        data: Intent?,
        compressionQuality: Int,
        type: String,
        androidSafOptions: java.util.HashMap<*, *>?
    ) {
        CoroutineScope(Dispatchers.IO).launch {
            if (data == null) {
                finishWithError("unknown_activity", "Unknown activity error, please fill an issue.")
                return@launch
            }

            val safOptions = SafOptions.from(androidSafOptions)
            val isReadWrite = safOptions.readWrite
            val hasSafOptions = safOptions.requested
            val copiesToCache = safOptions.copiesToCache

            fun maybeTakePersistableUriPermission(uri: Uri) {
                 if (safOptions.persistsGrant) {
                     try {
                         val flags = if (isReadWrite) {
                            android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION or android.content.Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                         } else {
                            android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION
                         }
                         activity.contentResolver.takePersistableUriPermission(uri, flags)
                     } catch (e: SecurityException) {
                         Log.e(TAG, "Failed to take persistable URI permission for $uri", e)
                     }
                 }
            }

            fun read(uri: Uri?, compresses: Boolean): FileInfo {
                requireNotNull(uri) { "The picker gave no URI for this item." }
                val source = if (compresses) processUri(activity, uri, compressionQuality) else uri
                return openFileStream(activity, source, hasSafOptions, isReadWrite, copiesToCache)
            }

            fun failure(index: Int, uri: Uri?, error: Exception): PickedFiles.Failure {
                Log.e(TAG, "Failed to read picked file #$index: $uri", error)
                return PickedFiles.Failure(index, uri?.let { getFileName(it, activity) }, uri?.toString(), error)
            }

            // The grants are persisted only once every item was read: a pick
            // that fails returns none of the files it did read, so the app
            // could never release their grants.
            fun pick(uris: List<Uri?>, compresses: Boolean) {
                val outcome = PickedFiles.of(uris, { read(it, compresses) }, ::failure)
                if (outcome.failures.isEmpty()) uris.forEach { it?.let(::maybeTakePersistableUriPermission) }
                finishPick(outcome)
            }

            try {
                when {
                    data.clipData != null -> {
                        val clip = data.clipData!!
                        pick((0 until clip.itemCount).map { clip.getItemAt(it).uri }, compresses = true)
                    }

                    data.data != null -> {
                        if (type == "dir") {
                            var uri = processUri(activity, data.data!!, compressionQuality)
                            maybeTakePersistableUriPermission(data.data!!)
                            if (androidSafOptions != null) {
                                finishWithSuccess(data.data!!.toString())
                            } else {
                                uri = DocumentsContract.buildDocumentUriUsingTree(
                                    uri,
                                    DocumentsContract.getTreeDocumentId(uri)
                                )
                                val dirPath = getFullPathFromTreeUri(uri, activity)
                                if (dirPath != null) {
                                    finishWithSuccess(dirPath)
                                } else {
                                    finishWithError("unknown_path", "Failed to retrieve directory path.")
                                }
                            }
                        } else {
                            pick(listOf(data.data!!), compresses = true)
                        }
                    }

                    // Samsung Gallery answers the "multi-pick" extra with
                    // "selectedItems" (#846). Those items have never been
                    // compressed. One that is not a URI is a failure of its own.
                    data.extras?.containsKey("selectedItems") == true -> pick(
                        getSelectedItems(data.extras!!).orEmpty().map { it as? Uri },
                        compresses = false
                    )

                    else -> finishWithError(
                        "unknown_activity",
                        "Unknown activity error, please fill an issue."
                    )
                }
            } catch (oom: OutOfMemoryError) {
                Log.e(TAG, "Out of memory while processing selected files.", oom)
                finishWithError(
                    "out_of_memory",
                    "Selected files are too large to process."
                )
            } catch (e: Exception) {
                Log.e(TAG, "Failed to process the picked files.", e)
                finishWithError("file_picker_error", e.message ?: "Unknown error")
            }
        }
    }

    fun writeBytesData(
        context: Context,
        uri: Uri,
        bytes: ByteArray?
    ): Uri {
        val data = bytes ?: throw IOException("No file bytes were provided to the save operation.")
        SaveFileWriter.write(DocumentStream.open(context.contentResolver, uri), data)
        return uri
    }

    /**
     * Answers a pick with its files or, when any picked item could not be
     * read, fails it with `load_failed`, the code iOS uses: its message names
     * each such item and why, and its details list them as
     * [PickedFiles.Failure] maps. The copies made of the items that were read
     * are deleted then, since the app is never told where they are.
     */
    internal fun FilePickerDelegate.finishPick(outcome: PickedFiles.Outcome) {
        if (outcome.failures.isEmpty()) return handleFileResult(outcome.files)
        outcome.files.forEach { file -> file.path?.let { PickerPaths.discardCachedFile(activity.cacheDir, it) } }
        finishWithError("load_failed", outcome.message, outcome.details)
    }

    private fun FilePickerDelegate.handleFileResult(files: List<FileInfo>) {
        if (files.isNotEmpty()) {
            finishWithSuccess(files)
        } else {
            finishWithError("unknown_path", "Failed to retrieve path.")
        }
    }

    /**
     * Creates and launches an intent for the given file type.
     *
     * This method is responsible for creating the appropriate intent based on the type of file
     * that is requested to be picked.
     *
     * This may be either a directory, a regular file, or a gallery pick.
     */
    fun FilePickerDelegate.startFileExplorer() {
        val intent: Intent

        // Every pick sets a type, but answer instead of leaving the Dart call
        // waiting forever if one ever does not.
        if (type == null) {
            finishWithError("invalid_type", "No file type was given for the pick.")
            return
        }

        if (type == "dir") {
            intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        } else {
            intent = when (type) {
                "image/*" -> Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = this@startFileExplorer.type
                    if (!allowedExtensions.isNullOrEmpty()) {
                        putExtra(Intent.EXTRA_MIME_TYPES, allowedExtensions!!.toTypedArray())
                    }
                }
                "audio/*" -> Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = this@startFileExplorer.type
                    addCategory(Intent.CATEGORY_OPENABLE)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val authority = "com.android.providers.media.documents"
                        val audioRootUri = DocumentsContract.buildRootUri(authority, "audio_root")
                        putExtra(DocumentsContract.EXTRA_INITIAL_URI, audioRootUri)
                    }
                }
                "video/*" -> Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = this@startFileExplorer.type
                    addCategory(Intent.CATEGORY_OPENABLE)
                }
                "media" -> Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = "*/*"
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/*", "video/*", "audio/*"))
                    addCategory(Intent.CATEGORY_OPENABLE)
                }
                else -> Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = this@startFileExplorer.type
                    if (!allowedExtensions.isNullOrEmpty()) {
                        putExtra(Intent.EXTRA_MIME_TYPES, allowedExtensions!!.toTypedArray())
                    } else {
                        putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(type))
                    }
                }
            }.apply {
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, isMultipleSelection)
                putExtra("multi-pick", isMultipleSelection)
            }
        }
        launchFileExplorer(intent, REQUEST_CODE)
    }

    /**
     * Called by the plugin to start a new file explorer activity.
     *
     * @param type The file types that will be selectable.
     * @param isMultipleSelection Whether multiple files can be selected.
     * @param allowedExtensions The allowed file extensions for custom file types.
     * @param compressionQuality The compression quality for images.
     * @param result The MethodChannel result to send the file picking result to.
     */
    fun FilePickerDelegate?.startFileExplorer(
        type: String?,
        isMultipleSelection: Boolean?,
        allowedExtensions: ArrayList<String>,
        compressionQuality: Int? = 0,
        androidSafOptions: java.util.HashMap<*, *>?,
        result: MethodChannel.Result
    ) {
        if (this?.setPendingMethodCallResult(result) == false) {
            finishWithAlreadyActiveError(result)
            return
        }
        this?.type = type
        if (isMultipleSelection != null) {
            this?.isMultipleSelection = isMultipleSelection
        }
        this?.allowedExtensions = allowedExtensions
        if (compressionQuality != null) {
            this?.compressionQuality = compressionQuality
        }
        this?.androidSafOptions = androidSafOptions

        // Persist the request so its result can still be delivered through
        // retrieveLostData if Android destroys the activity while the picker
        // is open. Directory picks are not recoverable.
        this?.let { delegate ->
            val context = delegate.activity.applicationContext
            if (type != null && type != "dir") {
                LostDataStore.saveRequest(
                    context,
                    LostDataStore.PendingRequest(
                        type,
                        delegate.compressionQuality,
                        androidSafOptions
                    )
                )
            } else {
                LostDataStore.clearRequest(context)
            }
        }

        this?.startFileExplorer()
    }

    fun getFileExtension(bytes: ByteArray?): String {
        val mimeType = guessMimeTypeFromBytes(bytes) ?: DEFAULT_MIME_TYPE
        return MimeTypeMap.getSingleton().getExtensionFromMimeType(mimeType)
            ?: mimeType.substringAfter("/")
    }

    private fun getMimeTypeForBytes(fileName: String?, bytes: ByteArray?): String {
        val extension = fileName?.substringAfterLast('.', "")
        if (!extension.isNullOrEmpty()) {
            if (extension.equals(CSV_EXTENSION, ignoreCase = true)) {
                return CSV_MIME_TYPE
            }
            MimeTypeMap.getSingleton()
                .getMimeTypeFromExtension(FileExtension.normalize(extension))
                ?.let { return it }

            // The extension is unknown to the device's MimeTypeMap (e.g. a
            // niche format like .gpx). Falling through to content sniffing
            // here would sniff the underlying format rather than the
            // extension, e.g. a .gpx file is valid XML and sniffs as
            // text/xml, whose own registered default extension is .xml, not
            // .gpx. The system's "create document" picker honors that
            // declared type and "corrects" the suggested file name by
            // appending its own extension, corrupting the one the caller
            // asked for. A wildcard type has no default extension of its
            // own, so the picker leaves the requested name alone.
            return "*/*"
        }

        val detectedType = guessMimeTypeFromBytes(bytes)
        return if (detectedType == null || detectedType == "text/plain") {
            "*/*"
        } else {
            detectedType
        }
    }

    // Sniffs [bytes] for a MIME type using URLConnection's built-in magic-number
    // detection. This is a best-effort fallback for when the file name has no
    // usable extension.
    private fun guessMimeTypeFromBytes(bytes: ByteArray?): String? {
        if (bytes == null || bytes.isEmpty()) {
            return null
        }
        return try {
            ByteArrayInputStream(bytes).use { URLConnection.guessContentTypeFromStream(it) }
        } catch (e: IOException) {
            null
        }
    }

    fun FilePickerDelegate.saveFile(
        fileName: String?,
        type: String?,
        initialDirectory: String?,
        bytes: ByteArray?,
        result: MethodChannel.Result,
        asStream: Boolean = false
    ) {
        if (!this.setPendingMethodCallResult(result)) {
            finishWithAlreadyActiveError(result)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
        intent.addCategory(Intent.CATEGORY_OPENABLE)
        if (!fileName.isNullOrEmpty()) {
            intent.putExtra(Intent.EXTRA_TITLE, fileName)
        }
        this.bytes = bytes
        this.saveFileName = fileName
        this.saveAsStream = asStream
        if ("dir" != type) {
            try {
                intent.type = getMimeTypeForBytes(fileName = fileName, bytes = bytes)
                this.saveMimeType = intent.type
            } catch (t: Throwable) {
                intent.type = "*/*"
                this.saveMimeType = intent.type
                Log.e(
                    FilePickerDelegate.TAG,
                    "Failed to detect mime type. $t"
                )
            }
        }
        if (!initialDirectory.isNullOrEmpty()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                intent.putExtra(DocumentsContract.EXTRA_INITIAL_URI, initialDirectory.toUri())
            }
        }
        launchFileExplorer(intent, SAVE_FILE_CODE)
    }

    /**
     * Starts [intent], or fails with `explorer_not_found` when no app on the
     * device can handle it.
     *
     * Asking `resolveActivity()` first is not reliable: since Android 11 it
     * only sees the apps this app is allowed to see, and some devices hide the
     * system documents picker from it even though it can be launched (#2282).
     * Starting the activity does not depend on that visibility, so the
     * activity is started directly and only a real absence of a handler is
     * reported, as Android recommends.
     */
    private fun FilePickerDelegate.launchFileExplorer(intent: Intent, requestCode: Int) {
        try {
            activity.startActivityForResult(intent, requestCode)
        } catch (e: ActivityNotFoundException) {
            Log.e(
                FilePickerDelegate.TAG,
                "Can't find a valid activity to handle the request. Make sure you've a file explorer installed.",
                e
            )
            finishWithError("explorer_not_found", "Can't find a valid activity to handle the request. Make sure you have a file explorer installed.")
        }
    }

    fun maybeRenameGenericMimeDuplicate(
        context: Context,
        uri: Uri,
        originalFileName: String?,
        mimeType: String?
    ): Uri {
        if (originalFileName.isNullOrBlank()) {
            return uri
        }

        val extension = originalFileName.substringAfterLast('.', "")
        if (extension.isBlank()) {
            return uri
        }

        val currentName = getFileName(uri, context) ?: return uri
        val (baseName, suffix) = SavedFileName.baseNameAndSuffix(currentName, extension)

        var finalUri = uri
        var success = false
        var currentSuffix = suffix ?: 0
        var attempts = 0

        while (!success && attempts < MAX_RENAME_ATTEMPTS) {
            val targetName = when {
                currentSuffix > 0 -> "$baseName ($currentSuffix).$extension"
                else -> "$baseName.$extension"
            }

            if (targetName == currentName && attempts == 0) {
                return uri
            }

            try {
                val newUri = DocumentsContract.renameDocument(context.contentResolver, finalUri, targetName)
                if (newUri != null) {
                    val actualName = getFileName(newUri, context)
                    if (actualName == targetName) {
                        finalUri = newUri
                        success = true
                    } else {
                        // The provider likely auto-suffixed because targetName exists (e.g., "file (1).ext" -> "file (1) (1).ext").
                        // Update finalUri and increment our suffix to try to find a "clean" one ourselves.
                        finalUri = newUri
                        currentSuffix++
                        attempts++
                    }
                } else {
                    currentSuffix++
                    attempts++
                }
            } catch (ex: Exception) {
                currentSuffix++
                attempts++
                if (attempts >= MAX_RENAME_ATTEMPTS) {
                    Log.w(
                        TAG,
                        "Failed to normalize saved document name from '$currentName' to '$targetName' after $MAX_RENAME_ATTEMPTS attempts. MIME=$mimeType, error=$ex"
                    )
                }
            }
        }

        return finalUri
    }

    private fun processUri(activity: Activity, uri: Uri, compressionQuality: Int): Uri {
        return if (compressionQuality > 0 && isImage(activity.applicationContext, uri)) {
            compressImage(uri, compressionQuality, activity.applicationContext)
        } else {
            uri
        }
    }

    @Suppress("deprecation")
    private fun getSelectedItems(bundle: Bundle): ArrayList<Parcelable>? {
        if (Build.VERSION.SDK_INT >= 33) {
            return bundle.getParcelableArrayList("selectedItems", Parcelable::class.java)
        }

        return bundle.getParcelableArrayList("selectedItems")
    }

    /**
     * The MIME types a custom pick is filtered by.
     *
     * The [mimeTypes] from `FilePickerAndroidOptions.mimeTypes` are used
     * as-is, if they are provided. Otherwise [allowedExtensions] is used to
     * resolve MIME types, via [getMimeTypes].
     *
     * Passing [mimeTypes] is the way to filter by an extension Android has no
     * MIME type for (#2333).
     */
    fun resolveMimeFilter(
        mimeTypes: List<String>?,
        allowedExtensions: List<String>?,
        lookup: (String) -> String? = { MimeTypeMap.getSingleton().getMimeTypeFromExtension(it) }
    ): ArrayList<String> {
        val explicit = mimeTypes.orEmpty().distinct()
        if (explicit.isNotEmpty()) {
            return ArrayList(explicit)
        }
        return getMimeTypes(allowedExtensions, lookup)
    }

    fun getMimeTypes(
        allowedExtensions: List<String>?,
        lookup: (String) -> String? = { MimeTypeMap.getSingleton().getMimeTypeFromExtension(it) }
    ): ArrayList<String> {
        if (allowedExtensions.isNullOrEmpty()) {
            return ArrayList(listOf("*/*"))
        }

        val mimes = ArrayList<String>()

        for (allowedExtension in allowedExtensions) {
            val extension = FileExtension.normalize(allowedExtension)
            val mime = lookup(extension)
            if (mime == null) {
                throw IllegalArgumentException(
                    "Android has no MIME type for extension '$allowedExtension'. " +
                            "Pass its MIME type in FilePickerAndroidOptions.mimeTypes, or use FileType.any " +
                            "without allowedExtensions and validate the selected files in your app."
                )
            }

            mimes.add(mime)
            if (extension == CSV_EXTENSION) {
                // Add the standard CSV mime type.
                mimes.add(CSV_MIME_TYPE)
            }
        }

        return mimes
    }

    /**
     * The size the provider reports for [uri], or null when it reports none:
     * 0 would say the file is known to be empty.
     * Read as a `Long`: a video of 2 GB or more overflows an `Int`.
     */
    @JvmStatic
    fun getFileSize(uri: Uri, context: Context): Long? {
        try {
            context.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.SIZE),
                null,
                null,
                null
            ).use { cursor ->
                cursor?.let {
                    if (it.moveToFirst()) {
                        val column = it.getColumnIndexOrThrow(OpenableColumns.SIZE)
                        if (!it.isNull(column)) {
                            return it.getLong(column)
                        }
                    }
                }
            }
        } catch (ex: Exception) {
            Log.e(TAG, "Failed to read file size: $ex")
        }
        return null
    }

    @JvmStatic
    fun getFileName(uri: Uri, context: Context): String? {
        var result: String? = null

        try {
            if (uri.scheme == "content") {
                context.contentResolver.query(
                    uri,
                    arrayOf(OpenableColumns.DISPLAY_NAME),
                    null,
                    null,
                    null
                ).use { cursor ->
                    if (cursor != null && cursor.moveToFirst()) {
                        result =
                            cursor.getString(cursor.getColumnIndexOrThrow(OpenableColumns.DISPLAY_NAME))
                    }
                }
            }
            if (result == null) {
                result = uri.path?.substringAfterLast('/')
            }
        } catch (ex: Exception) {
            Log.e(
                TAG,
                "Failed to handle file name: $ex"
            )
        }

        return result
    }

    @JvmStatic
    fun isImage(context: Context, uri: Uri): Boolean {
        val extension = getFileExtension(context, uri) ?: return false

        return extension.contentEquals("jpg") || extension.contentEquals("jpeg")
                || extension.contentEquals("png") || extension.contentEquals("webp")
                || extension.contentEquals("heic") || extension.contentEquals("heif")
    }

    private fun getFileExtension(context: Context, uri: Uri): String? {
        val contentResolver = context.contentResolver
        val mimeType = contentResolver.getType(uri)
        return MimeTypeMap.getSingleton().getExtensionFromMimeType(mimeType)
    }

    private fun getCompressFormat(context: Context, uri: Uri): Bitmap.CompressFormat {
        val format = getFileExtension(context, uri)
        return when (format?.uppercase(Locale.ROOT)) {
            "PNG" -> Bitmap.CompressFormat.PNG
            "WEBP" -> Bitmap.CompressFormat.WEBP
            else -> Bitmap.CompressFormat.JPEG
        }
    }

    private fun getCompressFormatBasedFileExtension(format: Bitmap.CompressFormat): String {
        return when (format) {
            Bitmap.CompressFormat.PNG -> "png"
            Bitmap.CompressFormat.WEBP -> "webp"
            else -> "jpeg"
        }
    }

    @JvmStatic
    fun compressImage(originalImageUri: Uri, compressionQuality: Int, context: Context): Uri {
        // First pass: decode only the image bounds so a subsampling factor
        // can be computed without loading the full bitmap into memory.
        val boundsOptions = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        val boundsStream = context.contentResolver.openInputStream(originalImageUri)
            ?: throw IOException("Cannot open selected image: $originalImageUri")
        boundsStream.use { BitmapFactory.decodeStream(it, null, boundsOptions) }

        val decodeOptions = BitmapFactory.Options().apply {
            inSampleSize = calculateInSampleSize(
                boundsOptions,
                MAX_COMPRESSED_IMAGE_DIMENSION,
                MAX_COMPRESSED_IMAGE_DIMENSION
            )
        }

        val imageStream = context.contentResolver.openInputStream(originalImageUri)
            ?: throw IOException("Cannot reopen selected image: $originalImageUri")
        return imageStream.use { input ->
            val bitmap = BitmapFactory.decodeStream(input, null, decodeOptions)
                ?: throw IOException("Failed to decode image: $originalImageUri")
            try {
                val format = getCompressFormat(context, originalImageUri)
                val compressedFile = createImageFile(context, format)
                CompressedBitmapWriter.write(compressedFile) { output ->
                    bitmap.compress(format, compressionQuality, output)
                }
                Uri.fromFile(compressedFile)
            } finally {
                // Bitmap pixel storage can be many tens of MB; release it
                // promptly rather than retaining it until a later GC.
                bitmap.recycle()
            }
        }
    }

    /**
     * Calculates the largest power-of-two [BitmapFactory.Options.inSampleSize]
     * that keeps both dimensions at least as large as the requested size, as
     * recommended by https://developer.android.com/topic/performance/graphics/load-bitmap.
     */
    private fun calculateInSampleSize(
        options: BitmapFactory.Options,
        reqWidth: Int,
        reqHeight: Int
    ): Int {
        val height = options.outHeight
        val width = options.outWidth
        var inSampleSize = 1
        if (height > reqHeight || width > reqWidth) {
            val halfHeight = height / 2
            val halfWidth = width / 2
            while (halfHeight / inSampleSize >= reqHeight && halfWidth / inSampleSize >= reqWidth) {
                inSampleSize *= 2
            }
        }
        return inSampleSize
    }

    @Throws(IOException::class)
    private fun createImageFile(context: Context, compressFormat: Bitmap.CompressFormat): File {
        val timeStamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.ROOT).format(Date())
        val imageFileName = "IMAGE_" + timeStamp + "_"
        val storageDir = File(context.cacheDir, "file_picker").apply { mkdirs() }
        return File.createTempFile(imageFileName, "." + getCompressFormatBasedFileExtension(compressFormat), storageDir)
    }

    /**
     * @param uri The Uri to check.
     * @return Whether the Uri authority is DownloadsProvider.
     */
    private fun isDownloadsDocument(uri: Uri): Boolean {
        return uri.authority == "com.android.providers.downloads.documents"
    }

    @JvmStatic
    fun clearCache(context: Context): Boolean {
        try {
            val cacheDir = File(context.cacheDir.toString() + "/file_picker/")
            recursiveDeleteFile(cacheDir)
        } catch (ex: Exception) {
            Log.e(
                TAG,
                "There was an error while clearing cached files: $ex"
            )
            return false
        }
        return true
    }

    /**
     * Describes the picked document at [uri]. When [copiesToCache] is false, a
     * content URI is handed back as it is, without being opened, so a
     * document that cannot be read is not detected. Anything else is copied
     * into the cache, and whatever kept the copy from being made is thrown.
     */
    @JvmStatic
    fun openFileStream(
        context: Context,
        uri: Uri,
        hasSafOptions: Boolean = false,
        isReadWrite: Boolean = false,
        copiesToCache: Boolean = true
    ): FileInfo {
        val fileInfo = FileInfo.Builder()
        val fileName = getFileName(uri, context)

        // Only a content URI can be handed back as it is; anything else (a
        // compressed image is a file URI already) keeps the cached copy.
        if (!copiesToCache && uri.scheme == "content") {
            fileInfo
                .withPath(uri.toString())
                .withName(fileName)
                .withUri(uri)
                .withSize(getFileSize(uri, context))

            if (hasSafOptions) {
                val safHandleMap = java.util.HashMap<String, Any>()
                safHandleMap["uri"] = uri.toString()
                safHandleMap["access"] = if (isReadWrite) "readWrite" else "readOnly"
                fileInfo.withSafHandle(safHandleMap)
            }

            return fileInfo.build()
        }
        val file = PickerPaths.uniqueCachedFile(context.cacheDir, fileName)
        val path = file.path

        try {
            file.parentFile?.mkdirs()
            val input = context.contentResolver.openInputStream(uri)
                ?: throw IOException("The selected document cannot be opened: $uri")
            input.use { source ->
                FileOutputStream(file).use { output ->
                    source.copyTo(output, bufferSize = 64 * 1024)
                    output.fd.sync()
                }
            }
        } catch (e: Exception) {
            // A failed copy must never be reused as a valid cached document.
            PickerPaths.discardCachedFile(context.cacheDir, path)
            throw e
        }

        fileInfo
            .withPath(path)
            .withName(fileName)
            .withUri(uri)
            .withSize(file.length())

        if (hasSafOptions) {
            val safHandleMap = java.util.HashMap<String, Any>()
            safHandleMap["uri"] = uri.toString()
            safHandleMap["access"] = if (isReadWrite) "readWrite" else "readOnly"
            fileInfo.withSafHandle(safHandleMap)
        }

        return fileInfo.build()
    }

    @JvmStatic
    fun getFullPathFromTreeUri(treeUri: Uri?, context: Context): String? {
        if (treeUri == null) {
            return null
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            if (isDownloadsDocument(treeUri)) {
                val docId = DocumentsContract.getDocumentId(treeUri)
                val extPath =
                    Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS).path
                if (docId == "downloads") {
                    return extPath
                } else if (docId.matches("^ms[df]:.*".toRegex())) {
                    // Handle "msf:" (Media Store File) and "msd:" (Media Store Directory) prefixes.
                    // These are commonly seen on Android 10+ (API 29+) when selecting files from the
                    // "Downloads" category in the system picker.
                    // Note that this does not happen on all devices.
                    // Example URI: content://com.android.providers.downloads.documents/document/msf:1000000033
                    val fileName = getFileName(treeUri, context)
                    return "$extPath/$fileName"
                } else if (docId.startsWith("raw:")) {
                    return docId.split(":".toRegex()).dropLastWhile { it.isEmpty() }
                        .toTypedArray()[1]
                }
                return null
            }
        }

        return PickerPaths.directoryPath(
            DocumentsContract.getTreeDocumentId(treeUri),
            Environment.getExternalStorageDirectory().toString()
        )
    }

    private fun recursiveDeleteFile(file: File?) {
        if (file == null || !file.exists()) {
            return
        }

        if (file.listFiles() != null && file.isDirectory) {
            for (child in file.listFiles().orEmpty()) {
                recursiveDeleteFile(child)
            }
        }

        file.delete()
    }
}
