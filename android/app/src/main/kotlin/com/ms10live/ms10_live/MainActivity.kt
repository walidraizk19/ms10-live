package com.ms10live.ms10_live

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Test buttons in the settings screen play the same clip the push uses.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ms10/sounds")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        SoundPlayer.play(this, call.argument<String>("type") ?: "goal")
                        result.success(true)
                    }
                    "stop" -> {
                        SoundPlayer.stop()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
