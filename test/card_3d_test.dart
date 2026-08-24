import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/business_card.dart';
import 'package:way/widgets/card_3d.dart';
import 'package:way/widgets/card_face.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  final card = BusinessCard(
    id: 1,
    accentColor: 0xFF2E5BFF,
    createdAt: now,
    updatedAt: now,
  );

  Widget host(Widget child) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 320, child: child),
          ),
        ),
      );

  /// 지금 화면에 그려진 면. 뷰어는 보이는 쪽 한 면만 렌더링하므로 하나뿐이다.
  CardSide visibleSide(WidgetTester tester) =>
      tester.widget<CardFace>(find.byType(CardFace)).side;

  testWidgets('처음에는 앞면이 보인다', (tester) async {
    await tester.pumpWidget(host(Card3DView(card: card)));
    await tester.pumpAndSettle();

    expect(visibleSide(tester), CardSide.front);
  });

  testWidgets('flip()을 부르면 뒷면으로 넘어간다', (tester) async {
    final key = GlobalKey<Card3DViewState>();
    CardSide? reported;

    await tester.pumpWidget(
      host(Card3DView(key: key, card: card, onSideChanged: (s) => reported = s)),
    );
    await tester.pumpAndSettle();

    key.currentState!.flip();
    await tester.pumpAndSettle();

    expect(reported, CardSide.back);
    expect(visibleSide(tester), CardSide.back);
  });

  testWidgets('가로로 세게 밀면 뒤집히고, 살짝 밀면 앞면으로 되돌아온다', (tester) async {
    final key = GlobalKey<Card3DViewState>();
    await tester.pumpWidget(host(Card3DView(key: key, card: card)));
    await tester.pumpAndSettle();

    // 살짝 민 뒤 놓으면 원래 면으로 스냅
    await tester.drag(find.byType(Card3DView), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(visibleSide(tester), CardSide.front);

    // 반 바퀴 넘게 밀면 뒷면으로 넘어간다 (감도 0.011 rad/px → 180도는 약 286px)
    await tester.drag(find.byType(Card3DView), const Offset(360, 0));
    await tester.pumpAndSettle();
    expect(visibleSide(tester), CardSide.back);
  });

  testWidgets('상호작용을 끄면 드래그해도 그대로다', (tester) async {
    await tester.pumpWidget(host(Card3DView(card: card, interactive: false)));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Card3DView), const Offset(400, 0));
    await tester.pumpAndSettle();

    expect(visibleSide(tester), CardSide.front);
  });
}
