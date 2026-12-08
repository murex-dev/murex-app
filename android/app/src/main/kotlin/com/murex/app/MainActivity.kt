package com.murex.app

import android.os.Bundle
import android.view.Gravity
import android.widget.ScrollView
import android.widget.TextView
import io.flutter.embedding.android.FlutterActivity
import java.io.PrintWriter
import java.io.StringWriter

/**
 * نسخة تشخيصية مؤقتة: لو حاجة رمت استثناء أثناء إنشاء الشاشة — يعني قبل ما
 * فلاتر يرسم أول فريم — بنعرض نص الخطأ على الشاشة بدل ما التطبيق يقفل وخلاص.
 * الاستثناء ده كان بيضيع لأن مفيش واجهة ظاهرة وقتها.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        try {
            super.onCreate(savedInstanceState)
        } catch (t: Throwable) {
            val trace = StringWriter().also { t.printStackTrace(PrintWriter(it)) }.toString()
            val view = TextView(this).apply {
                text = "MuRex startup crash:\n\n$trace"
                textSize = 11f
                gravity = Gravity.TOP or Gravity.START
                setPadding(32, 64, 32, 32)
                setTextIsSelectable(true)
            }
            setContentView(ScrollView(this).apply { addView(view) })
        }
    }
}
