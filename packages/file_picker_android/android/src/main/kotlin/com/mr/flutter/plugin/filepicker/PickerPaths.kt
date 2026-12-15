package com.mr.flutter.plugin.filepicker

import java.io.File
import java.util.UUID

/**
 * Builds the file system paths the plugin returns or writes to.
 *
 * Kept free of Android APIs so it can be unit tested on the JVM.
 */
internal object PickerPaths {
    /**
     * The path of the directory behind a tree document id, such as
     * `primary:Documents/Sub` or `1234-5678:Music`, given the primary
     * [externalStorageDirectory].
     */
    fun directoryPath(treeDocumentId: String, externalStorageDirectory: String): String {
        val volumePath = getVolumePath(treeDocumentId, externalStorageDirectory)
        val documentPath = getDocumentPath(treeDocumentId)

        return if (documentPath.isNotEmpty()) {
            if (volumePath.endsWith(documentPath)) {
                volumePath
            } else {
                if (documentPath.startsWith(File.separator)) {
                    volumePath + documentPath
                } else {
                    volumePath + File.separator + documentPath
                }
            }
        } else {
            volumePath
        }
    }

    /**
     * Where a picked file is cached: its own directory, named after a random
     * UUID, under `file_picker` in [cacheDir]. The UUID keeps two documents
     * with the same name, picked in the same millisecond, apart.
     *
     * [fileName] may contain subdirectories, but throws a [SecurityException]
     * if [fileName], which comes from the document provider, would place the
     * file outside that directory.
     */
    fun uniqueCachedFile(cacheDir: File, fileName: String?): File {
        val root = cacheRoot(cacheDir)
        val directory = File(root, UUID.randomUUID().toString()).canonicalFile
        val file = File(directory, fileName ?: "unamed").canonicalFile
        return file.takeIf {
            directory.parentFile == root && it.path.startsWith(directory.path + File.separator)
        } ?: throw SecurityException("Path traversal detected. Escaping the intended cache directory is not allowed.")
    }

    /**
     * Deletes the copy at [path] that [uniqueCachedFile] made under
     * [cacheDir], with the directory made for it. Anything else, such as the
     * content URI of a document that was not copied, is left alone. Returns
     * whether it deleted anything.
     */
    fun discardCachedFile(cacheDir: File, path: String): Boolean {
        if (path.contains("://")) return false
        val root = cacheRoot(cacheDir)
        var directory: File? = File(path).canonicalFile.parentFile
        while (directory != null && directory.parentFile != root) directory = directory.parentFile
        return directory?.deleteRecursively() ?: false
    }

    private fun cacheRoot(cacheDir: File) = File(cacheDir, "file_picker").canonicalFile

    /** The path of the volume, without a trailing separator. */
    private fun getVolumePath(treeDocumentId: String, externalStorageDirectory: String): String {
        val parts = treeDocumentId.split(":")

        // Check if the URI corresponds to external storage
        val volumePath = if (parts.size > 1) {
            val volumeId = parts[0]
            val path = parts[1]

            // Map volume ID to external storage path
            if ("primary".equals(volumeId, ignoreCase = true)) {
                "$externalStorageDirectory/$path"
            } else {
                "/storage/$volumeId/$path"
            }
        } else {
            "$externalStorageDirectory/${parts.last()}"
        }
        return volumePath.removeSuffix(File.separator)
    }

    /** The path inside the volume, without a trailing separator. */
    private fun getDocumentPath(treeDocumentId: String): String {
        val split = treeDocumentId.split(":".toRegex()).dropLastWhile { it.isEmpty() }.toTypedArray()
        val path = if ((split.size >= 2)) split[1] else File.separator
        return path.removeSuffix(File.separator)
    }
}
