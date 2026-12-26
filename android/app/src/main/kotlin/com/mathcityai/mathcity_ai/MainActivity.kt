package com.mathcityai.mathcity_ai

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : TutorHost() {
    private var localOcrEngine: LocalMathOcrEngine? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ocrEngine = LocalMathOcrEngine(applicationContext)
        localOcrEngine = ocrEngine

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mathcityai.mathcity_ai/local_math_ocr"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAvailable" -> result.success(true)
                "recognizeBytes" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(
                            mapOf("text" to "", "confidence" to 0, "readable" to false),
                        )
                        return@setMethodCallHandler
                    }
                    ocrEngine.recognizeBytes(
                        imageBytes = bytes,
                        onResult = { outcome ->
                            mainHandler.post {
                                result.success(
                                    mapOf(
                                        "text" to outcome.text,
                                        "confidence" to outcome.confidence,
                                        "readable" to outcome.readable,
                                    ),
                                )
                            }
                        },
                        onError = { code ->
                            mainHandler.post {
                                result.error(code, "On-device OCR failed", null)
                            }
                        },
                    )
                }
                "dispose" -> {
                    ocrEngine.dispose()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.mathcityai.mathcity_ai/external_links"
        ).setMethodCallHandler { call, result ->
            if (call.method == "openSubscriptionManagement") {
                val url = call.argument<String>("url")
                    ?: "https://play.google.com/store/account/subscriptions?package=${applicationContext.packageName}"
                try {
                    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            } else if (call.method == "getInstallSource") {
                try {
                    val pm = applicationContext.packageManager
                    val installer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        pm.getInstallSourceInfo(applicationContext.packageName).installingPackageName
                    } else {
                        @Suppress("DEPRECATION")
                        pm.getInstallerPackageName(applicationContext.packageName)
                    }
                    result.success(installer ?: "sideload")
                } catch (_: Exception) {
                    result.success("unknown")
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        localOcrEngine?.dispose()
        localOcrEngine = null
        super.onDestroy()
    }
}
