import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('pm mock', (t) async {
    final dir = Directory('${Platform.environment['HOME']}/poster/nature');
    final files = dir.listSync().whereType<File>().toList()..sort((a,b)=>a.path.compareTo(b.path));
    print('nature files: ${files.length}');
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Map<String,dynamic> asset(int i) => {
      'id': 'a$i', 'type': 1, 'width': 700, 'height': 700, 'duration': 0,
      'title': files[i % files.length].uri.pathSegments.last,
      'createDt': now - i * 3600, 'modifiedDt': now - i * 3600,
      'mimeType': 'image/jpeg', 'isFavorite': i == 1, 'relativePath': '/DCIM/Camera',
      'orientation': 0, 'subtype': 0,
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.fluttercandies/photo_manager'),
      (call) async {
        print('PM call: ${call.method}');
        switch (call.method) {
          case 'requestPermissionExtend':
            return 3;
          case 'getAssetPathList':
            return {'data': [
              {'id': 'all', 'name': 'Recent', 'type': 0, 'assetCount': files.length,
               'modified': now, 'isAll': true, 'albumType': 1,
               'darwinAssetCollectionType': 0, 'darwinAssetCollectionSubtype': 0},
            ]};
          case 'getAssetListPaged':
            return {'data': [for (var i = 0; i < files.length; i++) asset(i)], 'totalCount': files.length};
          case 'getAssetCountFromPath':
            return files.length;
          case 'getThumb':
            final id = (call.arguments as Map)['id'] as String;
            final idx = int.parse(id.substring(1));
            return files[idx % files.length].readAsBytesSync();
          case 'startChangeNotify':
          case 'stopChangeNotify':
            return true;
          case 'log':
            return null;
          default:
            return null;
        }
      },
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    print('mock installed');
  });
}
