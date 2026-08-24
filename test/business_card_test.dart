import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/business_card.dart';
import 'package:way/models/card_crop.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  const frontCrop = CardCrop(
    topLeft: Offset(0.12, 0.24),
    topRight: Offset(0.88, 0.21),
    bottomRight: Offset(0.9, 0.73),
    bottomLeft: Offset(0.1, 0.7),
  );

  BusinessCard sample() => BusinessCard(
        id: 7,
        frontImagePath: '/app/card_images/1_front.jpg',
        backImagePath: '/app/card_images/1_back.jpg',
        frontCrop: frontCrop,
        backCrop: CardCrop.full,
        accentColor: 0xFF12B886,
        favorite: true,
        createdAt: now,
        updatedAt: now,
      );

  group('BusinessCard 직렬화', () {
    test('toMap → fromMap 왕복해도 값이 유지된다', () {
      final original = sample();
      final restored = BusinessCard.fromMap(original.toMap());

      expect(restored.id, original.id);
      expect(restored.frontImagePath, original.frontImagePath);
      expect(restored.backImagePath, original.backImagePath);
      expect(restored.frontCrop, frontCrop);
      expect(restored.backCrop, CardCrop.full);
      expect(restored.accentColor, original.accentColor);
      expect(restored.favorite, isTrue);
      expect(restored.createdAt, now);
      expect(restored.updatedAt, now);
    });

    test('사진 경로는 null 그대로 왕복된다', () {
      final blank = BusinessCard(createdAt: now, updatedAt: now);
      final restored = BusinessCard.fromMap(blank.toMap());

      expect(restored.frontImagePath, isNull);
      expect(restored.backImagePath, isNull);
      expect(restored.hasFront, isFalse);
      expect(restored.hasBack, isFalse);
      expect(restored.hasPhoto, isFalse);
    });

    test('영역을 안 잡은 사진은 빈 문자열로 나갔다 null로 돌아온다', () {
      final card = BusinessCard(
        frontImagePath: '/app/card_images/old.jpg',
        createdAt: now,
        updatedAt: now,
      );
      expect(card.toMap()['front_crop'], '');
      expect(BusinessCard.fromMap(card.toMap()).frontCrop, isNull);
    });
  });

  group('copyWith', () {
    test('clearFront가 true면 사진 경로와 영역을 함께 지운다', () {
      final cleared = sample().copyWith(clearFront: true);

      expect(cleared.frontImagePath, isNull);
      expect(cleared.frontCrop, isNull);
      // 뒷면은 그대로 남아야 한다.
      expect(cleared.backImagePath, isNotNull);
      expect(cleared.backCrop, CardCrop.full);
      expect(cleared.hasPhoto, isTrue);
    });

    test('넘기지 않은 필드는 그대로 남는다', () {
      final changed = sample().copyWith(accentColor: 0xFFFF6B6B);

      expect(changed.accentColor, 0xFFFF6B6B);
      expect(changed.frontImagePath, sample().frontImagePath);
      expect(changed.frontCrop, frontCrop);
      expect(changed.favorite, isTrue);
    });
  });
}
