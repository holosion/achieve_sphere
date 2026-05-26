package com.achievesphere.achieve_sphere

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "achieve_sphere/focus_mode"
    private var previousFilter = NotificationManager.INTERRUPTION_FILTER_ALL

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

                when (call.method) {
                    "hasPolicyAccess" -> {
                        result.success(hasPolicyAccess(manager))
                    }
                    "requestPolicyAccess" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                            result.success(hasPolicyAccess(manager))
                        } else {
                            result.success(false)
                        }
                    }
                    "enableDoNotDisturb" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                            result.success(false)
                            return@setMethodCallHandler
                        }

                        if (!hasPolicyAccess(manager)) {
                            result.error("policy_access_missing", "Notification policy access is not granted.", null)
                            return@setMethodCallHandler
                        }

                        previousFilter = manager.currentInterruptionFilter
                        val policy = NotificationManager.Policy(
                            NotificationManager.Policy.PRIORITY_CATEGORY_CALLS or
                                NotificationManager.Policy.PRIORITY_CATEGORY_REPEAT_CALLERS,
                            NotificationManager.Policy.PRIORITY_SENDERS_ANY,
                            NotificationManager.Policy.PRIORITY_SENDERS_ANY,
                        )
                        manager.notificationPolicy = policy
                        manager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
                        result.success(true)
                    }
                    "restoreNotifications" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && hasPolicyAccess(manager)) {
                            manager.setInterruptionFilter(previousFilter)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasPolicyAccess(manager: NotificationManager): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && manager.isNotificationPolicyAccessGranted
    }
}
