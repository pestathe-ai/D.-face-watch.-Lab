package dev.domstudio.d_face_studio

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Salva i quadranti creati nella cartella pubblica Download (Download/D Face Studio). */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dfacestudio/files").setMethodCallHandler { call, result ->
            if (call.method != "saveToDownloads") { result.notImplemented(); return@setMethodCallHandler }
            val src = call.argument<String>("path")
            val name = call.argument<String>("name")
            if (src == null || name == null) { result.error("args", "percorso mancante", null); return@setMethodCallHandler }
            try {
                result.success(save(File(src), name))
            } catch (e: Exception) {
                result.error("save", e.message, null)
            }
        }
    }

    private fun save(src: File, name: String): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) throw IllegalStateException("serve Android 10 o successivo")
        val resolver = contentResolver
        val folder = Environment.DIRECTORY_DOWNLOADS + "/D Face Studio"
        // sostituisce un eventuale file con lo stesso nome
        resolver.delete(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            "${MediaStore.MediaColumns.DISPLAY_NAME}=? AND ${MediaStore.MediaColumns.RELATIVE_PATH}=?",
            arrayOf(name, "$folder/"),
        )
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, "application/vnd.android.package-archive")
            put(MediaStore.MediaColumns.RELATIVE_PATH, folder)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("impossibile creare il file")
        resolver.openOutputStream(uri)!!.use { out -> src.inputStream().use { it.copyTo(out) } }
        values.clear()
        values.put(MediaStore.MediaColumns.IS_PENDING, 0)
        resolver.update(uri, values, null, null)
        return "Download/D Face Studio/$name"
    }
}
