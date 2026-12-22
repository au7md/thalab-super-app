package com.au7md.thalab_app

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

// =============================================================================
// قناة واحدة بين Dart والودجات. التطبيق يدفع المواقيت بعد كل مزامنة
// (أو عند فتح التطبيق)، والودجات تتحدّث فورًا.
// =============================================================================

object ThalabWidgetChannel {
    private const val CHANNEL = "com.au7md.thalab_app/widgets"

    fun register(engine: FlutterEngine, context: Context) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "savePrayers" -> {
                        val list = call.argument<List<Map<String, Any?>>>("slots")
                        if (list == null) {
                            result.error("BAD_ARGS", ThalabLocale.pick(context, "slots مطلوبة", "slots are required"), null)
                            return@setMethodCallHandler
                        }
                        val arr = JSONArray()
                        for (item in list) {
                            val o = JSONObject()
                            o.put("key", item["key"] as? String ?: "")
                            o.put("name", item["name"] as? String ?: "")
                            o.put("at", (item["at"] as? Number)?.toLong() ?: 0L)
                            o.put("day", item["day"] as? String ?: "")
                            arr.put(o)
                        }
                        val root = JSONObject().put("slots", arr)
                        ThalabWidgetStore.saveSlots(context, root.toString())
                        ThalabWidgetUpdater.updateAll(context)
                        result.success(true)
                    }
                    "saveSnapshot" -> {
                        ThalabWidgetStore.saveSnapshot(
                            context, call.argument<String>("json")
                        )
                        ThalabWidgetUpdater.updateAll(context)
                        result.success(true)
                    }
                    "saveMusic" -> {
                        ThalabWidgetStore.saveMusic(
                            context,
                            call.argument<String>("title") ?: "",
                            call.argument<String>("subtitle") ?: "",
                            call.argument<Boolean>("playing") ?: false,
                            call.argument<Boolean>("hasTrack") ?: false,
                            (call.argument<Number>("positionMs")?.toLong()
                                ?: 0L),
                            (call.argument<Number>("durationMs")?.toLong()
                                ?: 0L)
                        )
                        ThalabWidgetUpdater.updateAll(context)
                        result.success(true)
                    }
                    "takeActions" -> {
                        result.success(ThalabWidgetStore.takeActions(context))
                    }
                    "refresh" -> {
                        ThalabWidgetUpdater.updateAll(context)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
