import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/card_crop.dart';
import '../widgets/card_face.dart';
import 'quad_transform.dart';

/// 잡아 둔 명함 영역만 반듯하게 펴서 임시 PNG로 뽑는다.
///
/// 글자를 읽히려고 만드는 그림이다. 배경·손가락이 빠지고 기울기까지 펴져서 들어가니
/// 원본 사진을 그대로 OCR에 넣는 것보다 훨씬 잘 읽힌다.
/// 화면에 그릴 때와 같은 [quadToRect] 변환을 쓰므로 보이는 그림과 읽히는 그림이 같다.
class CardSnapshot {
  CardSnapshot._();

  /// 뽑아낼 가로 픽셀. 명함 글씨가 뭉개지지 않을 만큼은 되어야 한다.
  ///
  /// 읽어 낸 글자 자리를 0~1로 되돌리려면 부르는 쪽도 이 크기를 알아야 해서 열어 뒀다.
  static const int width = 1600;

  /// 명함 비율에 맞춘 세로 픽셀.
  static int get height => (width / kCardAspectRatio).round();

  /// 만들어진 임시 파일 경로. 실패하면 null.
  /// **다 쓰고 나면 [dispose]로 지울 것.** 임시 폴더에 쌓인다.
  static Future<String?> render(String imagePath, CardCrop? crop) async {
    final ui.Image image;
    try {
      final bytes = await File(imagePath).readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(buffer);
      final frame = await codec.getNextFrame();
      image = frame.image;
      codec.dispose();
    } on Exception {
      return null;
    }

    final target = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, target);
    // 인식기가 여백을 배경으로 보게 흰 바닥을 깔아 둔다.
    canvas.drawRect(target, Paint()..color = const Color(0xFFFFFFFF));

    final paint = Paint()..filterQuality = FilterQuality.high;
    if (crop == null || crop.isFull) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        target,
        paint,
      );
    } else {
      final quad = crop.corners
          .map((c) => Offset(c.dx * image.width, c.dy * image.height))
          .toList();
      canvas.transform(quadToRect(quad, target.width, target.height).storage);
      canvas.drawImage(image, Offset.zero, paint);
    }

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(width, height);
    picture.dispose();
    image.dispose();

    final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
    rendered.dispose();
    if (data == null) return null;

    try {
      final dir = await getTemporaryDirectory();
      final file = File(p.join(
        dir.path,
        'way_read_${DateTime.now().millisecondsSinceEpoch}.png',
      ));
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      return file.path;
    } on FileSystemException {
      return null;
    }
  }

  static Future<void> dispose(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // 임시 파일이라 못 지워도 그냥 넘어간다.
    }
  }
}
