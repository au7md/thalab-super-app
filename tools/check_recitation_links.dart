import 'dart:async';
import 'dart:io';

import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/recitations_catalog.dart';

Future<void> main(List<String> args) async {
  final timeoutSeconds =
      int.tryParse(
        args.isEmpty ? '' : args.first.replaceFirst('--timeout=', ''),
      ) ??
      12;
  final timeout = Duration(seconds: timeoutSeconds);
  final urls = <String>[
    for (final reciter in kQuranReciters)
      for (var surah = 1; surah <= 114; surah++)
        quranSurahAudioUrl(surah, edition: reciter.edition),
    for (final item in kAudioCatalog) item.streamUrl,
  ];
  final client = HttpClient()..maxConnectionsPerHost = 8;
  var passed = 0;
  final failures = <String>[];

  Future<void> check(String url) async {
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(timeout);
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
      final response = await request.close().timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 400) {
        failures.add('$url (${response.statusCode})');
      } else {
        passed++;
      }
      await response.listen((_) {}).cancel();
    } catch (error) {
      failures.add('$url (${error.runtimeType})');
    }
  }

  try {
    for (var start = 0; start < urls.length; start += 24) {
      await Future.wait(
        urls.skip(start).take(24).map(check),
        eagerError: false,
      );
    }
  } finally {
    client.close(force: true);
  }

  stdout.writeln('Checked ${urls.length} catalog URLs; passed $passed.');
  for (final failure in failures.take(30)) {
    stderr.writeln('FAIL $failure');
  }
  if (failures.length > 30) {
    stderr.writeln('... ${failures.length - 30} additional failures');
  }
  if (failures.isNotEmpty) exitCode = 1;
}
