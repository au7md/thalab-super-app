import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'gallery_dupes.dart';

/// تنفيذ تحقق المكررات خارج isolate الواجهة (GAL-19).
///
/// قبلها كانت القراءة والبصمة تسلسليتين على isolate الواجهة،
/// والإلغاء راية تُفحص بين الأصول فقط: قراءة عالقة تُبقي مؤشر
/// «جارٍ التحقق» معلّقًا، ومغادرة الشاشة لا توقف شيئًا فعليًا.
/// هنا دفعة واحدة في isolate عامل يقرأ العينات ويبصمها ويرسل
/// نتيجة كل أصل فور جهوزها، والإلغاء قتل فوري للـisolate
/// ([GalleryDupVerifier.cancel]) لا انتظار لانتهاء القراءة.
///
/// ختم التعديل: كل مهمة تحمل ختم الدليل المعروف (حجم + وقت
/// تعديل) إن وجد؛ تطابق الختم مع stat الحالي يعني «لم يتغير»
/// فلا تُقرأ العينة أصلًا، واختلافه يعني دليلًا باطلًا تُعاد
/// قراءته. وتغيّر الملف أثناء القراءة نفسها (stat قبل/بعد)
/// يرجع unreadable بدل دليل يصف خليطًا من نسختين.
class GalleryDupVerifyJob {
  final String id;
  final String path;

  /// ختم الدليل السابق إن وجد (للكشف عن عدم التغير بلا قراءة).
  final int? knownSizeBytes;
  final int? knownModifiedMillis;
  const GalleryDupVerifyJob({
    required this.id,
    required this.path,
    this.knownSizeBytes,
    this.knownModifiedMillis,
  });
}

class GalleryDupVerifyResult {
  final String id;

  /// الدليل الجديد عند إعادة القراءة؛ null عند [unchanged]
  /// (الدليل السابق ما زال صالحًا) أو [unreadable].
  final GalleryDupEvidence? evidence;

  /// الختم المعروف ما زال يطابق الملف: لا قراءة حدثت.
  final bool unchanged;

  /// تعذّرت القراءة أو تغيّر الملف أثناءها: لا حكم، وأي دليل
  /// سابق لهذا الأصل باطل يجب إسقاطه.
  final bool unreadable;
  const GalleryDupVerifyResult._(
    this.id, {
    this.evidence,
    this.unchanged = false,
    this.unreadable = false,
  });
}

/// مقبض دفعة تحقق واحدة. الاستعمال الواحد مقصود: دفعة جديدة
/// بمقبض جديد، وإلغاء القديم قبل بدء الجديد مسؤولية الشاشة.
class GalleryDupVerifier {
  Isolate? _isolate;
  ReceivePort? _port;
  StreamController<GalleryDupVerifyResult>? _controller;
  bool _cancelled = false;

  /// بث نتائج بترتيب المهام، ينتهي باكتمال الدفعة أو [cancel].
  Stream<GalleryDupVerifyResult> run(List<GalleryDupVerifyJob> jobs) {
    final controller = StreamController<GalleryDupVerifyResult>(
      onCancel: cancel,
    );
    _controller = controller;
    if (jobs.isEmpty) {
      controller.close();
      return controller.stream;
    }
    final port = ReceivePort();
    _port = port;
    port.listen((message) {
      if (_cancelled || controller.isClosed) return;
      final list = message as List<Object?>;
      if (list.first == 'done') {
        _finish();
        return;
      }
      controller.add(
        GalleryDupVerifyResult._(
          list[0] as String,
          evidence: list[1] == 'evidence'
              ? GalleryDupEvidence(
                  list[2] as int,
                  list[3] as String,
                  list[4] as int,
                )
              : null,
          unchanged: list[1] == 'unchanged',
          unreadable: list[1] == 'unreadable',
        ),
      );
    });
    Isolate.spawn<List<Object?>>(_dupVerifyWorker, [
      port.sendPort,
      [
        for (final j in jobs)
          [j.id, j.path, j.knownSizeBytes, j.knownModifiedMillis],
      ],
    ]).then((isolate) {
      _isolate = isolate;
      // أُلغي قبل أن يجهز الـisolate: اقتله فورًا بدل تركه يعمل.
      if (_cancelled) isolate.kill(priority: Isolate.immediate);
    }, onError: (Object _) => _finish());
    return controller.stream;
  }

  /// إلغاء فعلي: قتل الـisolate العامل الآن وإنهاء البث، لا
  /// انتظار لقراءة جارية. آمن التكرار وبعد الاكتمال.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _isolate?.kill(priority: Isolate.immediate);
    _finish();
  }

  void _finish() {
    _port?.close();
    _port = null;
    final controller = _controller;
    _controller = null;
    if (controller != null && !controller.isClosed) controller.close();
  }
}

/// عامل الـisolate: stat، فحص الختم، قراءة العينات متزامنة
/// (حجب هذا الـisolate وحده)، بصمة، stat ثانٍ لكشف تغير أثناء
/// القراءة. كل رسالة [id, kind, ...] وأخيرًا ['done'].
void _dupVerifyWorker(List<Object?> args) {
  final send = args[0] as SendPort;
  final jobs = args[1] as List<Object?>;
  for (final raw in jobs) {
    final job = raw as List<Object?>;
    final id = job[0] as String;
    try {
      final file = File(job[1] as String);
      final before = file.statSync();
      final size = before.size;
      final modifiedMillis = before.modified.millisecondsSinceEpoch;
      if (before.type != FileSystemEntityType.file || size <= 0) {
        send.send([id, 'unreadable']);
        continue;
      }
      final knownSize = job[2] as int?;
      final knownModified = job[3] as int?;
      if (knownSize != null &&
          knownModified != null &&
          knownModified != 0 &&
          knownSize == size &&
          knownModified == modifiedMillis) {
        send.send([id, 'unchanged']);
        continue;
      }
      final raf = file.openSync();
      try {
        final chunks = <List<int>>[];
        var short = false;
        for (final (start, end) in galleryDupSampleRanges(size)) {
          raf.setPositionSync(start);
          final bytes = raf.readSync(end - start);
          if (bytes.length != end - start) {
            short = true; // ملف تغيّر/قُصّ أثناء القراءة
            break;
          }
          chunks.add(bytes);
        }
        if (short) {
          send.send([id, 'unreadable']);
          continue;
        }
        final after = file.statSync();
        if (after.size != size ||
            after.modified.millisecondsSinceEpoch != modifiedMillis) {
          send.send([id, 'unreadable']);
          continue;
        }
        send.send([
          id,
          'evidence',
          size,
          galleryDupFingerprint(size, chunks),
          modifiedMillis,
        ]);
      } finally {
        raf.closeSync();
      }
    } on Object {
      // نتيجة صريحة للواجهة: غير مقروء، لا دليل بائت.
      send.send([id, 'unreadable']);
    }
  }
  send.send(['done']);
}
