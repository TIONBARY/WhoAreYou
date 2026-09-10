import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/back_design.dart';
import 'package:way/models/business_card.dart';
import 'package:way/widgets/card_3d.dart';

/// 3D 명함이 각도별로 어떻게 그려지는지 눈으로 확인하기 위한 골든.
/// `flutter test --update-goldens test/preview_golden.dart`로 이미지를 새로 뽑는다.
///
/// 사진 없이 카드 색만 있는 상태를 쓴다. 사진은 기기마다 다르고 테스트에 끌어오기도
/// 번거로운데, 여기서 보려는 건 두께·광택·그림자·회전이라 빈 면으로도 다 보인다.
void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  final card = BusinessCard(
    id: 1,
    accentColor: 0xFF2E5BFF,
    createdAt: now,
    updatedAt: now,
  );

  Widget host(Widget child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFF4F5F7),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: child,
            ),
          ),
        ),
      );

  Future<void> shoot(
    WidgetTester tester,
    String name,
    double degY,
    double degX, {
    BusinessCard? subject,
  }) async {
    await tester.pumpWidget(host(Card3DView(
      card: subject ?? card,
      initialRotationY: degY * math.pi / 180,
      initialRotationX: degX * math.pi / 180,
    )));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('정면', (t) => shoot(t, 'card_00_front', 0, 0));
  testWidgets('살짝 기울임', (t) => shoot(t, 'card_01_tilt', 18, 9));
  testWidgets('45도', (t) => shoot(t, 'card_02_45deg', 45, 6));
  testWidgets('거의 옆면', (t) => shoot(t, 'card_03_edge', 80, 0));
  testWidgets('뒷면', (t) => shoot(t, 'card_04_back', 205, -8));

  // 앞면만 있는 명함에 그려 준 뒷면. 로고는 앞면 사진에서 떠 오는 것이라 여기서는
  // 사진이 없어 안 나오고, 글자 앉힘새와 바탕색만 본다.
  final designed = card.copyWith(
    backDesign: const BackDesign(
      company: '고려휴먼스',
      tagline: 'KORYO HUMANS Co., Ltd.',
      background: 0xFFF5F1E8,
      layout: BackLayout.nameOnly,
    ),
  );
  testWidgets(
    '그려 준 뒷면',
    (t) => shoot(t, 'card_05_designed_back', 205, -8, subject: designed),
  );
}
