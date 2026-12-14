package com.xhbtech.paymentalerts

import java.io.File

/** Locates files of the Flutter project root (shared assets and fixtures). */
object ProjectFiles {
    private val root: File by lazy {
        var dir: File? = File("").absoluteFile
        while (dir != null && !File(dir, "assets/config/parsing_rules.json").exists()) dir = dir.parentFile
        requireNotNull(dir) { "Flutter project root not found from ${File("").absolutePath}" }
    }

    fun read(path: String): String = File(root, path).readText()
}
