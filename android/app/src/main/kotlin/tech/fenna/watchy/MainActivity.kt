package tech.fenna.watchy

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * The phone updater's Android half (lib/updater.dart): the Dart side downloads the signed APK
 * into [updateDir], then this opens the system package installer for it. Android never installs
 * silently: the user confirms, and the first time allows "Install unknown apps" for Watchy.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tech.fenna.watchy/update").setMethodCallHandler { call, result ->
            when (call.method) {
                "updateDir" -> result.success(updateDir().absolutePath)
                "canInstall" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls())
                "openInstallSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                    }
                    result.success(null)
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    val file = path?.let { File(it) }
                    // Only files the updater wrote into its own folder (res/xml/update_paths.xml).
                    if (file == null || !file.exists() || file.parentFile?.canonicalPath != updateDir().canonicalPath) {
                        result.error("bad_path", "APK not found", null)
                    } else {
                        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                        startActivity(Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        })
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun updateDir(): File = File(cacheDir, "updates").apply { mkdirs() }
}
