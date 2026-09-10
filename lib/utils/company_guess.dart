import 'contact_guess.dart';

/// 명함에서 건져 올린 회사. 못 찾으면 둘 다 null이다.
class CompanyGuess {
  const CompanyGuess({this.name, this.tagline});

  final String? name;

  /// 회사명 아래 작게 붙일 한 줄. 대개 영문 상호다.
  final String? tagline;

  bool get isEmpty => name == null;

  @override
  String toString() => 'CompanyGuess($name, $tagline)';
}

/// 읽어낸 줄들에서 회사명을 골라낸다.
///
/// 뒷면을 그려 주기 위한 것이다. **이름 추측보다는 형편이 낫다.** 한국 명함의 회사명에는
/// '주식회사'나 '㈜' 같은 표시가 붙는 일이 많고, 없더라도 이메일·홈페이지 도메인이
/// 회사 이름인 경우가 대부분이라 두 겹으로 짚을 수 있다.
///
/// 그래도 추측은 추측이다. 결과는 사용자에게 보여 주고 고칠 수 있게 할 것.
CompanyGuess guessCompany(List<ReadLine> lines) {
  final cleaned = [
    for (final line in lines)
      if (line.text.trim().isNotEmpty) ReadLine(line.text.trim(), height: line.height),
  ];

  final byCorp = _fromCorpMark(cleaned);
  final byDomain = _fromDomain(cleaned);
  final byHeadline = _fromHeadline(cleaned);

  final name = byCorp ?? byDomain ?? byHeadline;
  if (name == null) return const CompanyGuess();

  return CompanyGuess(name: name, tagline: _tagline(cleaned, name));
}

// ── 법인격 표시 ───────────────────────────────────────────────────────────────

/// '주식회사'·'㈜'·'Co., Ltd.' 같은 법인격 표시. 이게 붙은 줄은 거의 확실히 회사명이다.
final _corpMark = RegExp(
  r'주식회사|㈜|\(주\)|\(유\)|유한회사|유한책임회사|합자회사|합명회사|'
  r'\bCo\.?\s*,?\s*Ltd\.?|\bCorporation\b|\bCorp\.?|\bInc\.?|\bLLC\b|\bLtd\.?|'
  r'\bHoldings\b|\bGroup\b|\bPartners\b',
  caseSensitive: false,
);

String? _fromCorpMark(List<ReadLine> lines) {
  String? best;
  var bestScore = -1.0;

  for (final line in lines) {
    if (!_corpMark.hasMatch(line.text)) continue;
    if (_contactLine.hasMatch(line.text)) continue;

    final stripped = _stripCorpMark(line.text);
    if (stripped.isEmpty) continue;

    // 큰 글씨일수록, 짧을수록(수식어가 덜 붙었을수록) 회사명답다.
    final score = line.height - stripped.length * 0.4;
    if (score > bestScore) {
      bestScore = score;
      best = stripped;
    }
  }
  return best;
}

/// 법인격 표시를 떼어 내고 남은 상호. '(주)고려휴먼스' → '고려휴먼스'.
String _stripCorpMark(String text) => _trimEdges(text.replaceAll(_corpMark, ' '));

/// 부제용 정리. 끝의 마침표는 남긴다. 'Co., Ltd.'의 마침표는 군더더기가 아니라 약어 표시다.
String _trimTagline(String text) => text
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r'^[\s,./|·:;\-–—()\[\]]+'), '')
    .replaceAll(RegExp(r'[\s,/|·:;\-–—()\[\]]+$'), '')
    .trim();

/// 앞뒤에 남은 구두점·공백을 정리한다.
String _trimEdges(String text) => text
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r'^[\s,./|·:;\-–—()\[\]]+'), '')
    .replaceAll(RegExp(r'[\s,./|·:;\-–—()\[\]]+$'), '')
    .trim();

// ── 이메일·홈페이지 도메인 ────────────────────────────────────────────────────

final _emailPattern = RegExp(r'[\w.+-]+@([\w-]+(?:\.[\w-]+)+)');
final _urlPattern = RegExp(
  r'(?:https?://)?(?:www\.)?([a-z0-9-]+(?:\.[a-z0-9-]+)+)',
  caseSensitive: false,
);

/// 개인 메일 도메인. 여기서 회사명을 뽑으면 'Gmail'이 회사가 된다.
const _publicMailHosts = <String>{
  'gmail', 'naver', 'daum', 'hanmail', 'nate', 'kakao', 'hotmail', 'outlook',
  'yahoo', 'icloud', 'me', 'live', 'msn', 'protonmail', 'korea', 'empas',
};

/// 도메인에서 회사 부분이 아닌 꼬리표.
const _domainTails = <String>{
  'co', 'com', 'net', 'org', 'kr', 'go', 'or', 'ac', 'io', 'biz', 'info',
  'me', 'cc', 'dev', 'app', 'shop', 'store', 'tv', 'us', 'jp', 'cn',
};

