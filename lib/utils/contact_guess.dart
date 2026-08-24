/// 명함에서 읽어낸 글자 한 줄.
class ReadLine {
  const ReadLine(this.text, {this.height = 0});

  final String text;

  /// 글자 높이(픽셀). 이름은 보통 명함에서 가장 큰 글씨라 이 값이 판단에 크게 쓰인다.
  final double height;
}

/// 명함에서 건져 올린 연락처. 둘 다 못 찾을 수도 있다.
class ContactGuess {
  const ContactGuess({this.name, this.phone});

  final String? name;
  final String? phone;

  bool get isEmpty => name == null && phone == null;
  bool get isComplete => name != null && phone != null;

  /// 앞면에서 못 찾은 걸 뒷면 결과로 메운다. 이미 찾은 값은 건드리지 않는다.
  ContactGuess fillFrom(ContactGuess other) =>
      ContactGuess(name: name ?? other.name, phone: phone ?? other.phone);

  @override
  String toString() => 'ContactGuess($name, $phone)';
}

/// 읽어낸 줄들에서 이름과 휴대폰번호를 골라낸다.
///
/// 번호는 패턴이 뚜렷해서 거의 확실하다. **이름은 추측이다.** 한국 명함에는 회사·직책·주소가
/// 같이 찍혀 있고 그중 어느 것이 이름인지는 규칙으로 완전히 가릴 수 없다.
/// 그래서 결과를 그대로 저장하지 말고 사용자에게 확인을 받아야 한다.
ContactGuess guessContact(List<ReadLine> lines) {
  return ContactGuess(
    name: _guessName(lines),
    phone: _guessPhone(lines),
  );
}

// ── 휴대폰번호 ────────────────────────────────────────────────────────────────

/// 앞뒤가 숫자가 아닌 자리에서 시작하는 01X 번호. +82 국가번호도 받아 준다.
final _mobilePattern = RegExp(
  r'(?<![0-9])(?:\+?82[\s\-.]?)?0?1[016789][\s\-.]?\d{3,4}[\s\-.]?\d{4}(?![0-9])',
);

/// 이 낱말이 같은 줄에 있으면 휴대폰 칸일 가능성이 높다.
final _mobileHint = RegExp(
  r'휴대|핸드|모바일|mobile|cell|h\.?\s?p|m\.?\s?p',
  caseSensitive: false,
);

String? _guessPhone(List<ReadLine> lines) {
  String? fallback;
  for (final line in lines) {
    final match = _mobilePattern.firstMatch(line.text);
    if (match == null) continue;
    final formatted = _formatMobile(match.group(0)!);
    if (formatted == null) continue;
    // '휴대폰'이라고 적힌 줄이면 더 볼 것도 없다.
    if (_mobileHint.hasMatch(line.text)) return formatted;
    fallback ??= formatted;
  }
  return fallback;
}

/// 숫자만 남겨서 010-1234-5678 꼴로 맞춘다. 자릿수가 안 맞으면 null.
String? _formatMobile(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('82')) digits = digits.substring(2);
  if (!digits.startsWith('0')) digits = '0$digits';

  if (digits.length == 11) {
    return '${digits.substring(0, 3)}-${digits.substring(3, 7)}-${digits.substring(7)}';
  }
  if (digits.length == 10) {
    return '${digits.substring(0, 3)}-${digits.substring(3, 6)}-${digits.substring(6)}';
  }
  return null;
}

// ── 이름 ──────────────────────────────────────────────────────────────────────

/// 한글 두세 글자에서 네 글자까지. 한국 이름은 대개 여기 들어온다.
final _koreanName = RegExp(r'^[가-힣]{2,4}$');

/// 이름 자리에 잘 끼어드는 직책·부서. 딱 이 낱말일 때만 걸러낸다.
/// '김사원'처럼 이름 안에 들어간 경우까지 걸러내면 안 되므로 부분 일치로 보지 말 것.
const _notNames = <String>{
  '회장', '부회장', '사장', '부사장', '전무', '상무', '이사', '감사', '고문',
  '대표', '대표이사', '본부장', '센터장', '지점장', '실장', '소장', '원장',
  '부장', '차장', '과장', '팀장', '파트장', '대리', '주임', '사원', '인턴',
  '매니저', '연구원', '기술사', '기사', '주식회사', '유한회사',
  '총무', '경리', '인사', '회계', '재무', '구매', '생산', '품질', '물류',
  '영업', '관리', '기획', '개발', '연구', '설계', '시공', '디자인', '마케팅',
  '홍보', '법무', '전산', '총괄', '담당', '고객', '지원', '사업', '전략',
};

/// 주소 줄. '강남구'처럼 두세 글자 한글 낱말이 섞여 있어서 줄째로 걸러내야 한다.
/// 시·군·구는 **뒤에 뭐가 더 붙어 있을 때만** 주소로 본다.
/// 그러지 않으면 '김상구' 같은 멀쩡한 이름이 주소로 몰린다.
final _addressHint = RegExp(
  r'특별시|광역시|특별자치|[가-힣]{2,}(시|도|군|구)\s|[가-힣]+(로|길)\s*\d|\d+\s*(번지|층|호)|빌딩|타워|아파트',
);

/// 회사 이름 줄.
final _companyHint = RegExp(
  r'주식회사|㈜|\(주\)|유한회사|\bCo\.|\bInc\b|\bLtd\b|\bCorp\b',
  caseSensitive: false,
);

String? _guessName(List<ReadLine> lines) {
  String? best;
  var bestScore = -1.0;

  for (final line in lines) {
    final text = line.text.trim();
    if (text.isEmpty) continue;
    if (_addressHint.hasMatch(text) || _companyHint.hasMatch(text)) continue;

    final tokens = text.split(RegExp(r'[\s/·|,]+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) continue;

    // '홍 길 동'처럼 자간을 띄워 찍은 명함이 있다. 붙여서 한 번 더 본다.
    final squashed = text.replaceAll(RegExp(r'\s+'), '');
    final candidates = <String>[
      if (_isName(text)) text,
      ...tokens.where(_isName),
      if (_isName(squashed)) squashed,
    ];
    if (candidates.isEmpty) continue;

    final candidate = candidates.first;
    // 글씨가 클수록 이름일 가능성이 높다. 줄 전체가 이름이면 더 확실하다.
    var score = line.height;
    if (candidate == text) score += 12;
    if (tokens.length <= 2) score += 6;

    if (score > bestScore) {
      bestScore = score;
      best = candidate;
    }
  }
  return best;
}

bool _isName(String value) {
  if (!_koreanName.hasMatch(value)) return false;
  if (_notNames.contains(value)) return false;
  // 'OO팀'으로 끝나는 건 사람 이름이 아니다.
  if (value.endsWith('팀')) return false;
  return true;
}
