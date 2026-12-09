import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:murex_app/core/data/project_images.dart';

void main() {
  test('a picked image outlives the cache it came from', () async {
    final root = await Directory.systemTemp.createTemp('murex_img_');
    addTearDown(() => root.delete(recursive: true));

    final cache = Directory('${root.path}/cache')..createSync();
    final picked = File('${cache.path}/IMG_0001.jpg')
      ..writeAsBytesSync([1, 2, 3, 4, 5]);

    final base = Directory('${root.path}/docs')..createSync();
    final stored =
        await storeProjectImage(picked.path, 'local-1', baseDir: base);

    expect(stored, isNotNull);
    expect(stored!.name, 'local-1.jpg');
    expect(stored.path.startsWith(base.path), isTrue);

    cache.deleteSync(recursive: true);
    expect(File(stored.path).existsSync(), isTrue);
    expect(File(stored.path).readAsBytesSync(), [1, 2, 3, 4, 5]);

    final found = await recoverProjectImage(stored.name, baseDir: base);
    expect(found, stored.path);
  });

  test('a missing picture does not stop the project from saving', () async {
    final root = await Directory.systemTemp.createTemp('murex_img_');
    addTearDown(() => root.delete(recursive: true));
    final base = Directory('${root.path}/docs')..createSync();

    final stored = await storeProjectImage('${root.path}/not-there.jpg',
        'local-2', baseDir: base);
    expect(stored, isNull);
    expect(await recoverProjectImage('local-2.jpg', baseDir: base), isNull);
  });
}
