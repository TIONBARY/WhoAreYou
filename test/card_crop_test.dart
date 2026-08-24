import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/card_crop.dart';
import 'package:way/utils/card_detector.dart';
import 'package:way/utils/quad_transform.dart';
import 'package:way/widgets/cropped_photo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CardCrop', () {
    const crop = CardCrop(
      topLeft: Offset(0.12, 0.24),
      topRight: Offset(0.88, 0.21),
      bottomRight: Offset(0.9, 0.73),
      bottomLeft: Offset(0.1, 0.7),
    );

    test('문자열로 저장했다 읽어도 같은 영역이다', () {
      expect(CardCrop.parse(crop.encode()), crop);
    });

    test('값이 없거나 깨졌으면 null이다', () {
      expect(CardCrop.parse(null), isNull);
      expect(CardCrop.parse(''), isNull);
      expect(CardCrop.parse('0,0,1,0,1,1'), isNull);
      expect(CardCrop.parse('a,b,c,d,e,f,g,h'), isNull);
    });

    test('사진 전체를 가리키는지 구분한다', () {
      expect(CardCrop.full.isFull, isTrue);
      expect(crop.isFull, isFalse);
    });

    test('모서리가 서로 넘어가면 걸러낸다', () {
      expect(crop.isSane, isTrue);
      // 우상단을 왼쪽 끝까지 끌어 나비넥타이로 만든 경우
      expect(crop.withCorner(1, const Offset(0.02, 0.24)).isSane, isFalse);
    });
  });

  group('quadToRect', () {
    test('기울어진 사각형의 네 모서리가 직사각형 모서리에 정확히 얹힌다', () {
      final quad = [
        const Offset(120, 240),
        const Offset(880, 190),
        const Offset(910, 720),
        const Offset(90, 690),
      ];
      final matrix = quadToRect(quad, 360, 200);
      final expected = [
        Offset.zero,
        const Offset(360, 0),
        const Offset(360, 200),
        const Offset(0, 200),
      ];
      for (var i = 0; i < 4; i++) {
        final moved = transformPoint(matrix, quad[i]);
        expect(moved.dx, closeTo(expected[i].dx, 0.01));
        expect(moved.dy, closeTo(expected[i].dy, 0.01));
      }
    });

    test('가운데 점도 원근에 맞게 안쪽으로 들어온다', () {
      final quad = [
        const Offset(0, 0),
        const Offset(100, 20),
        const Offset(100, 80),
        const Offset(0, 100),
      ];
      final matrix = quadToRect(quad, 100, 100);
      final center = transformPoint(matrix, const Offset(50, 50));
      expect(center.dx, greaterThan(0));
      expect(center.dx, lessThan(100));
      expect(center.dy, greaterThan(0));
      expect(center.dy, lessThan(100));
    });
  });

  group('CroppedPhoto', () {
    testWidgets('잡아 둔 영역이 카드 사각형에 정확히 얹힌다', (tester) async {
      const crop = CardCrop(
        topLeft: Offset(0.15, 0.30),
        topRight: Offset(0.85, 0.26),
        bottomRight: Offset(0.87, 0.74),
        bottomLeft: Offset(0.13, 0.70),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 360,
              height: 200,
              // 파일은 없어도 된다. 여기서 보는 건 영역을 펴는 변환 행렬이다.
              child: CroppedPhoto(file: File('없는파일.png'), crop: crop),
            ),
          ),
        ),
      );

      final transform = tester.widget<Transform>(find.byType(Transform));
      const expected = [
        Offset.zero,
        Offset(360, 0),
        Offset(360, 200),
        Offset(0, 200),
      ];
      for (var i = 0; i < 4; i++) {
        // 원본은 1000x1000 가상 캔버스에 깔린다.
        final moved = transformPoint(transform.transform, crop.corners[i] * 1000);
        expect(moved.dx, closeTo(expected[i].dx, 0.01));
        expect(moved.dy, closeTo(expected[i].dy, 0.01));
      }
    });
  });

  group('CardDetector', () {
    test('배경 위에 놓인 명함의 네 모서리를 찾는다', () async {
      final bytes = await _photoWithCard(
        size: const Size(400, 300),
        card: const Rect.fromLTRB(60, 90, 340, 230),
      );
      final result = await CardDetector.detectBytes(bytes);

      expect(result.detected, isTrue, reason: '자동 검출이 실패했다');
      expect(result.imageSize, const Size(400, 300));

      final corners = result.crop.corners;
      const expected = [
        Offset(60 / 400, 90 / 300),
        Offset(340 / 400, 90 / 300),
        Offset(340 / 400, 230 / 300),
        Offset(60 / 400, 230 / 300),
      ];
      for (var i = 0; i < 4; i++) {
        expect(corners[i].dx, closeTo(expected[i].dx, 0.03));
        expect(corners[i].dy, closeTo(expected[i].dy, 0.03));
      }
    });

    test('못 찾으면 가운데에 명함 비율 사각형을 돌려준다', () {
      final crop = CardDetector.defaultCrop(const Size(1200, 1600));
      final width = crop.topRight.dx - crop.topLeft.dx;
      final height = crop.bottomLeft.dy - crop.topLeft.dy;
      // 정규화 비율에 이미지 비율을 곱하면 실제 화면 비율이 된다.
      expect((width * 1200) / (height * 1600), closeTo(90 / 50, 0.01));
      expect(crop.topLeft.dx, closeTo(1 - crop.topRight.dx, 0.001));
    });
  });
}

/// 어두운 배경 위에 밝은 명함 한 장을 올린 PNG를 만든다.
Future<Uint8List> _photoWithCard({required Size size, required Rect card}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = const Color(0xFF20242A),
  );
  canvas.drawRect(
    card,
    Paint()
      ..color = const Color(0xFFF3F1EC)
      ..isAntiAlias = false,
  );
  // 명함 안쪽 글자 자리. 테두리 말고 다른 선도 있는 상태를 만들어 둔다.
  canvas.drawRect(
    Rect.fromLTWH(card.left + 24, card.top + 30, card.width * 0.45, 10),
    Paint()..color = const Color(0xFF3A3F46),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
