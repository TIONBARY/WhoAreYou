import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/utils/logo_finder.dart';

/// 로고 검출. 명함을 반듯하게 편 그림이 들어온다고 보고 만든 그림으로 시험한다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 왼쪽 위 로고 자리와, 아래쪽 글자 두 줄.
  const logoBox = Rect.fromLTRB(30, 25, 90, 80);
  const textBoxes = [
    Rect.fromLTWH(30, 120, 200, 12),
    Rect.fromLTWH(30, 145, 150, 10),
  ];
  const size = Size(360, 200);

  List<Rect> normalized(List<Rect> boxes) => [
        for (final b in boxes)
          Rect.fromLTRB(
            b.left / size.width,
            b.top / size.height,
            b.right / size.width,
            b.bottom / size.height,
          ),
      ];

  test('글자를 뺀 자리에서 로고 덩어리를 집는다', () async {
    final bytes = await _cardImage(
      size: size,
      background: const Color(0xFFFFFFFF),
      marks: [logoBox, ...textBoxes],
    );

    final result = await LogoFinder.findBytes(bytes, normalized(textBoxes));

    expect(result.found, isTrue, reason: '로고를 못 찾았다');
    final logo = result.logo!;
    expect(logo.center.dx, closeTo(logoBox.center.dx / size.width, 0.04));
    expect(logo.center.dy, closeTo(logoBox.center.dy / size.height, 0.04));
    expect(logo.width, closeTo(logoBox.width / size.width, 0.06));
    expect(logo.height, closeTo(logoBox.height / size.height, 0.06));
  });

  test('글자 자리를 알려 주면 글자는 로고 후보에서 빠진다', () async {
    // 로고 없이 글자만 있는 명함.
    final bytes = await _cardImage(
      size: size,
      background: const Color(0xFFFFFFFF),
      marks: textBoxes,
    );

    // 자리를 안 알려 주면 글자 덩어리가 로고로 잡힌다.
    expect((await LogoFinder.findBytes(bytes, const [])).found, isTrue);
    // 알려 주면 남는 게 없다.
    expect((await LogoFinder.findBytes(bytes, normalized(textBoxes))).found, isFalse);
  });

  test('아무것도 안 찍힌 면에서는 로고를 만들어 내지 않는다', () async {
    final bytes = await _cardImage(
      size: size,
      background: const Color(0xFFFFFFFF),
      marks: const [],
    );
    expect((await LogoFinder.findBytes(bytes, const [])).found, isFalse);
  });

  test('명함 바탕색을 알아본다', () async {
    const cream = Color(0xFFF5F1E8);
    final bytes = await _cardImage(size: size, background: cream, marks: [logoBox]);

    final result = await LogoFinder.findBytes(bytes, const []);
    expect(result.background, cream.toARGB32());
  });

  test('바탕이 어두워도 밝은 로고를 집는다', () async {
    final bytes = await _cardImage(
      size: size,
      background: const Color(0xFF14181F),
      marks: [logoBox],
      ink: const Color(0xFFF3F4F6),
    );

    final result = await LogoFinder.findBytes(bytes, const []);
    expect(result.found, isTrue);
    expect(result.logo!.center.dx, closeTo(logoBox.center.dx / size.width, 0.04));
  });
}

/// 바탕 위에 사각형 몇 개를 찍은 PNG. 안티앨리어싱을 끄고 그려 경계가 흐려지지 않게 한다.
Future<Uint8List> _cardImage({
  required Size size,
  required Color background,
  required List<Rect> marks,
  Color ink = const Color(0xFF1B1F26),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  canvas.drawRect(Offset.zero & size, Paint()..color = background);
  for (final mark in marks) {
    canvas.drawRect(
      mark,
      Paint()
        ..color = ink
        ..isAntiAlias = false,
    );
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
