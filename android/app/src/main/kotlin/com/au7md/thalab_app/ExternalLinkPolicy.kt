package com.au7md.thalab_app

/**
 * سياسة الروابط الخارجية على الناحية الأصلية: قائمة سماح مغلقة.
 *
 * قناة `openExternalUrl` مدخلها الوحيد شاشة «عن المطور»، والروابط
 * المعلنة فيها أربعة بس. الحارس هنا دفاع ثانٍ مستقل عن بوابة Dart
 * (`developer_link_policy.dart`): حتى لو وصلت القناةَ قيمة غلط أو
 * مسرّبة من أي مسار مستقبلي، ما بيفتحش غير الروابط الأربعة حرفيًا.
 *
 * المطابقة الحرفية مقصودة: بتقفل مخططات خطرة
 * (intent/file/tel/sms/javascript/content…)، ونطاقات شبيهة، وأي
 * رابط شايل query/fragment/بيانات اعتماد أو توكن. إضافة وسيلة
 * تواصل جديدة قرار مقصود بيحصل بتعديل القائمة دي وقائمة Dart
 * معًا ومراجعتهما، مش بتمرير نص جاي من برة. اختبار العقد
 * (`test/external_link_policy_contract_test.dart`) بيفرض تطابق
 * القائمتين حرفيًا.
 */
object ExternalLinkPolicy {
    /** الروابط الأربعة المعلنة حرفيًا، بلا أي معاملات. */
    val allowedUrls: Set<String> = setOf(
        "https://wa.me/201124539443",
        "https://www.facebook.com/au7md",
        "https://www.instagram.com/au7md",
        "https://t.me/au7md",
    )

    /** هل [url] واحد من الروابط المعلنة حرفيًا؟ */
    fun isAllowed(url: String?): Boolean = url != null && url in allowedUrls

    /**
     * مسار منفصل لمحتوى QR الذي صنّفه Dart آمنًا وأكّده المستخدم
     * صراحةً في حوار يعرض العنوان كاملًا: مخططات آمنة فقط، فلا
     * intent/file/content/javascript ولا مسافات/تحكم. قائمة المطوّر
     * الحرفية أعلاه لا تتسع بهذا المسار.
     */
    private val userConfirmedSchemes: Set<String> =
        setOf("https", "http", "mailto", "tel", "sms", "geo")

    fun isUserConfirmedAllowed(url: String?): Boolean {
        if (url.isNullOrBlank() || url.any { it.isWhitespace() || it.isISOControl() }) {
            return false
        }
        val scheme = url.substringBefore(':', "").lowercase()
        return scheme in userConfirmedSchemes && url.length > scheme.length + 1
    }
}
