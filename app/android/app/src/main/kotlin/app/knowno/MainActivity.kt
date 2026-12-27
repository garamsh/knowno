package app.knowno

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pdfs: PdfDrawing? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val drawing = PdfDrawing(copies = cacheDir)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PdfDrawing.CHANNEL)
            .setMethodCallHandler(drawing)
        pdfs = drawing
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pdfs?.shutDown()
        pdfs = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
