package es.sgi.system

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.Locale

// local_auth needs a FragmentActivity to host the Android BiometricPrompt.
// With FlutterActivity, authenticate() fails with uiUnavailable.
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "es.sgi.system/platform"
    private var pendingInstallPath: String? = null
    }

    private fun updatesDir(): File = File(cacheDir, "sgi_updates").canonicalFile

    private fun isInsideUpdatesDir(file: File, dir: File): Boolean =
        file.path.startsWith(dir.path + File.separator)

    private fun verifyUpdateApk(
        path: String,
        expectedPackage: String,
        expectedVersionCode: Long,
        expectedSignerSha256: String,
        expectedSize: Long,
        expectedSha256: String,
    ): Boolean {
        val dir = updatesDir()
        val file = File(path).canonicalFile
        if (!isInsideUpdatesDir(file, dir) || !file.isFile) return false
        if (expectedSize <= 0L || file.length() != expectedSize) return false
        val expectedDigest = expectedSha256.trim().lowercase(Locale.US)
        if (expectedDigest.length != 64 ||
            !expectedDigest.all { it in '0'..'9' || it in 'a'..'f' }
        ) {
            return false
        }
        val fileDigest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read <= 0) break
                fileDigest.update(buffer, 0, read)
            }
        }
        val actualDigest = fileDigest.digest().joinToString("") { "%02x".format(it) }
        if (!MessageDigest.isEqual(
                actualDigest.toByteArray(Charsets.UTF_8),
                expectedDigest.toByteArray(Charsets.UTF_8),
            )
        ) {
            return false
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
        val info = packageManager.getPackageArchiveInfo(file.path, flags) ?: return false
        if (info.packageName != expectedPackage) return false
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
        if (versionCode != expectedVersionCode) return false
        val signers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signingInfo = info.signingInfo ?: return false
            if (signingInfo.hasMultipleSigners()) return false
            signingInfo.apkContentsSigners ?: return false
        } else {
            @Suppress("DEPRECATION")
            info.signatures ?: return false
        }
        if (signers.size != 1) return false
        val digest = MessageDigest.getInstance("SHA-256").digest(signers[0].toByteArray())
        val actual = digest.joinToString("") { "%02x".format(it) }
        val expected = expectedSignerSha256.trim().lowercase(Locale.US)
        return MessageDigest.isEqual(
            actual.toByteArray(Charsets.UTF_8),
            expected.toByteArray(Charsets.UTF_8),
        )
    }

    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()

    private fun launchVerifiedInstaller(file: File) {
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            file,
        )
        val mimeType = if (file.name.endsWith(".apk")) {
            "application/vnd.android.package-archive"
        } else {
            "application/octet-stream"
        }
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mimeType)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(intent)
    }

    override fun onResume() {
        super.onResume()
        val pending = pendingInstallPath ?: return
        pendingInstallPath = null
        if (!canInstallPackages()) return
        try {
            val updatesDir = updatesDir()
            val file = File(pending).canonicalFile
            if (isInsideUpdatesDir(file, updatesDir) && file.isFile) {
                launchVerifiedInstaller(file)
            }
        } catch (_: Exception) {
            // The update gate keeps its verified copy and the user can retry.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecureFlag" -> {
                        val enabled = call.arguments as? Boolean ?: false
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }

                    "openNotificationSettings" -> {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                .setData(Uri.parse("package:$packageName"))
                        }
                        startActivity(intent)
                        result.success(null)
                    }

                    "verifyUpdateApk" -> {
                        val args = call.arguments as? Map<*, *>
                        val path = args?.get("path") as? String ?: ""
                        val expectedPackage = args?.get("packageName") as? String ?: ""
                        val expectedVersionCode = (args?.get("versionCode") as? Number)?.toLong() ?: 0L
                        val expectedSigner = args?.get("signerSha256") as? String ?: ""
                        val expectedSize = (args?.get("sizeBytes") as? Number)?.toLong() ?: 0L
                        val expectedSha256 = args?.get("sha256") as? String ?: ""
                        val verified = try {
                            expectedVersionCode > 0L &&
                                expectedSize > 0L &&
                                expectedPackage.isNotEmpty() &&
                                expectedSigner.length == 64 &&
                                expectedSha256.length == 64 &&
                                verifyUpdateApk(
                                    path,
                                    expectedPackage,
                                    expectedVersionCode,
                                    expectedSigner,
                                    expectedSize,
                                    expectedSha256,
                                )
                        } catch (_: Exception) {
                            false
                        }
                        result.success(verified)
                    }

                    "openDownloadedFile" -> {
                        // Only files the app verified into its private update
                        // cache may be handed to the system installer.
                        val path = call.arguments as? String ?: ""
                        try {
                            val updatesDir = updatesDir()
                            val file = File(path).canonicalFile
                            if (!isInsideUpdatesDir(file, updatesDir) || !file.isFile) {
                                result.error("invalid_path", "Not a verified update download", null)
                                return@setMethodCallHandler
                            }
                            if (!canInstallPackages()) {
                                // Android 8+: ask the user to allow installing unknown apps
                                // for SGI; onResume resumes the verified installer once granted.
                                pendingInstallPath = file.path
                                try {
                                    startActivity(
                                        Intent(
                                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                            Uri.parse("package:$packageName"),
                                        ),
                                    )
                                } catch (error: Exception) {
                                    pendingInstallPath = null
                                    throw error
                                }
                                result.success(null)
                                return@setMethodCallHandler
                            }
                            launchVerifiedInstaller(file)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("open_failed", error.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
