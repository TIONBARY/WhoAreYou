import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/back_design.dart';
import 'package:way/models/business_card.dart';
import 'package:way/widgets/card_face.dart';
import 'package:way/widgets/designed_back.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  BusinessCard cardWith(BackDesign? design, {String? backPhoto}) => BusinessCard(
        frontImagePath: '/tmp/way-not-there-front.jpg',
        backImagePath: backPhoto,
        backDesign: design,
        createdAt: now,
        updatedAt: now,
      );

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(width: 360, height: 200, child: child),
            ),
          ),
        ),
      );

  group('DesignedBack', () {
    testWidgets('회사명을 뒷면에 쓴다', (tester) async {
      await pump(
        tester,
        DesignedBack(
          card: cardWith(null),
          design: const BackDesign(company: '고려휴먼스'),
          scale: 1,
        ),
      );
      expect(find.text('고려휴먼스'), findsOneWidget);
    });

    testWidgets('부제도 같이 쓴다', (tester) async {
      await pump(
        tester,
        DesignedBack(
          card: cardWith(null),
          design: const BackDesign(company: '고려휴먼스', tagline: 'KORYO HUMANS'),
          scale: 1,
        ),
      );
      expect(find.text('KORYO HUMANS'), findsOneWidget);
    });

    testWidgets('로고만 보기로 하면 글자를 안 쓴다', (tester) async {
      await pump(
        tester,
        DesignedBack(
          card: cardWith(null),
          design: const BackDesign(
            company: '고려휴먼스',
            logo: Rect.fromLTRB(0.1, 0.1, 0.3, 0.35),
            layout: BackLayout.logoOnly,
          ),
          scale: 1,
        ),
      );
      expect(find.text('고려휴먼스'), findsNothing);
    });

    testWidgets('앞면 사진이 없으면 로고를 그리지 않고 상호만 남는다', (tester) async {
      // 파일이 사라진 상황. 카드가 깨지지 않고 글자만 남아야 한다.
      await pump(
        tester,
        DesignedBack(
          card: cardWith(null),
          design: const BackDesign(
            company: '고려휴먼스',
            logo: Rect.fromLTRB(0.1, 0.1, 0.3, 0.35),
          ),
          scale: 1,
        ),
      );
      expect(find.text('고려휴먼스'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CardFace가 언제 그려 둔 뒷면을 쓰는가', () {
    const design = BackDesign(company: '고려휴먼스');

    testWidgets('뒷면에 사진이 없으면 그려 둔 뒷면을 쓴다', (tester) async {
      await pump(tester, CardFace(card: cardWith(design), side: CardSide.back));
      expect(find.byType(DesignedBack), findsOneWidget);
    });

    testWidgets('앞면에는 절대 쓰지 않는다', (tester) async {
      await pump(tester, CardFace(card: cardWith(design), side: CardSide.front));
      expect(find.byType(DesignedBack), findsNothing);
    });

    testWidgets('그려 둔 뒷면이 없으면 예전처럼 빈 면이다', (tester) async {
      await pump(tester, CardFace(card: cardWith(null), side: CardSide.back));
      expect(find.byType(DesignedBack), findsNothing);
      expect(find.byIcon(Icons.badge_outlined), findsOneWidget);
    });
  });
}
