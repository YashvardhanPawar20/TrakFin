package com.example.voice_expense_app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Reopening from recent apps replays the intent that first started the
        // app. If that was the widget's mic, recording would start unasked.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (fromHistory || savedInstanceState != null) {
            intent = Intent(Intent.ACTION_MAIN).setClass(this, MainActivity::class.java)
        }
        super.onCreate(savedInstanceState)
    }
}
