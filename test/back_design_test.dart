import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:way/models/back_design.dart';
import 'package:way/models/business_card.dart';
import 'package:way/utils/back_designer.dart';
import 'package:way/utils/company_guess.dart';
import 'package:way/utils/logo_finder.dart';

void main() {
  group('BackDesign 저장', () {
    test('적어 두고 다시 읽으면 그대로다', () {
      const design = BackDesign(
        company: '고려휴먼스',
        tagline: 'KORYO HUMANS',
        logo: Rect.fromLTRB(0.1, 0.2, 0.4, 0.55),
        background: 0xFFF5F3EE,
        layout: BackLayout.centered,
      );
      expect(BackDesign.parse(design.encode()), design);
    });

    test('회사명에 콤마가 있어도 깨지지 않는다', () {
      const design = BackDesign(company: 'Kim, Lee & Partners');
      expect(BackDesign.parse(design.encode())?.company, 'Kim, Lee & Partners');
    });

    test('빈 값이나 깨진 글자는 null이다', () {
      expect(BackDesign.parse(null), isNull);
      expect(BackDesign.parse(''), isNull);
      expect(BackDesign.parse('{어쩌고'), isNull);
    });

    test('그릴 게 없는 설계도는 없는 것으로 친다', () {
      const empty = BackDesign(company: '   ');
      expect(empty.isEmpty, isTrue);
      expect(BackDesign.parse(empty.encode()), isNull);
    });

    test('로고만 있고 상호가 없어도 살아남는다', () {
      const design = BackDesign(logo: Rect.fromLTRB(0.1, 0.1, 0.3, 0.3), layout: BackLayout.logoOnly);
      expect(BackDesign.parse(design.encode())?.logo, design.logo);
    });
  });

  group('BackDesign 색', () {
    test('밝은 바탕에는 검은 글씨', () {
      const design = BackDesign(company: 'A', background: 0xFFFFFFFF);
      expect(design.foregroundColor.computeLuminance(), lessThan(0.2));
    });

    test('어두운 바탕에는 흰 글씨', () {
      const design = BackDesign(company: 'A', background: 0xFF101418);
      expect(design.foregroundColor.computeLuminance(), greaterThan(0.7));
    });
  });

  group('BackDesign 배치', () {
    const logo = Rect.fromLTRB(0.1, 0.1, 0.3, 0.3);

    test('상호만 보기로 하면 로고를 그리지 않는다', () {
      const design = BackDesign(company: 'A', logo: logo, layout: BackLayout.nameOnly);
      expect(design.hasLogo, isFalse);
      expect(design.hasCompany, isTrue);
    });

    test('로고만 보기로 하면 상호를 쓰지 않는다', () {
      const design = BackDesign(company: 'A', logo: logo, layout: BackLayout.logoOnly);
      expect(design.hasLogo, isTrue);
      expect(design.hasCompany, isFalse);
    });
  });

  group('BackDesigner.compose', () {
    const found = LogoFind(logo: Rect.fromLTRB(0.1, 0.1, 0.35, 0.4), background: 0xFFF0EFEA);
    const notFound = LogoFind(background: 0xFFFFFFFF);

    test('둘 다 있으면 로고 위 상호 아래', () {
      final design = BackDesigner.compose(
        company: const CompanyGuess(name: '고려휴먼스', tagline: 'KORYO'),
        logo: found,
      );
      expect(design?.layout, BackLayout.centered);
      expect(design?.company, '고려휴먼스');
      expect(design?.tagline, 'KORYO');
      // 로고를 배경째 떠 오므로 바탕색이 앞면과 같아야 한다.
      expect(design?.background, 0xFFF0EFEA);
    });

    test('로고만 찾으면 로고만 앉힌다', () {
      final design = BackDesigner.compose(company: const CompanyGuess(), logo: found);
      expect(design?.layout, BackLayout.logoOnly);
    });

    test('상호만 찾으면 상호만 앉힌다', () {
      final design = BackDesigner.compose(
        company: const CompanyGuess(name: '미래솔루션즈'),
        logo: notFound,
      );
      expect(design?.layout, BackLayout.nameOnly);
      expect(design?.logo, isNull);
    });

    test('둘 다 못 찾으면 만들지 않는다', () {
      expect(
        BackDesigner.compose(company: const CompanyGuess(), logo: notFound),
        isNull,
      );
    });
  });

  group('BusinessCard와의 관계', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    const design = BackDesign(company: '고려휴먼스');

    test('DB를 거쳐도 그려 둔 뒷면이 남는다', () {
      final card = BusinessCard(
        frontImagePath: '/tmp/front.jpg',
        backDesign: design,
        createdAt: now,
        updatedAt: now,
      );
      expect(BusinessCard.fromMap(card.toMap()).backDesign, design);
    });

    test('뒷면 사진이 있으면 사진이 이긴다', () {
      final card = BusinessCard(
        frontImagePath: '/tmp/front.jpg',
        backImagePath: '/tmp/back.jpg',
        backDesign: design,
        createdAt: now,
        updatedAt: now,
      );
      expect(card.hasDesignedBack, isFalse);
      // 사진을 지우면 그려 둔 뒷면이 다시 드러난다.
      expect(card.copyWith(clearBack: true).hasDesignedBack, isTrue);
    });

    test('그려 둔 뒷면은 분명히 말해야 지워진다', () {
      final card = BusinessCard(backDesign: design, createdAt: now, updatedAt: now);
      expect(card.copyWith(favorite: true).backDesign, design);
      expect(card.copyWith(clearBackDesign: true).backDesign, isNull);
    });
  });
}
