import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/business_card.dart';
import 'package:way/widgets/card_3d.dart';
import 'package:way/widgets/card_face.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  final card = BusinessCard(
    id: 1,
    name: '김철수',
    company: '고려휴먼스',
    jobTitle: '팀장',
    mobile: '010-1234-5678',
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

  testWidgets('처음에는 앞면(이름)이 보인다', (tester) async {
    await tester.pumpWidget(host(Card3DView(card: card)));
    await tester.pumpAndSettle();

    expect(find.text('김철수'), findsOneWidget);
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
    // 뒷면은 회사명만 보여주므로 앞면의 이름 텍스트는 사라진다.
    expect(find.text('김철수'), findsNothing);
  });

  testWidgets('가로로 세게 밀면 뒤집히고, 살짝 밀면 앞면으로 되돌아온다', (tester) async {
    final key = GlobalKey<Card3DViewState>();
    await tester.pumpWidget(host(Card3DView(key: key, card: card)));
    await tester.pumpAndSettle();

    // 살짝 민 뒤 놓으면 원래 면으로 스냅
    await tester.drag(find.byType(Card3DView), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(find.text('김철수'), findsOneWidget);

    // 반 바퀴 넘게 밀면 뒷면으로 넘어간다 (감도 0.011 rad/px → 180도는 약 286px)
    await tester.drag(find.byType(Card3DView), const Offset(360, 0));
    await tester.pumpAndSettle();
    expect(find.text('김철수'), findsNothing);
  });

  testWidgets('상호작용을 끄면 드래그해도 그대로다', (tester) async {
    await tester.pumpWidget(host(Card3DView(card: card, interactive: false)));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Card3DView), const Offset(400, 0));
    await tester.pumpAndSettle();

    expect(find.text('김철수'), findsOneWidget);
  });
}
