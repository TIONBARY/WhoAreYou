import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/business_card.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);

  BusinessCard sample() => BusinessCard(
        id: 7,
        name: '김철수',
        company: '고려휴먼스',
        department: '경영지원팀',
        jobTitle: '팀장',
        mobile: '010-1234-5678',
        email: 'chulsoo@example.com',
        tags: const ['거래처', '대구'],
        accentColor: 0xFF0E7C66,
        favorite: true,
        createdAt: now,
        updatedAt: now,
      );

  group('BusinessCard 직렬화', () {
    test('toMap → fromMap 왕복해도 값이 유지된다', () {
      final original = sample();
      final restored = BusinessCard.fromMap(original.toMap());

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.company, original.company);
      expect(restored.tags, original.tags);
      expect(restored.accentColor, original.accentColor);
      expect(restored.favorite, isTrue);
      expect(restored.createdAt, original.createdAt);
    });

    test('태그가 비어 있으면 빈 리스트로 복원된다', () {
      final map = sample().toMap()..['tags'] = '';
      expect(BusinessCard.fromMap(map).tags, isEmpty);
    });

    test('사진 경로는 null 그대로 왕복된다', () {
      final restored = BusinessCard.fromMap(sample().toMap());
      expect(restored.frontImagePath, isNull);
      expect(restored.backImagePath, isNull);
    });
  });

  group('표시용 값', () {
    test('이름이 없으면 회사명을 대신 쓴다', () {
      final card = sample().copyWith(name: '');
      expect(card.displayName, '고려휴먼스');
    });

    test('한글 이름은 한 글자, 영문 이름은 두 글자 이니셜', () {
      expect(sample().initials, '김');
      expect(sample().copyWith(name: 'John Doe').initials, 'JD');
      expect(sample().copyWith(name: 'Anthropic').initials, 'AN');
    });

    test('subtitle은 회사·부서·직책을 이어 붙인다', () {
      expect(sample().subtitle, '고려휴먼스 · 경영지원팀 · 팀장');
    });

    test('searchBlob에 연락처와 태그가 모두 들어간다', () {
      final blob = sample().searchBlob;
      expect(blob, contains('010-1234-5678'));
      expect(blob, contains('거래처'));
      expect(blob, contains('chulsoo@example.com'));
    });
  });

  group('copyWith', () {
    test('clearFront가 true면 사진 경로를 지운다', () {
      final withPhoto = sample().copyWith(frontImagePath: '/tmp/a.jpg');
      expect(withPhoto.frontImagePath, '/tmp/a.jpg');
      expect(withPhoto.copyWith(clearFront: true).frontImagePath, isNull);
    });

    test('넘기지 않은 필드는 그대로 남는다', () {
      final changed = sample().copyWith(jobTitle: '이사');
      expect(changed.jobTitle, '이사');
      expect(changed.company, '고려휴먼스');
      expect(changed.id, 7);
    });
  });
}
