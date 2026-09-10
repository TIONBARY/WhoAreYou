import 'dart:convert';
import 'dart:ui';

/// 뒷면을 어떻게 앉힐지.
enum BackLayout {
  /// 로고를 가운데 두고 그 아래 회사명. 기본값이다.
  centered,

  /// 로고만 큼직하게. 회사명이 로고 안에 이미 박혀 있는 명함용.
  logoOnly,

  /// 회사명만. 로고를 못 찾았을 때 여기로 떨어진다.
  nameOnly,
}

/// 사진이 없는 뒷면에 앱이 그려 주는 면.
///
/// **뒷면 이미지 파일을 만들지 않는다.** 회사명과 앞면 사진 안의 로고 위치만 들고 있다가
/// 그릴 때마다 그린다. 사진을 잘라 저장하지 않는 이 앱의 방식과 같은 이유다 —
/// 재인코딩 손해가 없고, 앞면 사진이 그대로 있으니 로고 영역만 다시 잡는 것도 된다.
///
/// 문자로 받은 명함처럼 앞면 한 장만 있는 경우를 위한 것이다. 뒷면 사진이 생기면
/// 사진이 이기고 이 설계도는 지운다.
class BackDesign {
  const BackDesign({
    this.company = '',
    this.tagline,
    this.logo,
    this.background = 0xFFFFFFFF,
    this.layout = BackLayout.centered,
  });

  /// 뒷면에 크게 앉힐 회사명.
  final String company;

  /// 회사명 아래 작게 붙는 한 줄(영문 상호·슬로건 따위). 없으면 null.
  final String? tagline;

  /// **앞면 명함 좌표계**(펴 놓은 명함을 0~1로 본 좌표)에서 로고가 차지하는 사각형.
  ///
  /// 사진 원본 좌표가 아니라 명함 좌표라는 점이 중요하다. 앞면 crop이 바뀌어도
  /// 명함 안에서의 로고 위치는 그대로라 값을 다시 잡을 필요가 없다.
  final Rect? logo;

  /// 뒷면 바탕색. 앞면 명함의 실제 배경색을 뽑아 넣는다.
  /// 로고를 배경째 떠다 얹기 때문에 이 색이 앞면과 같아야 잘라 붙인 티가 안 난다.
  final int background;

  final BackLayout layout;

  Color get backgroundColor => Color(background);

  /// 바탕이 밝으면 검은 글씨, 어두우면 흰 글씨.
  Color get foregroundColor {
    final c = backgroundColor;
    // ITU-R BT.601 기준 밝기.
    final luma = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
    return luma > 0.62 ? const Color(0xFF16181D) : const Color(0xFFF8FAFC);
  }

  bool get hasLogo => logo != null && layout != BackLayout.nameOnly;
  bool get hasCompany => company.trim().isNotEmpty && layout != BackLayout.logoOnly;

  /// 로고도 회사명도 없으면 그릴 게 없다. 빈 면과 다를 바 없으니 저장하지 않는다.
  bool get isEmpty => !hasLogo && !hasCompany;

  BackDesign copyWith({
    String? company,
    String? tagline,
    bool clearTagline = false,
    Rect? logo,
    bool clearLogo = false,
    int? background,
    BackLayout? layout,
  }) {
    return BackDesign(
      company: company ?? this.company,
      tagline: clearTagline ? null : (tagline ?? this.tagline),
      logo: clearLogo ? null : (logo ?? this.logo),
      background: background ?? this.background,
      layout: layout ?? this.layout,
    );
  }

  /// DB에 넣을 JSON 한 줄. 회사명에 콤마가 섞여도 안전하게 [CardCrop]과 달리 JSON을 쓴다.
  String encode() => jsonEncode({
        'company': company,
        if (tagline != null && tagline!.isNotEmpty) 'tagline': tagline,
        if (logo != null)
          'logo': [
            _fmt(logo!.left),
            _fmt(logo!.top),
            _fmt(logo!.right),
            _fmt(logo!.bottom),
          ],
        'bg': background,
        'layout': layout.name,
      });

  /// 비었거나 형식이 깨졌으면 null. 뒷면을 만들지 않은 명함은 이 값이 없다.
  static BackDesign? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      return null;
    }
    final decoded = parsed;
    if (decoded is! Map) return null;

    final design = BackDesign(
      company: (decoded['company'] as String?) ?? '',
      tagline: decoded['tagline'] as String?,
      logo: _parseRect(decoded['logo']),
      background: (decoded['bg'] as int?) ?? 0xFFFFFFFF,
      layout: BackLayout.values.firstWhere(
        (l) => l.name == decoded['layout'],
        orElse: () => BackLayout.centered,
      ),
    );
    // 그릴 게 없는 설계도는 없는 것과 같다.
    return design.isEmpty ? null : design;
  }

  static Rect? _parseRect(Object? raw) {
    if (raw is! List || raw.length != 4) return null;
    final v = <double>[];
    for (final item in raw) {
      final d = item is num ? item.toDouble() : double.tryParse('$item');
      if (d == null || !d.isFinite) return null;
      v.add(d);
    }
    final rect = Rect.fromLTRB(v[0], v[1], v[2], v[3]);
    if (rect.width <= 0 || rect.height <= 0) return null;
    return rect;
  }

  static double _fmt(double v) => double.parse(v.toStringAsFixed(5));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BackDesign &&
        other.company == company &&
        other.tagline == tagline &&
        other.logo == logo &&
        other.background == background &&
        other.layout == layout;
  }

  @override
  int get hashCode => Object.hash(company, tagline, logo, background, layout);

  @override
  String toString() => 'BackDesign($company, logo: $logo, ${layout.name})';
}
