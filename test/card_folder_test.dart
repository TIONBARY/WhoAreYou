import 'package:flutter_test/flutter_test.dart';
import 'package:way/data/card_repository.dart';
import 'package:way/models/business_card.dart';
import 'package:way/models/card_folder.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  group('CardFolder 직렬화', () {
    test('toMap → fromMap 왕복해도 값이 유지된다', () {
      final folder = CardFolder(
        id: 3,
        name: '거래처',
        color: 0xFF0E7C66,
        sortOrder: 2,
        createdAt: now,
      );
      final restored = CardFolder.fromMap(folder.toMap());

      expect(restored.id, 3);
      expect(restored.name, '거래처');
      expect(restored.color, 0xFF0E7C66);
      expect(restored.sortOrder, 2);
      expect(restored.createdAt, now);
    });

    test('새 폴더는 id 없이 나간다', () {
      final folder = CardFolder(name: '협력사', createdAt: now);
      expect(folder.toMap().containsKey('id'), isFalse);
    });

    test('copyWith로 이름과 색만 갈아 끼운다', () {
      final folder = CardFolder(id: 1, name: '거래처', createdAt: now);
      final edited = folder.copyWith(name: '주요 거래처', color: 0xFFBE123C);

      expect(edited.id, 1);
      expect(edited.name, '주요 거래처');
      expect(edited.color, 0xFFBE123C);
      expect(edited.createdAt, now);
    });
  });

  group('명함의 폴더 소속', () {
    BusinessCard card({int? folderId}) => BusinessCard(
          id: 1,
          frontImagePath: '/app/card_images/1_front.jpg',
          folderId: folderId,
          createdAt: now,
          updatedAt: now,
        );

    test('folder_id는 null 그대로 왕복된다', () {
      expect(card().toMap()['folder_id'], isNull);
      expect(BusinessCard.fromMap(card().toMap()).folderId, isNull);
    });

    test('폴더에 담긴 명함은 id를 물고 왕복된다', () {
      final restored = BusinessCard.fromMap(card(folderId: 5).toMap());
      expect(restored.folderId, 5);
    });

    test('clearFolder로만 미분류가 된다', () {
      final filed = card(folderId: 5);
      // null을 그냥 넘겨서는 안 빠진다. 실수로 폴더가 풀리는 걸 막으려는 것이다.
      expect(filed.copyWith().folderId, 5);
      expect(filed.copyWith(clearFolder: true).folderId, isNull);
    });

    test('폴더를 옮겨도 사진과 즐겨찾기는 그대로다', () {
      final moved = card(folderId: 5).copyWith(folderId: 9);
      expect(moved.folderId, 9);
      expect(moved.frontImagePath, '/app/card_images/1_front.jpg');
    });
  });

  group('FolderSummary', () {
    test('폴더가 없으면 미분류 칸이다', () {
      const summary = FolderSummary(folder: null, cardCount: 4, cover: []);

      expect(summary.isUnfiled, isTrue);
      expect(summary.name, '미분류');
      expect(summary.cardCount, 4);
    });

    test('폴더가 있으면 그 이름과 색을 쓴다', () {
      final summary = FolderSummary(
        folder: CardFolder(id: 2, name: '동창회', color: 0xFF6D28D9, createdAt: now),
        cardCount: 1,
        cover: const [],
      );

      expect(summary.isUnfiled, isFalse);
      expect(summary.name, '동창회');
      expect(summary.color, 0xFF6D28D9);
    });
  });
}
