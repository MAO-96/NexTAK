package app.nextak.nextak

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import java.io.File

/**
 * 從其他 App 分享或開啟到 NexTAK 的地圖來源（lib/map/share_inbox.dart）。
 *
 * 也接收邀請頁開啟 App 用的 `nextak://join`（lib/room/session_api.dart）。
 *
 * 文字（XML 或網址）原樣交給 Dart；檔案先複製到 cacheDir/shared/，Dart 匯入後自行刪除。
 */
object ShareInbox {
    private const val MAX_BYTES = 2L * 1024 * 1024 * 1024

    /** 把 Intent 轉成要交給 Dart 的項目；不是分享或開啟時回傳 null。 */
    fun read(context: Context, intent: Intent?): Map<String, String>? {
        intent ?: return null
        when (intent.action) {
            Intent.ACTION_SEND -> {
                val stream = streamOf(intent)
                if (stream != null) return copy(context, stream)
                val text = intent.getStringExtra(Intent.EXTRA_TEXT) ?: return null
                return mapOf("text" to text)
            }
            Intent.ACTION_VIEW -> {
                val uri = intent.data ?: return null
                if (uri.scheme == "nextak") return mapOf("text" to uri.toString())
                return copy(context, uri)
            }
        }
        return null
    }

    private fun streamOf(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }

    private fun copy(context: Context, uri: Uri): Map<String, String>? {
        // 只收其他 App 提供的 content://；file:// 可能指向 NexTAK 自己的私有檔案。
        if (uri.scheme != "content") return null
        val name = displayName(context, uri) ?: uri.lastPathSegment ?: "shared"
        val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_").takeLast(80)
        val dir = File(context.cacheDir, "shared").apply { mkdirs() }
        val target = File(dir, "${System.currentTimeMillis()}-$safe")
        return try {
            context.contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { out ->
                    val buf = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        total += n
                        if (total > MAX_BYTES) throw IllegalStateException("too large")
                        out.write(buf, 0, n)
                    }
                }
            } ?: return null
            mapOf("path" to target.absolutePath, "name" to name)
        } catch (e: Exception) {
            target.delete()
            null
        }
    }

    private fun displayName(context: Context, uri: Uri): String? = try {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
    } catch (e: Exception) {
        null
    }
}