String? _fromDomain(List<ReadLine> lines) {
  for (final line in lines) {
    final host = _emailPattern.firstMatch(line.text)?.group(1) ??
        (line.text.contains('@') ? null : _urlPattern.firstMatch(line.text)?.group(1));
    if (host == null) continue;

    final label = _companyLabel(host);
    if (label != null) return label;
  }
  return null;
}

/// 도메인에서 회사에 해당하는 라벨을 고른다. 'mail.koryohumans.co.kr' → 'Koryohumans'.
String? _companyLabel(String host) {
  final parts = host.toLowerCase().split('.').where((p) => p.isNotEmpty).toList();
  // 뒤에서부터 꼬리표를 걷어 낸다.
  while (parts.length > 1 && _domainTails.contains(parts.last)) {
    parts.removeLast();
  }
  if (parts.isEmpty) return null;

  final label = parts.last;
  if (label.length < 2) return null;
  if (_publicMailHosts.contains(label)) return null;
  if (_domainTails.contains(label)) return null;

  return label[0].toUpperCase() + label.substring(1);
}

// ── 제일 큰 글씨 ──────────────────────────────────────────────────────────────

/// 전화·팩스·이메일·홈페이지가 적힌 줄.
final _contactLine = RegExp(
  r'@|www\.|https?://|\bT\s*[.:]|\bF\s*[.:]|\bM\s*[.:]|'
  r'tel|fax|phone|mobile|전화|팩스|휴대|대표번호|\d{2,4}[-.\s]\d{3,4}[-.\s]\d{4}',
  caseSensitive: false,
);

/// 주소 줄. contact_guess와 같은 이유로 줄째 걸러 낸다.
final _addressLine = RegExp(
  r'특별시|광역시|특별자치|[가-힣]{2,}(시|도|군|구)\s|[가-힣]+(로|길)\s*\d|'
  r'\d+\s*(번지|층|호)|빌딩|타워|아파트|우편|zip',
  caseSensitive: false,
);

/// 직책·부서만 적힌 줄.
final _titleOnly = RegExp(
  r'^(회장|부회장|사장|부사장|전무|상무|이사|대표이사|대표|본부장|센터장|지점장|실장|소장|'
  r'원장|부장|차장|과장|팀장|파트장|대리|주임|사원|인턴|매니저|연구원|'
  r'[가-힣]{2,6}(팀|부|실|과|본부|센터|연구소))$',
);

/// 사람 이름으로 보이는 줄. 한글 두세 글자짜리는 회사명으로 쓰지 않는다.
/// '삼성'처럼 짧은 상호가 억울하게 걸리지만, 사람 이름을 회사명으로 앉히는 쪽이 더 나쁘다.
final _looksLikeName = RegExp(r'^[가-힣]{2,4}$');

String? _fromHeadline(List<ReadLine> lines) {
  String? best;
  var bestScore = -1.0;

  for (final line in lines) {
    final text = line.text;
    if (_contactLine.hasMatch(text)) continue;
    if (_addressLine.hasMatch(text)) continue;
    if (_titleOnly.hasMatch(text)) continue;
    if (_looksLikeName.hasMatch(text)) continue;
    if (text.length < 2 || text.length > 40) continue;
    // 숫자만 있는 줄은 회사명이 아니다.
    if (!RegExp(r'[가-힣A-Za-z]').hasMatch(text)) continue;

    final score = line.height;
    if (score > bestScore) {
      bestScore = score;
      best = _trimEdges(text);
    }
  }
  return best == null || best.isEmpty ? null : best;
}

// ── 부제 ──────────────────────────────────────────────────────────────────────

/// 라틴 문자로만 된 줄.
final _latinOnly = RegExp(r'^[A-Za-z0-9\s.,&()\-]+$');

/// 회사명 아래 작게 붙일 한 줄을 고른다. 한글 상호에 영문 상호가 따로 적힌 명함이 흔하다.
String? _tagline(List<ReadLine> lines, String company) {
  final normalized = company.toLowerCase().replaceAll(RegExp(r'\s+'), '');

  String? best;
  var bestScore = -1.0;

  for (final line in lines) {
    final text = _trimTagline(line.text);
    if (text.length < 3 || text.length > 40) continue;
    if (!_latinOnly.hasMatch(text)) continue;
    if (_contactLine.hasMatch(text)) continue;
    if (_addressLine.hasMatch(text)) continue;
    // 회사명과 같은 줄이면 부제가 아니라 그냥 회사명이다.
    if (text.toLowerCase().replaceAll(RegExp(r'\s+'), '') == normalized) continue;

    // 법인격 표시가 붙은 영문 줄이 가장 그럴듯한 영문 상호다.
    var score = line.height;
    if (_corpMark.hasMatch(text)) score += 40;
    if (score > bestScore) {
      bestScore = score;
      best = text;
    }
  }
  return best;
}
