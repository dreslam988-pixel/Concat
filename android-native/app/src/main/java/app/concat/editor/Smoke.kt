// SPDX-License-Identifier: AGPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Jareer Abdullah

package app.concat.editor

import android.util.Log
import app.concat.editor.api.Commands
import app.concat.editor.export.EXPORT_PRESETS
import app.concat.editor.export.ExportState
import java.io.File
import org.json.JSONObject
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

/**
 * The export CI's emulators drive (scripts/ci/smoke-android.sh --export):
 * only in a build made with `-Psmoke=true`, and only when a clip named
 * `smoke-export.*` waits in the app's files folder or its media folder.
 * It makes a project, imports the clip, puts it on the timeline and exports
 * it through the same calls the screens make, then says how it ended in
 * the log under the tag the script reads.
 */
object Smoke {
    private const val TAG = "concat"
    private var ran = false

    /**
     * The update check's second half: the previous release's export smoke
     * saved a project named "smoke"; after this build was installed over
     * it, the project must still be on disk, in the recents, and openable.
     * Driven with `--es update verify` on the signed run's emulator.
     */
    fun verifyUpdate(app: ConcatApplication) {
        if (!BuildConfig.SMOKE) return
        app.scope.launch {
            try {
                val folder = File(app.projectsDir, "smoke").isDirectory
                val info = app.api.listProjects().firstOrNull { it.name == "smoke" }
                var opened = false
                if (info != null) {
                    try {
                        app.api.open(info.path)
                        opened = true
                    } catch (error: Exception) {
                        Log.e(TAG, "smoke: update check could not open the project: ${error.message}")
                    }
                }
                Log.i(TAG, "smoke: update check folder=$folder listed=${info != null} opened=$opened")
                if (folder && info != null && opened) {
                    Log.i(TAG, "smoke: update check passed: the project survived the update")
                } else {
                    Log.e(TAG, "smoke: update check FAILED: folder=$folder listed=${info != null} opened=$opened")
                }
            } catch (error: Exception) {
                Log.e(TAG, "smoke: update check failed: ${error.message}", error)
            }
        }
    }

    /** Once a process, from the activity's first start. */
    fun run(app: ConcatApplication) {
        if (!BuildConfig.SMOKE || ran) return
        ran = true
        // Asking for the files folder makes it, which the script waits for.
        val files = app.getExternalFilesDir(null)
        val folders = listOfNotNull(files, app.externalMediaDirs.firstOrNull())
        val clip = folders.firstNotNullOfOrNull { folder ->
            folder.listFiles()?.firstOrNull { it.isFile && it.nameWithoutExtension == "smoke-export" }
        }
        if (clip == null) {
            Log.i(TAG, "smoke: no smoke-export clip in ${folders.joinToString()}; an ordinary launch")
            return
        }
        app.scope.launch {
            try {
                Log.i(TAG, "smoke: exporting ${clip.absolutePath}")
                File(app.projectsDir, "smoke").deleteRecursively()
                val path = app.api.createProject(app.projectsDir.absolutePath, "smoke", 1080, 1920, 30)
                val imported = app.api.import(path, clip.absolutePath)
                val media = imported.media.firstOrNull { it.path == clip.absolutePath } ?: imported.media.first()
                val clipId = app.api.apply(path, Commands.addClipsInSequence(listOf(media.id), 0.0)).clips.first().id
                val outDir = File(app.externalMediaDirs.firstOrNull() ?: app.cacheDir, "smoke-out").apply { deleteRecursively(); mkdirs() }
                fun fx(id: String, vararg params: Pair<String, Double>) = listOf(
                    JSONObject().put("id", id).put("enabled", true)
                        .put("params", JSONObject().apply { params.forEach { put(it.first, it.second) } }),
                )
                val p = { label: String -> EXPORT_PRESETS.first { it.label == label } }
                // Every size on its own, then the sound effects at 720p.
                val runs = listOf(
                    Triple("size-1080p", p("1080p"), emptyList<JSONObject>()),
                    Triple("size-720p", p("720p"), emptyList()),
                    Triple("size-540p", p("540p"), emptyList()),
                    Triple("size-480p", p("480p"), emptyList()),
                    Triple("size-360p", p("360p"), emptyList()),
                    Triple("size-240p", p("240p"), emptyList()),
                    Triple("fx-denoise35", p("360p"), fx("concat.denoise", "strength" to 35.0)),
                    Triple("fx-denoise100", p("360p"), fx("concat.denoise", "strength" to 100.0)),
                    Triple("fx-reverb", p("360p"), fx("concat.reverb", "amount" to 70.0, "size" to 70.0)),
                    Triple("fx-echo", p("360p"), fx("concat.echo", "delay" to 0.3, "decay" to 0.5)),
                    Triple("fx-studio-voice", p("360p"), fx("concat.studio-voice")),
                    Triple("fx-none", p("360p"), emptyList()),
                    Triple("fx-combo-denoise-studio", p("360p"), fx("concat.denoise", "strength" to 35.0) + fx("concat.studio-voice")),
                    Triple("fx-combo-denoise-reverb-echo", p("360p"), fx("concat.denoise", "strength" to 35.0) + fx("concat.reverb", "amount" to 40.0, "size" to 50.0) + fx("concat.echo", "delay" to 0.3, "decay" to 0.4)),
                )
                Log.i(TAG, "smoke: project $path")
                var failed = false
                for ((name, preset, chain) in runs) {
                    app.api.apply(path, Commands.setChain(clipId, "filters", chain))
                    app.api.save(path)
                    app.exports.start(path, "smoke", 1080, 1920, preset).getOrThrow()
                    when (val end = app.exports.state.first { it is ExportState.Done || it is ExportState.Failed }) {
                        is ExportState.Done -> {
                            end.file.copyTo(File(outDir, "$name.mp4"), overwrite = true)
                            Log.i(TAG, "smoke: matrix $name ok ${end.file.length()} bytes")
                        }
                        is ExportState.Failed -> {
                            failed = true
                            Log.e(TAG, "smoke: matrix $name failed: ${end.message}")
                        }
                        else -> Unit
                    }
                }
                // Left on the clip for the screenshots of the adjust tab.
                app.api.apply(path, Commands.setChain(clipId, "filters", fx("concat.reverb", "amount" to 70.0, "size" to 70.0) + fx("concat.echo", "delay" to 0.3, "decay" to 0.5)))
                app.api.save(path)
                if (failed) Log.e(TAG, "smoke: the export run failed: a matrix run failed")
                else Log.i(TAG, "smoke: export finished: ${outDir.absolutePath} (${outDir.listFiles()?.size} files)")
            } catch (error: Exception) {
                Log.e(TAG, "smoke: the export run failed: ${error.message}", error)
            }
        }
    }
}
