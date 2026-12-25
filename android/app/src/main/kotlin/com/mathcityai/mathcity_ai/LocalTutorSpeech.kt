package com.mathcityai.mathcity_ai

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The channel itself has no provider bindings. Only an explicit request after
 * disclosure creates an offline recognizer or speech engine. */
class LocalTutorSpeech(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.mathcityai.mathcity_ai/local_speech")
    private var recognizer: SpeechRecognizer? = null
    private var transcription: MethodChannel.Result? = null
    private var reading: MethodChannel.Result? = null
    private var speaker: TextToSpeech? = null

    init {
        channel.setMethodCallHandler { call, reply ->
            when (call.method) {
                "available" -> reply.success(available())
                "listen" -> listen(reply)
                "finish" -> {
                    if (recognizer == null) endListening(null)
                    else runCatching { recognizer?.stopListening() }.onFailure { endListening(null) }
                    reply.success(null)
                }
                "cancel" -> { endListening(null); reply.success(null) }
                "speak" -> read(call.arguments as? String, reply)
                "stopSpeaking" -> { endReading(false); reply.success(null) }
                else -> reply.notImplemented()
            }
        }
    }

    private fun available(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            runCatching { SpeechRecognizer.isOnDeviceRecognitionAvailable(activity) }.getOrDefault(false)

    private fun listen(reply: MethodChannel.Result) {
        if (transcription != null || !available()) {
            reply.success(null)
            return
        }
        transcription = reply
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            runCatching {
                activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST_AUDIO)
            }.onFailure { endListening(null) }
            return
        }
        startRecognition()
    }

    fun permissionResult(granted: Boolean) {
        if (transcription == null) return
        if (granted) startRecognition() else endListening(null)
    }

    private fun startRecognition() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || !available()) {
            endListening(null)
            return
        }
        try {
            val engine = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            recognizer = engine
            engine.setRecognitionListener(object : RecognitionListener {
                override fun onResults(results: Bundle?) {
                    if (engine === recognizer) {
                        endListening(results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull())
                    }
                }
                override fun onError(error: Int) {
                    if (engine === recognizer) endListening(null)
                }
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onPartialResults(partialResults: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            engine.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "uz-UZ")
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            })
        } catch (_: Exception) {
            endListening(null)
        }
    }

    private fun endListening(text: String?) {
        val engine = recognizer
        recognizer = null
        runCatching { engine?.cancel() }
        runCatching { engine?.destroy() }
        val result = transcription
        transcription = null
        result?.success(text)
    }

    private fun read(text: String?, reply: MethodChannel.Result) {
        if (reading != null || text.isNullOrBlank() || text.length > 3000) {
            reply.success(false)
            return
        }
        reading = reply
        try {
            speaker = TextToSpeech(activity.applicationContext) { status ->
                activity.window.decorView.post {
                    if (reading !== reply) return@post
                    val active = speaker
                    if (active == null || status != TextToSpeech.SUCCESS) {
                        endReading(false)
                        return@post
                    }
                    try {
                        val local = active.voices?.firstOrNull {
                            it.locale.language == "uz" && !it.isNetworkConnectionRequired &&
                                !it.features.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)
                        }
                        if (local == null || active.setVoice(local) != TextToSpeech.SUCCESS ||
                            active.voice?.isNetworkConnectionRequired != false) {
                            endReading(false)
                            return@post
                        }
                        active.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                            override fun onStart(id: String?) {}
                            override fun onDone(id: String?) = complete(true)
                            @Deprecated("Platform callback")
                            override fun onError(id: String?) = complete(false)
                            private fun complete(ok: Boolean) {
                                activity.runOnUiThread { if (reading === reply) endReading(ok) }
                            }
                        })
                        if (active.speak(text, TextToSpeech.QUEUE_FLUSH, null, "answer") == TextToSpeech.ERROR) {
                            endReading(false)
                        }
                    } catch (_: Exception) {
                        endReading(false)
                    }
                }
            }
        } catch (_: Exception) {
            endReading(false)
        }
    }

    private fun endReading(success: Boolean) {
        val result = reading
        reading = null
        runCatching { speaker?.stop() }
        runCatching { speaker?.shutdown() }
        speaker = null
        result?.success(success)
    }

    fun stop() {
        endListening(null)
        endReading(false)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        stop()
    }

    companion object {
        const val REQUEST_AUDIO = 4401
    }
}
