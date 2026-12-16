package app.nextak.nextak

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.security.MessageDigest

/**
 * App 內更新的安裝端（ADR-024，docs/SETUP.md §4.6）。
 *
 * Dart 端（lib/update/）負責查詢 GitHub Releases 與下載 APK 到 `cacheDir/updates/`；
 * 這裡在交給系統安裝程式前逐項檢查，任一項不符就不安裝：
 * 1. 檔案 SHA-256 與發佈頁公布的一致（下載完整、未被替換）；
 * 2. 套件名稱與目前 App 相同；
 * 3. versionCode 比目前安裝的大（不降版）；
 * 4. 簽章憑證與目前安裝的 App 完全相同（同一把發佈金鑰）。
 * 系統安裝程式本身也會再驗一次簽章，第 4 項是為了給使用者看得懂的錯誤，而不是系統的「應用程式未安裝」。
 */
object UpdateInstaller {
    /** 回傳給 Dart 的結果碼；使用者看到的文字在 ARB（ADR-017）。 */
    const val STARTED = "started"
    const val NEEDS_PERMISSION = "needsPermission"
    const val HASH_MISMATCH = "hashMismatch"
    const val NOT_APK = "notApk"
    const val WRONG_PACKAGE = "wrongPackage"
    const val NOT_NEWER = "notNewer"
    const val SIGNATURE_MISMATCH = "signatureMismatch"
    const val INSTALL_FAILED = "installFailed"

    fun info(context: Context): Map<String, Any> {
        val pkg = installedInfo(context)
        return mapOf(
            "versionName" to (pkg.versionName ?: ""),
            "versionCode" to versionCodeOf(pkg),
            "abis" to Build.SUPPORTED_ABIS.toList(),
        )
    }

    fun install(activity: Activity, path: String, sha256: String): String {
        val file = File(path)
        // 只接受 App 自己快取資料夾裡的檔案，避免被要求安裝任意位置的 APK。
        val updatesDir = File(activity.cacheDir, "updates").canonicalFile
        if (!file.canonicalFile.startsWith(updatesDir) || !file.isFile) return NOT_APK
        if (!sha256Of(file).equals(sha256.trim(), ignoreCase = true)) return HASH_MISMATCH

        val pm = activity.packageManager
        val archive = archiveInfo(pm, file.path) ?: return NOT_APK
        if (archive.packageName != activity.packageName) return WRONG_PACKAGE
        val installed = installedInfo(activity)
        if (versionCodeOf(archive) <= versionCodeOf(installed)) return NOT_NEWER
        val newCerts = signerDigests(archive)
        if (newCerts.isEmpty() || newCerts != signerDigests(installed)) return SIGNATURE_MISMATCH

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !pm.canRequestPackageInstalls()) {
            // 第一次更新：請使用者允許 NexTAK 安裝 App，回來後再按一次安裝。
            activity.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                    .setData(Uri.parse("package:${activity.packageName}")),
            )
            return NEEDS_PERMISSION
        }

        return try {
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", file)
            val intent = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            activity.startActivity(intent)
            STARTED
        } catch (e: Exception) {
            INSTALL_FAILED
        }
    }

    private fun sha256Of(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                digest.update(buf, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    @Suppress("DEPRECATION")
    private fun installedInfo(context: Context): PackageInfo {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        return context.packageManager.getPackageInfo(context.packageName, flags)
    }

    @Suppress("DEPRECATION")
    private fun archiveInfo(pm: PackageManager, path: String): PackageInfo? {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        return pm.getPackageArchiveInfo(path, flags)
    }

    @Suppress("DEPRECATION")
    private fun versionCodeOf(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()

    /** 簽章憑證的 SHA-256 集合（目前的簽署者；不含金鑰輪替歷史）。 */
    @Suppress("DEPRECATION")
    private fun signerDigests(info: PackageInfo): Set<String> {
        val sigs = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signing = info.signingInfo ?: return emptySet()
            if (signing.hasMultipleSigners()) signing.apkContentsSigners else signing.signingCertificateHistory.takeLast(1).toTypedArray()
        } else {
            info.signatures ?: return emptySet()
        }
        val md = MessageDigest.getInstance("SHA-256")
        return sigs.map { s -> md.digest(s.toByteArray()).joinToString("") { "%02x".format(it) } }.toSet()
    }
}
