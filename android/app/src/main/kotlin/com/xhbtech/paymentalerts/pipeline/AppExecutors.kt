package com.xhbtech.paymentalerts.pipeline

import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

object AppExecutors {
    /** Serialises the pipeline so duplicate checks and inserts never race. */
    val pipeline: ExecutorService = Executors.newSingleThreadExecutor { r -> Thread(r, "mr-pipeline") }

    /** Waiting for speech, loading icons and other short background work. */
    val background: ExecutorService = Executors.newCachedThreadPool { r -> Thread(r, "mr-background") }
}
