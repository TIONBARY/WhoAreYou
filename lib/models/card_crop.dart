import 'dart:ui';

/// 사진 한 장 안에서 명함이 차지하는 네 모서리.
///
/// 좌표는 이미지 크기 대비 0~1로 정규화해 둔다. 해상도와 무관해지므로 썸네일이든
/// 상세 뷰든 같은 영역을 가리키고, 사진을 잘라 다시 인코딩할 필요도 없다.
/// 원본을 그대로 두니 나중에 영역만 다시 잡는 것도 된다.
class CardCrop {
  const CardCrop({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  factory CardCrop.fromCorners(List<Offset> corners) {
    assert(corners.length == 4, '모서리는 네 개여야 한다');
    return CardCrop(
      topLeft: corners[0],
      topRight: corners[1],
      bottomRight: corners[2],
      bottomLeft: corners[3],
    );
  }

  final Offset topLeft;
  final Offset topRight;
  final Offset bottomRight;
  final Offset bottomLeft;

  /// 사진 전체를 그대로 쓰는 영역.
  static const CardCrop full = CardCrop(
    topLeft: Offset.zero,
    topRight: Offset(1, 0),
    bottomRight: Offset(1, 1),
    bottomLeft: Offset(0, 1),
  );

  /// 시계방향(좌상 → 우상 → 우하 → 좌하).
  List<Offset> get corners => [topLeft, topRight, bottomRight, bottomLeft];

  bool get isFull {
    final f = full.corners;
    final c = corners;
    for (var i = 0; i < 4; i++) {
      if ((c[i] - f[i]).distance > 0.002) return false;
    }
    return true;
  }

  /// 이미지 폭 대비 명함이 차지하는 비율. 디코딩 해상도를 정할 때 쓴다.
  double get widthFraction {
    final top = (topRight - topLeft).dx.abs();
    final bottom = (bottomRight - bottomLeft).dx.abs();
    final v = (top + bottom) / 2;
    return v < 0.02 ? 0.02 : v;
  }

  CardCrop withCorner(int index, Offset value) {
    final next = corners;
    next[index] = value;
    return CardCrop.fromCorners(next);
  }

  CardCrop translated(Offset delta) =>
      CardCrop.fromCorners(corners.map((c) => c + delta).toList());

  /// 네 점이 모두 0~1 안에 있는지.
  bool get insideUnit => corners.every(
        (c) => c.dx >= -0.0001 && c.dx <= 1.0001 && c.dy >= -0.0001 && c.dy <= 1.0001,
      );

  /// 뒤집히거나 납작해진(자기 자신을 가로지르는) 사각형인지 검사한다.
  /// 코너를 끌다가 나비넥타이 모양이 되는 걸 막는 용도다.
  bool get isSane {
    final c = corners;
    for (var i = 0; i < 4; i++) {
      final a = c[i];
      final b = c[(i + 1) % 4];
      if ((b - a).distance < 0.06) return false;
      final d = c[(i + 2) % 4];
      // 모든 꼭짓점에서 회전 방향(외적 부호)이 같아야 볼록하다.
      final cross = (b.dx - a.dx) * (d.dy - b.dy) - (b.dy - a.dy) * (d.dx - b.dx);
      if (cross <= 0) return false;
    }
    return true;
  }

  /// "x,y" 여덟 개를 콤마로 이어 붙인 문자열. DB에는 이 형태로 들어간다.
  String encode() => corners.map((c) => '${_fmt(c.dx)},${_fmt(c.dy)}').join(',');

  /// 형식이 깨졌거나 비어 있으면 null. 예전에 저장한 사진은 이 값이 없다.
  static CardCrop? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.split(',');
    if (parts.length != 8) return null;
    final values = <double>[];
    for (final part in parts) {
      final v = double.tryParse(part.trim());
      if (v == null || !v.isFinite) return null;
      values.add(v);
    }
    return CardCrop.fromCorners([
      for (var i = 0; i < 8; i += 2) Offset(values[i], values[i + 1]),
    ]);
  }

  static String _fmt(double v) => v.toStringAsFixed(5);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CardCrop &&
        other.topLeft == topLeft &&
        other.topRight == topRight &&
        other.bottomRight == bottomRight &&
        other.bottomLeft == bottomLeft;
  }

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);

  @override
  String toString() => 'CardCrop(${encode()})';
}
