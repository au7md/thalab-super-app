import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_search.dart';

const int _now = 1700000000000;
const int _day = 24 * 60 * 60 * 1000;

Vault2Item _item({
  required String id,
  required Vault2Kind kind,
  String name = '',
  String text = '',
  String tag = '',
  String secretUser = '',
  String secretPass = '',
  bool pinned = false,
  int addedAtMs = _now,
  int openAtMs = 0,
}) => Vault2Item(
  id: id,
  kind: kind,
  name: name,
  text: text,
  tag: tag,
  secretUser: secretUser,
  secretPass: secretPass,
  pinned: pinned,
  addedAtMs: addedAtMs,
  openAtMs: openAtMs,
);

void main() {
  group('بحث الجيب', () {
    final note = _item(
      id: 'n1',
      kind: Vault2Kind.note,
      name: 'أرقام مهمة',
      text: 'رقم الحساب البنكي وكلمة السر',
      tag: 'حسابات',
    );
    final photo = _item(
      id: 'p1',
      kind: Vault2Kind.photo,
      name: 'جواز السفر.jpg',
    );
    final file = _item(id: 'f1', kind: Vault2Kind.file, name: 'عقد الشقة.pdf');
    final lockedCapsule = _item(
      id: 'c1',
      kind: Vault2Kind.capsule,
      name: 'رسالة للسنة الجاية',
      text: 'سرّي جداً: كلمة المرور هي كذا',
      openAtMs: _now + 30 * _day,
    );
    final openCapsule = _item(
      id: 'c2',
      kind: Vault2Kind.capsule,
      name: 'رسالة قديمة',
      text: 'أهلاً بك في المستقبل',
      openAtMs: _now - _day,
    );
    final all = [note, photo, file, lockedCapsule, openCapsule];

    List<String> ids(String q) =>
        searchVaultItems(all, q, nowMs: _now).map((i) => i.id).toList();

    test('يلاقي الملاحظة بالعنوان والمحتوى والوسم', () {
      expect(ids('أرقام'), ['n1']);
      expect(ids('البنكي'), ['n1']);
      expect(ids('حسابات'), ['n1']);
    });

    test('يلاقي الصورة والملف بالاسم', () {
      expect(ids('جواز'), ['p1']);
      expect(ids('عقد'), ['f1']);
    });

    test('الكبسولة المقفولة تُبحث بالعنوان فقط، لا بالمحتوى أبداً', () {
      expect(ids('للسنة'), ['c1']);
      // كلمات من داخل الرسالة المقفولة لا تطابق شيئاً.
      expect(ids('سرّي'), isEmpty);
      expect(ids('كلمة المرور'), isEmpty);
    });

    test('الكبسولة المفتوحة تُبحث بمحتواها', () {
      expect(ids('المستقبل'), ['c2']);
    });

    test('تطبيع عربي: بلا تشكيل وهمزات وتاء مربوطة', () {
      expect(ids('ارقام'), ['n1']);
      expect(ids('رساله'), containsAll(['c1', 'c2']));
    });

    test('كل كلمات الاستعلام لازم تطابق (AND عبر الحقول)', () {
      expect(ids('أرقام البنكي'), ['n1']);
      expect(ids('أرقام جواز'), isEmpty);
    });

    test('الحساب يُبحث بعنوانه ومستخدمه، وكلمة سره لا تُبحث أبداً', () {
      final account = _item(
        id: 'a1',
        kind: Vault2Kind.account,
        name: 'بنك مصر',
        secretUser: 'ahmed.bank',
        secretPass: 's3cret-pass',
      );
      expect(searchVaultItems([account], 'بنك', nowMs: _now).map((i) => i.id), [
        'a1',
      ]);
      expect(
        searchVaultItems([account], 'ahmed.bank', nowMs: _now).map((i) => i.id),
        ['a1'],
      );
      expect(searchVaultItems([account], 's3cret', nowMs: _now), isEmpty);
    });

    test('استعلام فارغ أو مسافات = بحث غير مفعّل', () {
      expect(ids(''), isEmpty);
      expect(ids('   '), isEmpty);
    });

    test('المثبّت أولاً ثم الأحدث', () {
      final a = _item(
        id: 'a',
        kind: Vault2Kind.note,
        name: 'هدف',
        addedAtMs: _now,
      );
      final b = _item(
        id: 'b',
        kind: Vault2Kind.note,
        name: 'هدف',
        addedAtMs: _now - 1000,
        pinned: true,
      );
      final c = _item(
        id: 'c',
        kind: Vault2Kind.note,
        name: 'هدف',
        addedAtMs: _now + 1000,
      );
      final found = searchVaultItems([a, b, c], 'هدف', nowMs: _now);
      expect(found.map((i) => i.id), ['b', 'c', 'a']);
    });
  });

  group('تنظيم الكبسولات', () {
    test('الجاهزة أولاً ثم الأقرب فتحاً', () {
      final soon = _item(
        id: 'soon',
        kind: Vault2Kind.capsule,
        openAtMs: _now + 2 * _day,
      );
      final later = _item(
        id: 'later',
        kind: Vault2Kind.capsule,
        openAtMs: _now + 90 * _day,
      );
      final readyOld = _item(
        id: 'readyOld',
        kind: Vault2Kind.capsule,
        openAtMs: _now - 10 * _day,
      );
      final readyNew = _item(
        id: 'readyNew',
        kind: Vault2Kind.capsule,
        openAtMs: _now - _day,
      );
      final noLock = _item(id: 'noLock', kind: Vault2Kind.capsule);
      final sorted = sortCapsulesForDisplay([
        later,
        soon,
        readyNew,
        noLock,
        readyOld,
      ], _now);
      expect(sorted.map((i) => i.id), [
        'noLock',
        'readyOld',
        'readyNew',
        'soon',
        'later',
      ]);
    });

    test('الأيام المتبقية بتقريب لأعلى وصفر للمفتوحة', () {
      final tomorrow = _item(
        id: 't',
        kind: Vault2Kind.capsule,
        openAtMs: _now + _day ~/ 2,
      );
      final in30 = _item(
        id: 'm',
        kind: Vault2Kind.capsule,
        openAtMs: _now + 30 * _day,
      );
      final open = _item(
        id: 'o',
        kind: Vault2Kind.capsule,
        openAtMs: _now - _day,
      );
      expect(vaultCapsuleDaysLeft(tomorrow, _now), 1);
      expect(vaultCapsuleDaysLeft(in30, _now), 30);
      expect(vaultCapsuleDaysLeft(open, _now), 0);
      expect(vaultCapsuleIsOpen(open, _now), isTrue);
      expect(vaultCapsuleIsOpen(in30, _now), isFalse);
    });
  });
}
