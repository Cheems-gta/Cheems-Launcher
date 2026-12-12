package com.tungsten.fcl.activity

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import androidx.lifecycle.lifecycleScope
import java.io.File
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.IOException
import android.util.AtomicFile
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import win.cheems.independent.GameExitReport

/** One private stage record per launch. No command lines or account data. */
object GameDiagnostics {
    private var attempt = 0L
    private var heap = 0

    fun begin(activity: Activity, maxHeap: Int) {
        attempt = activity.intent.getLongExtra("attempt", 0)
        heap = maxHeap
        stage(activity, 8)
    }

    @JvmStatic fun stage(context: Context, stage: Int) {
        if (attempt <= 0) return
        GameExitReport.rememberStage(context.filesDir, attempt, stage, heap)
        if (Build.VERSION.SDK_INT >= 30) {
            runCatching {
                context.getSystemService(ActivityManager::class.java)?.setProcessStateSummary(
                    byteArrayOf(stage.toByte(), (heap shr 8).toByte(), heap.toByte()))
            }
        }
    }

    @JvmStatic fun finish(context: Context, code: Int) {
        if (attempt <= 0) return
        val record = AtomicFile(File(context.filesDir, "game-exit"))
        try {
            val stream = record.startWrite()
            try {
                val data = DataOutputStream(stream)
                data.writeLong(attempt)
                data.writeInt(code)
                record.finishWrite(stream)
            } catch (failure: IOException) {
                record.failWrite(stream)
            }
        } catch (_: IOException) {
            // The launcher can still consult ApplicationExitInfo.
        }
    }

    fun exitCode(context: Context, started: Long): Int? {
        val record = AtomicFile(File(context.filesDir, "game-exit"))
        return try {
            DataInputStream(record.openRead()).use {
                if (it.readLong() == started) it.readInt() else null
            }
        } catch (_: IOException) {
            null
        }
    }
}

internal class LaunchResult(private val activity: CheemsActivity) {
    private var attempt = 0L
    private var directory: String? = null

    fun start(path: String): Long {
        directory = path
        attempt = System.currentTimeMillis()
        return attempt
    }

    fun save(state: Bundle) {
        state.putLong("gameAttempt", attempt)
        state.putString("gameDirectory", directory)
    }

    fun restore(state: Bundle?) {
        attempt = state?.getLong("gameAttempt") ?: 0
        directory = state?.getString("gameDirectory")
    }

    fun report(failure: String?) {
        val started = attempt
        val instance = directory?.let { File(it) }
        if (started <= 0) return
        activity.lifecycleScope.launch {
            delay(1200)
            val report = withContext(Dispatchers.IO) {
                val code = GameDiagnostics.exitCode(activity, started)
                if (code == 0) return@withContext ""
                // GameMenu terminates its own process after recording a JVM return.
                // That cleanup SIGKILL is not the cause of the game failure.
                val reason = if (code != null) GameExitReport.deviceInfo()
                    else GameExitReport.describe(activity, started, failure == null)
                if (reason.isEmpty()) return@withContext ""
                val detail = when {
                    failure != null -> "启动准备失败（$failure）\n"
                    code != null -> "Java 进程退出（$code）"
                    else -> ""
                }
                val stage = if ("Java 堆上限" in reason) "" else GameExitReport.lastStage(activity.filesDir, started)
                val log = instance?.let { GameExitReport.logHint(it, started) }.orEmpty()
                detail + reason + stage + log
            }
            if (started == attempt && report.isNotEmpty() && !activity.isFinishing && !activity.isDestroyed) {
                GameExitReport.show(activity, report, null)
            }
        }
    }
}
