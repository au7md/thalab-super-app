package com.au7md.thalab_app

import android.content.Context

/**
 * لغة واجهة التطبيق كما اختارها المستخدم داخل الثعلب (عربي افتراضيًا)،
 * لا لغة النظام: تُقرأ من نفس تفضيل Flutter الذي يكتبه LocaleController
 * (`flutter.app_locale` في FlutterSharedPreferences).
 *
 * الأسطح الأصلية (إشعارات الأذان/التشغيل/التسجيل والودجات) تعمل والتطبيق
 * مقفول، فلا BuildContext ولا ARB متاحان لها؛ النص العربي يبقى حرفيًا
 * كما كان والإنجليزي بجانبه في موضع الاستعمال عبر [pick]. أسماء القنوات
 * تُحدَّث عند إعادة إنشائها، واسم التطبيق/عناوين الودجات في المانيفست
 * تتبع لغة الجهاز عبر الموارد: values-ar عربي «الثعلب»، وvalues
 * الافتراضية إنجليزي Althalab (لا values-en/strings مكرر)، لأن
 * أندرويد لا يسمح بغير ذلك.
 */
object ThalabLocale {
    fun isEnglish(context: Context): Boolean = try {
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.app_locale", null) == "en"
    } catch (e: Exception) {
        false
    }

    fun pick(context: Context, arabic: String, english: String): String =
        if (isEnglish(context)) english else arabic
}
