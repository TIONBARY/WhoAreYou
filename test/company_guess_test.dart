import 'package:flutter_test/flutter_test.dart';
import 'package:way/utils/company_guess.dart';
import 'package:way/utils/contact_guess.dart';

/// 회사명 추측 규칙. 뒷면을 그릴 때만 쓰는 값이라 틀려도 사용자가 고칠 수 있지만,
/// 흔한 명함에서 엉뚱한 걸 집어 오면 고치는 일이 매번 생긴다.
void main() {
  group('법인격 표시', () {
    test('(주)가 붙은 줄에서 상호만 남긴다', () {
      final guess = guessCompany([
        const ReadLine('홍길동', height: 30),
        const ReadLine('(주)고려휴먼스', height: 22),
        const ReadLine('영업본부 과장', height: 14),
      ]);
      expect(guess.name, '고려휴먼스');
    });

    test('주식회사가 뒤에 붙어도 떼어 낸다', () {
      final guess = guessCompany([
        const ReadLine('대한테크 주식회사', height: 24),
      ]);
      expect(guess.name, '대한테크');
    });

    test('영문 법인격도 떼어 낸다', () {
      final guess = guessCompany([
        const ReadLine('KORYO HUMANS Co., Ltd.', height: 20),
      ]);
      expect(guess.name, 'KORYO HUMANS');
    });

    test('㈜ 기호도 알아본다', () {
      expect(guessCompany([const ReadLine('㈜한빛소프트', height: 20)]).name, '한빛소프트');
    });
  });

  group('도메인', () {
    test('법인격 표시가 없으면 이메일 도메인에서 가져온다', () {
      final guess = guessCompany([
        const ReadLine('김철수 대리', height: 26),
        const ReadLine('chulsoo@koryohumans.co.kr', height: 12),
      ]);
      expect(guess.name, 'Koryohumans');
    });

    test('개인 메일 도메인은 회사로 보지 않는다', () {
      final guess = guessCompany([
        const ReadLine('kim@gmail.com', height: 12),
      ]);
      expect(guess.name, isNot('Gmail'));
    });

    test('홈페이지 주소도 본다', () {
      final guess = guessCompany([
        const ReadLine('www.hanbitsoft.com', height: 12),
      ]);
      expect(guess.name, 'Hanbitsoft');
    });
  });

  group('큰 글씨', () {
    test('표시도 도메인도 없으면 제일 큰 줄을 쓴다', () {
      final guess = guessCompany([
        const ReadLine('대구정보통신', height: 30),
        const ReadLine('영업팀', height: 12),
      ]);
      expect(guess.name, '대구정보통신');
    });

    test('사람 이름처럼 보이는 줄은 회사명으로 쓰지 않는다', () {
      final guess = guessCompany([
        const ReadLine('김상구', height: 34),
        const ReadLine('대구광역시 동구 동부로 12', height: 10),
      ]);
      expect(guess.name, isNull);
    });

    test('주소·전화 줄은 건너뛴다', () {
      final guess = guessCompany([
        const ReadLine('서울특별시 강남구 테헤란로 152', height: 30),
        const ReadLine('T. 02-1234-5678', height: 28),
        const ReadLine('미래솔루션즈', height: 16),
      ]);
      expect(guess.name, '미래솔루션즈');
    });

    test('아무것도 못 찾으면 비어 있다', () {
      expect(guessCompany([const ReadLine('010-1234-5678', height: 12)]).isEmpty, isTrue);
    });
  });

  group('부제', () {
    test('한글 상호 옆의 영문 상호를 부제로 삼는다', () {
      final guess = guessCompany([
        const ReadLine('(주)고려휴먼스', height: 24),
        const ReadLine('KORYO HUMANS Co., Ltd.', height: 11),
        const ReadLine('서울특별시 중구 세종대로 100', height: 9),
      ]);
      expect(guess.name, '고려휴먼스');
      expect(guess.tagline, 'KORYO HUMANS Co., Ltd.');
    });

    test('회사명과 같은 줄은 부제로 쓰지 않는다', () {
      final guess = guessCompany([
        const ReadLine('HANBIT Inc.', height: 24),
      ]);
      expect(guess.name, 'HANBIT');
      expect(guess.tagline, isNot('HANBIT'));
    });
  });
}
