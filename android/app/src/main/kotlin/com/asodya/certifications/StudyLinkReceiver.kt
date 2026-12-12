package com.asodya.certifications

import android.content.Intent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Receives public study locators, never identity, content, or executable actions. */
class StudyLinkReceiver {
    private var channel: MethodChannel? = null
    private var ready = false
    private var pending: String? = null
    private val studyLink = Regex(
        "https://certifications\\.asodya\\.com/v1/studies/" +
            "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-" +
            "[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
    )

    fun install(engine: FlutterEngine, intent: Intent?) {
        ready = false
        channel = MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "com.asodya.certifications/study_links"
        ).also { bridge ->
            bridge.setMethodCallHandler { call, result ->
                if (call.method == "ready") {
                    ready = true
                    result.success(pending)
                    pending = null
                } else {
                    result.notImplemented()
                }
            }
        }
        receive(intent)
    }

    fun receive(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val value = intent.dataString ?: return
        if (value.length > 256 || !studyLink.matches(value)) return
        if (ready) channel?.invokeMethod("openStudy", value) else pending = value
    }
}
