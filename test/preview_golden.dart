import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/business_card.dart';
import 'package:way/widgets/card_3d.dart';

/// 3D 명함이 각도별로 어떻게 그려지는지 눈으로 확인하기 위한 골든.
/// `flutter test --update-goldens test/preview_golden_test.dart`로 이미지를 새로 뽑는다.
void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  final card = BusinessCard(
    id: 1,
    name: '김철수',
    company: 'KORYO HUMANS',
    department: '경영지원팀',
    jobTitle: '팀장',
    mobile: '010-1234-5678',
    email: 'chulsoo@koryo.co.kr',
    website: 'koryohumans.co.kr',
    address: '대구광역시 동구 동대구로 000',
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

  Future<void> shoot(WidgetTester tester, String name, double degY, double degX) async {
    await tester.pumpWidget(host(Card3DView(
      card: card,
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
}
