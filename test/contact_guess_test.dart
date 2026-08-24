import 'package:flutter_test/flutter_test.dart';
import 'package:way/utils/contact_guess.dart';

void main() {
  ContactGuess guess(List<String> lines) =>
      guessContact([for (final line in lines) ReadLine(line)]);

  group('휴대폰번호', () {
    test('구분자가 뭐든 010-1234-5678 꼴로 맞춘다', () {
      for (final raw in [
        '010-1234-5678',
        '010 1234 5678',
        '010.1234.5678',
        '01012345678',
        'M. 010-1234-5678',
        '휴대폰 010-1234-5678',
      ]) {
        expect(guess([raw]).phone, '010-1234-5678', reason: raw);
      }
    });

    test('+82 국가번호를 0으로 되돌린다', () {
      expect(guess(['+82 10-1234-5678']).phone, '010-1234-5678');
      expect(guess(['+8210 1234 5678']).phone, '010-1234-5678');
    });

    test('011 같은 옛 번호는 3-3-4로 맞춘다', () {
      expect(guess(['011-234-5678']).phone, '011-234-5678');
    });

    test('회사 대표번호나 팩스는 집어 오지 않는다', () {
      expect(guess(['TEL 02-1234-5678', 'FAX 02-1234-5679']).phone, isNull);
      expect(guess(['T. 031-123-4567']).phone, isNull);
      expect(guess(['1588-1234']).phone, isNull);
    });

    test('대표번호와 휴대폰이 같이 있으면 휴대폰을 고른다', () {
      final result = guess(['TEL. 02-555-1234', 'H.P 010-9876-5432']);
      expect(result.phone, '010-9876-5432');
    });

    test("'휴대폰'이라 적힌 줄이 뒤에 있어도 그쪽을 고른다", () {
      final result = guess(['010-1111-2222', '휴대폰 010-3333-4444']);
      expect(result.phone, '010-3333-4444');
    });

    test('사업자번호처럼 자릿수가 안 맞으면 버린다', () {
      expect(guess(['사업자 101-81-12345']).phone, isNull);
    });
  });

  group('이름', () {
    test('한글 두세 글자 줄을 이름으로 본다', () {
      expect(guess(['홍길동']).name, '홍길동');
      expect(guess(['김철']).name, '김철');
      expect(guess(['남궁민수']).name, '남궁민수');
    });

    test('직책이 붙어 있으면 이름만 떼어낸다', () {
      expect(guess(['홍길동 팀장']).name, '홍길동');
      expect(guess(['팀장 홍길동']).name, '홍길동');
      expect(guess(['홍길동 / Hong Gil Dong']).name, '홍길동');
    });

    test('직책·부서만 있는 줄은 이름으로 삼지 않는다', () {
      expect(guess(['대표이사', '영업', '총무팀']).name, isNull);
    });

    test('직책 글자가 이름에 들어 있어도 걸러내지 않는다', () {
      // '김사원'의 '사원'까지 직책으로 보면 멀쩡한 이름이 날아간다.
      expect(guess(['김사원']).name, '김사원');
      expect(guess(['이대리']).name, '이대리');
    });

    test('자간을 띄워 찍은 이름도 붙여서 읽는다', () {
      expect(guess(['홍 길 동']).name, '홍길동');
    });

    test('회사·주소·이메일 줄은 이름이 아니다', () {
      final result = guess([
        '주식회사 고려휴먼스',
        '서울특별시 강남구 테헤란로 123',
        'hong@koryo.co.kr',
        'www.koryohumans.co.kr',
      ]);
      expect(result.name, isNull);
    });

    test('영문 법인 표기가 든 줄도 건너뛴다', () {
      // 회사 판별 정규식의 단어 경계가 깨지면 이 줄이 안 걸러져 '강남'이 이름으로 뽑힌다.
      expect(guess(['Koryo Inc 강남']).name, isNull);
      expect(guess(['Koryo Humans Co., Ltd. 본사']).name, isNull);
    });

    test('글씨가 큰 줄을 이름으로 고른다', () {
      final result = guessContact(const [
        ReadLine('김상우', height: 18),
        ReadLine('박대현', height: 52),
      ]);
      expect(result.name, '박대현');
    });
  });

  group('명함 한 장 통째로', () {
    test('흔한 배치에서 이름과 휴대폰을 뽑아낸다', () {
      final result = guessContact(const [
        ReadLine('주식회사 고려휴먼스', height: 22),
        ReadLine('경영지원팀 / 팀장', height: 18),
        ReadLine('김사원', height: 48),
        ReadLine('M. 010-1111-2222', height: 20),
        ReadLine('T. 053-123-4567  F. 053-123-4568', height: 20),
        ReadLine('대구광역시 동구 동대구로 000', height: 18),
      ]);

      expect(result.name, '김사원');
      expect(result.phone, '010-1111-2222');
      expect(result.isComplete, isTrue);
    });

    test('아무것도 못 읽으면 비어 있다고 알려준다', () {
      final result = guess(['', '   ', '::::']);
      expect(result.isEmpty, isTrue);
      expect(result.isComplete, isFalse);
    });
  });

  group('앞뒤 합치기', () {
    test('앞면에서 못 찾은 값만 뒷면으로 메운다', () {
      const front = ContactGuess(name: '김사원');
      const back = ContactGuess(name: '다른이름', phone: '010-1111-2222');

      final merged = front.fillFrom(back);
      expect(merged.name, '김사원');
      expect(merged.phone, '010-1111-2222');
    });
  });
}
