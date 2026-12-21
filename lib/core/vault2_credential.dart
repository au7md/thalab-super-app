/// طريقة قفل الخزنة التي يختارها المستخدم عند أول فتح (محاكاة
/// معتمدة 2026-12-19): ٤/٥/٦ أرقام، نمط رسم، أو نص/عبارة.
///
/// التوافق: الخزنات القائمة بلا مفتاح طريقة محفوظ هي ٦ أرقام
/// كما كانت، وسرّها يفتح كما هو بلا مسح ولا ترحيل. الطريقة
/// المحفوظة تلميح واجهة فقط (أي شاشة إدخال تظهر)، وليست سرًّا
/// ولا جزءًا من الاشتقاق: السر نفسه هو ما يدخل PBKDF2 كما كان،
/// فتغيير الطريقة لاحقًا يعيد لفّ DEK بالسر الجديد فقط.
enum Vault2CredentialMethod {
  pin4('pin4', 4),
  pin5('pin5', 5),
  pin6('pin6', 6),
  pattern('pattern', 0),
  text('text', 0);

  const Vault2CredentialMethod(this.storageValue, this.pinLength);

  /// قيمة التخزين الثابتة؛ لا تُغيَّر بعد الشحن.
  final String storageValue;

  /// طول الرقم لطرق الأرقام، وصفر للنمط والنص.
  final int pinLength;

  bool get isPin => pinLength > 0;

  /// غياب القيمة أو قيمة غير معروفة = خزنة قائمة برقم ٦.
  static Vault2CredentialMethod fromStorage(String? value) => values.firstWhere(
    (m) => m.storageValue == value,
    orElse: () => Vault2CredentialMethod.pin6,
  );
}

/// قواعد قبول السر لكل طريقة، بدقة المحاكاة: نمط من ٤ نقاط
/// على الأقل، ونص/عبارة من ٨ أحرف على الأقل.
abstract final class Vault2Credential {
  static const int patternMinPoints = 4;
  static const int textMinLength = 8;

  /// ترميز النمط: تسلسل نقاط الشبكة ٣×٣ (٠..٨) بلا تكرار،
  /// مثل «٠١٤٧» بعد تطبيع الأرقام العربية إلى لاتينية.
  static bool isValid(Vault2CredentialMethod method, String secret) {
    switch (method) {
      case Vault2CredentialMethod.pin4:
      case Vault2CredentialMethod.pin5:
      case Vault2CredentialMethod.pin6:
        return secret.length == method.pinLength &&
            secret.split('').every((c) => '0123456789'.contains(c));
      case Vault2CredentialMethod.pattern:
        if (secret.length < patternMinPoints || secret.length > 9) {
          return false;
        }
        final points = secret.split('');
        return points.every((c) => '012345678'.contains(c)) &&
            points.toSet().length == points.length;
      case Vault2CredentialMethod.text:
        return secret.trim().length >= textMinLength;
    }
  }

  /// الضعيف المرفوض: رقم مكرر كله، نمط خط مستقيم واحد
  /// (صف/عمود/قطر كامل)، أو نص حرف واحد مكرر.
  static bool isWeak(Vault2CredentialMethod method, String secret) {
    if (!isValid(method, secret)) return false;
    final chars = secret.trim().split('');
    if (chars.toSet().length == 1) return true;
    if (method == Vault2CredentialMethod.pattern) {
      const straight = {
        '012',
        '210',
        '345',
        '543',
        '678',
        '876',
        '036',
        '630',
        '147',
        '741',
        '258',
        '852',
        '048',
        '840',
        '246',
        '642',
      };
      return straight.contains(secret);
    }
    return false;
  }
}
