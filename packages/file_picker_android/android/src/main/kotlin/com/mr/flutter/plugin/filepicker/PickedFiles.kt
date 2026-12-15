package com.mr.flutter.plugin.filepicker

/**
 * What a pick answers with: every picked item read, or the ones that could
 * not be, so that a pick never leaves out a file the user chose.
 *
 * Kept free of Android APIs so it can be unit tested on the JVM.
 */
internal object PickedFiles {
    /** A picked item that could not be read, and why. */
    data class Failure(
        /** The position of the item among the picked items. */
        val index: Int,
        /**
         * The provider's display name, or the last segment of the URI's path
         * when the provider has none; `null` when the provider could not be
         * asked, as when it refuses access.
         */
        val name: String?,
        /** The item's URI, or `null` when the picker gave none for it. */
        val uri: String?,
        val error: Exception
    ) {
        /**
         * The failure as a map the method channel can carry: `index`, `name`
         * and `uri`, and the exception's simple class name as `error` and its
         * `message`.
         */
        fun toMap(): HashMap<String, Any?> = hashMapOf(
            "index" to index,
            "name" to name,
            "uri" to uri,
            "error" to error.javaClass.simpleName,
            "message" to error.message
        )

        override fun toString(): String =
            "${name ?: uri ?: "item $index"} (${error.javaClass.simpleName}: ${error.message})"
    }

    /** The [files] that were read and the [failures] of the others, in pick order. */
    data class Outcome(val files: ArrayList<FileInfo>, val failures: List<Failure>) {
        val picked: Int
            get() = files.size + failures.size

        /** Says how many of the picked items failed, then which, and why. */
        val message: String
            get() = "Could not read ${failures.size} of $picked picked " +
                (if (picked == 1) "file" else "files") +
                ": " + failures.joinToString(", ")

        /** One [Failure.toMap] per item that could not be read. */
        val details: List<HashMap<String, Any?>>
            get() = failures.map { it.toMap() }
    }

    /**
     * Reads every one of [items], in order, and goes on past one that [read]
     * throws for, so that the pick can name every item that failed, as
     * [failure] describes it. An [Error], such as running out of memory, is
     * not caught.
     */
    fun <T> of(
        items: List<T>,
        read: (T) -> FileInfo,
        failure: (index: Int, item: T, error: Exception) -> Failure
    ): Outcome {
        val files = ArrayList<FileInfo>(items.size)
        val failures = mutableListOf<Failure>()
        items.forEachIndexed { index, item ->
            try {
                files.add(read(item))
            } catch (e: Exception) {
                failures.add(failure(index, item, e))
            }
        }
        return Outcome(files, failures)
    }
}
