# قواعد R8 لتطبيق الثعلب.
# الهدف: تقليص الحجم من غير كسر أي شيء يعتمد على الانعكاس.
# أي حزمة اتكسرت وقت التشغيل، أضف قاعدتها هنا بدل ما تقفل R8 كله.

# فلاتر ومحركها
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# الإضافات اللي بتستخدم الانعكاس أو الـJNI
-keep class com.dexterous.** { *; }            # flutter_local_notifications
-keep class com.google.gson.** { *; }          # gson داخل الإشعارات
-keep class com.baseflow.** { *; }             # geolocator
-keep class com.fluttercandies.** { *; }       # photo_manager
-keep class com.it_nomads.** { *; }            # flutter_secure_storage
-keep class io.flutter.plugins.localauth.** { *; }
-keep class com.ryanheise.** { *; }            # just_audio
-keep class com.llfbandit.** { *; }            # audio_session / just_audio
-keep class androidx.media3.** { *; }          # تحرير الفيديو (MediaToolsChannel)

# قنوات المنصة في التطبيق (MainActivity وما شابهها) — أسماء بتتنادى من Dart
-keep class com.au7md.thalab_app.** { *; }

# Kotlin
-dontwarn kotlin.**
-dontwarn kotlinx.**

# سلوك آمن مع الأخطاء الغامضة بدل الكسر الصامت
-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*
