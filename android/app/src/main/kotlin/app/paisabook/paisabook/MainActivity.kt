package app.paisabook.paisabook

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    /** Waits for the picture that is being chosen. */
    private var answer: MethodChannel.Result? = null
    private val places by lazy { PlaceReader(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "paisabook/place").setStreamHandler(places)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "paisabook/place-permission")
            .setMethodCallHandler(places)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "paisabook/photo")
            .setMethodCallHandler { call, result ->
                if (call.method == "choose") choose(result) else result.notImplemented()
            }
    }

    /** The system shows the pictures. This app only gets the chosen one, and needs no permission. */
    private fun choose(result: MethodChannel.Result) {
        // Nothing was ever reported about the one before.
        answer?.success(null)
        answer = result
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(MediaStore.ACTION_PICK_IMAGES)
        } else {
            Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE)
        }
        try {
            startActivityForResult(intent.setType("image/*"), CHOOSE_PHOTO)
        } catch (_: ActivityNotFoundException) {
            answer = null
            result.error("unavailable", null, null)
        }
    }

    @Deprecated("FlutterActivity has no other way to get a result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != CHOOSE_PHOTO) return
        val result = answer ?: return
        answer = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) return result.success(null)
        thread {
            val bytes = runCatching { read(uri) }.getOrNull()
            runOnUiThread {
                if (bytes == null) result.error("unreadable", null, null) else result.success(bytes)
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        places.onAnswer(requestCode)
    }

    /** Null when it cannot be read, or is larger than any photo. */
    private fun read(uri: Uri): ByteArray? = contentResolver.openInputStream(uri)?.use { input ->
        val bytes = ByteArrayOutputStream()
        val part = ByteArray(1 shl 16)
        while (true) {
            val size = input.read(part)
            if (size < 0) return bytes.toByteArray()
            bytes.write(part, 0, size)
            if (bytes.size() > LARGEST_FILE) return null
        }
        null
    }

    private companion object {
        const val CHOOSE_PHOTO = 7301
        const val LARGEST_FILE = 40 * 1024 * 1024
    }
}
