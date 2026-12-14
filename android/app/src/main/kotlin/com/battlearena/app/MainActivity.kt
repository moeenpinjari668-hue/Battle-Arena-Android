package com.battlearena.app

import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "battle_arena/install_referrer"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "getInstallReferrer" && call.method != "getInstallReferrerDetails") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val client = InstallReferrerClient.newBuilder(this).build()
                client.startConnection(object : InstallReferrerStateListener {
                    override fun onInstallReferrerSetupFinished(responseCode: Int) {
                        try {
                            if (responseCode == InstallReferrerClient.InstallReferrerResponse.OK) {
                                val details = client.installReferrer
                                val value = details.installReferrer
                                val payload = if (call.method == "getInstallReferrerDetails") mapOf(
                                    "referrer" to value,
                                    "installBeginTimestampSeconds" to details.installBeginTimestampSeconds,
                                    "referrerClickTimestampSeconds" to details.referrerClickTimestampSeconds
                                ) else value
                                runOnUiThread { result.success(payload) }
                            } else {
                                runOnUiThread { result.success(null) }
                            }
                        } catch (_: Exception) {
                            runOnUiThread { result.success(null) }
                        } finally {
                            try { client.endConnection() } catch (_: Exception) { }
                        }
                    }

                    override fun onInstallReferrerServiceDisconnected() {
                        runOnUiThread { result.success(null) }
                    }
                })
            }
    }
}
