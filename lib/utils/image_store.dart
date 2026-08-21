import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 명함 사진을 앱 전용 폴더에 보관한다.
/// image_picker가 주는 경로는 캐시라 언제든 날아가서, 반드시 복사해 두고 그 경로를 DB에 넣는다.
class ImageStore {
  static const _folder = 'card_images';
  static final _rand = Random();

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _folder));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// [sourcePath]를 앱 폴더로 복사하고 새 경로를 돌려준다.
  static Future<String> persist(String sourcePath, {String suffix = ''}) async {
    final dir = await _dir();
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final salt = _rand.nextInt(0xFFFF).toRadixString(16).padLeft(4, '0');
    final name = suffix.isEmpty ? '${stamp}_$salt$ext' : '${stamp}_${suffix}_$salt$ext';
    final target = p.join(dir.path, name);
    await File(sourcePath).copy(target);
    return target;
  }

  /// 카드에서 떼어낸 사진 파일을 지운다. 없으면 조용히 넘어간다.
  static Future<void> remove(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // 파일이 이미 없거나 잠겨 있어도 앱 흐름을 막을 이유는 없다.
    }
  }

  static bool exists(String? path) {
    if (path == null || path.isEmpty) return false;
    return File(path).existsSync();
  }
}
