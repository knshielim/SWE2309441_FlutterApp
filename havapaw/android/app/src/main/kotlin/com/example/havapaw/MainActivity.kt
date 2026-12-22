package com.example.havapaw

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // When this copy of the app was installed and last updated, for the sign-in history
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "havapaw/app_info")
            .setMethodCallHandler { call, result ->
                if (call.method == "installTimes") {
                    try {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        result.success(mapOf("installed" to info.firstInstallTime, "updated" to info.lastUpdateTime))
                    } catch (e: Exception) {
                        result.error("unavailable", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
