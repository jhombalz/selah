package com.example.selah

import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.UUID

/** A separate synthesis engine: never replaces the reader's flutter_tts callbacks. */
class VerseAudioExporter(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "selah/verse_audio")
    private val handler = Handler(Looper.getMainLooper())
    private var engine: TextToSpeech? = null
    private var pending: MethodChannel.Result? = null
    private var file: File? = null
    private var token: String? = null
    private var timeout: Runnable? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "cancel" -> { cancel(); result.success(null) }
                "synthesize" -> {
                    if (pending != null) { result.error("BUSY", "Verse audio is already being created.", null); return@setMethodCallHandler }
                    val text = call.argument<String>("text") ?: ""
                    val language = call.argument<String>("language") ?: "en-US"
                    if (text.isBlank() || text.length > TextToSpeech.getMaxSpeechInputLength() || language !in listOf("en-US", "fil-PH")) {
                        result.error("INPUT", "This verse is too long for the installed speech engine, or the voice is unsupported.", null)
                        return@setMethodCallHandler
                    }
                    pending = result
                    val id = UUID.randomUUID().toString(); token = id
                    timeout = Runnable { fail(id, "Creating audio took too long. Check your installed voice and try again.") }
                    handler.postDelayed(timeout!!, 60000)
                    try {
                        file = File.createTempFile("selah-verse-", ".wav", context.cacheDir)
                        engine = TextToSpeech(context.applicationContext) { status -> handler.post {
                            if (token != id) return@post
                            val tts = engine
                            if (status != TextToSpeech.SUCCESS || tts == null) { fail(id, "A text-to-speech engine is not available."); return@post }
                            try {
                                var locale = Locale.forLanguageTag(language)
                                var available = tts.setLanguage(locale)
                                if (available < TextToSpeech.LANG_AVAILABLE && language == "fil-PH") {
                                    locale = Locale.forLanguageTag("tl-PH")
                                    available = tts.setLanguage(locale)
                                }
                                if (available < TextToSpeech.LANG_AVAILABLE) { fail(id, "Install a ${locale.displayLanguage} voice in Android text-to-speech settings."); return@post }
                                tts.voices?.firstOrNull { !it.isNetworkConnectionRequired && it.locale.language == locale.language }?.let { tts.voice = it }
                                tts.setSpeechRate(1.0f)
                                tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                                    override fun onStart(utteranceId: String?) {}
                                    override fun onDone(utteranceId: String?) { handler.post {
                                        if (token != id) return@post
                                        try {
                                            val output = file ?: throw IllegalStateException()
                                            if (output.length() <= 44 || output.length() > 16 * 1024 * 1024) throw IllegalStateException()
                                            val bytes = output.readBytes()
                                            val callback = pending
                                            cleanup()
                                            callback?.success(bytes)
                                        } catch (_: Exception) { fail(id, "The installed voice could not create a verse audio file.") }
                                    } }
                                    @Deprecated("Legacy callback")
                                    override fun onError(utteranceId: String?) { handler.post { fail(id, "The installed voice could not create audio. Try another voice.") } }
                                })
                                if (tts.synthesizeToFile(text, Bundle(), file!!, id) == TextToSpeech.ERROR) fail(id, "This voice does not support saving audio.")
                            } catch (_: Exception) { fail(id, "The installed voice could not create audio.") }
                        } }
                    } catch (_: Exception) { fail(id, "Could not prepare the verse audio file.") }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun fail(id: String, message: String) {
        if (token != id) return
        val callback = pending
        cleanup()
        callback?.error("SYNTHESIS", message, null)
    }
    private fun cleanup() {
        token = null; pending = null
        timeout?.let { handler.removeCallbacks(it) }; timeout = null
        try { engine?.stop(); engine?.shutdown() } catch (_: Exception) {}
        engine = null
        try { file?.delete() } catch (_: Exception) {}
        file = null
    }
    private fun cancel() {
        val callback = pending; cleanup()
        callback?.error("CANCELLED", "Audio generation was cancelled.", null)
    }
    fun close() { cancel(); channel.setMethodCallHandler(null) }
}
