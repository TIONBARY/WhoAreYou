import 'package:flutter/widgets.dart';

/// 사각형(사진 속 명함 네 모서리)을 반듯한 직사각형으로 펴는 투영 변환.
///
/// 카드가 비스듬히 찍혀도 원근을 되돌려 정면에서 본 것처럼 만든다.
/// `Matrix4`의 3행(perspective 항)에 값을 넣어 2D 호모그래피를 4x4에 얹는 방식으로,
/// `Transform` 위젯에 그대로 물릴 수 있다.
///
/// [quad]는 좌상 → 우상 → 우하 → 좌하 순서다.
Matrix4 quadToRect(List<Offset> quad, double width, double height) {
  assert(quad.length == 4, '모서리는 네 개여야 한다');
  final dst = <Offset>[
    Offset.zero,
    Offset(width, 0),
    Offset(width, height),
    Offset(0, height),
  ];

  // 미지수 8개(a b c d e f g h)를 네 점 대응으로 푼다.
  //   X = (a*x + b*y + c) / (g*x + h*y + 1)
  //   Y = (d*x + e*y + f) / (g*x + h*y + 1)
  final a = List.generate(8, (_) => List<double>.filled(8, 0));
  final b = List<double>.filled(8, 0);
  for (var i = 0; i < 4; i++) {
    final s = quad[i];
    final d = dst[i];
    final r = i * 2;
    a[r][0] = s.dx;
    a[r][1] = s.dy;
    a[r][2] = 1;
    a[r][6] = -s.dx * d.dx;
    a[r][7] = -s.dy * d.dx;
    b[r] = d.dx;

    a[r + 1][3] = s.dx;
    a[r + 1][4] = s.dy;
    a[r + 1][5] = 1;
    a[r + 1][6] = -s.dx * d.dy;
    a[r + 1][7] = -s.dy * d.dy;
    b[r + 1] = d.dy;
  }

  final h = _solve(a, b);
  if (h == null) return _boundsFallback(quad, width, height);

  final m = Matrix4.identity();
  m.setEntry(0, 0, h[0]);
  m.setEntry(0, 1, h[1]);
  m.setEntry(0, 3, h[2]);
  m.setEntry(1, 0, h[3]);
  m.setEntry(1, 1, h[4]);
  m.setEntry(1, 3, h[5]);
  m.setEntry(3, 0, h[6]);
  m.setEntry(3, 1, h[7]);
  m.setEntry(3, 3, 1);
  return m;
}

/// [m]으로 점 하나를 옮긴다. 원근 나눗셈까지 해 준다.
Offset transformPoint(Matrix4 m, Offset p) {
  final s = m.storage;
  final x = s[0] * p.dx + s[4] * p.dy + s[12];
  final y = s[1] * p.dx + s[5] * p.dy + s[13];
  final w = s[3] * p.dx + s[7] * p.dy + s[15];
  if (w == 0) return Offset.zero;
  return Offset(x / w, y / w);
}

/// 해가 없을 때(네 점이 한 줄에 몰린 경우 등)는 외접 사각형을 늘려서라도 그린다.
Matrix4 _boundsFallback(List<Offset> quad, double width, double height) {
  var left = quad.first.dx, right = quad.first.dx;
  var top = quad.first.dy, bottom = quad.first.dy;
  for (final p in quad) {
    if (p.dx < left) left = p.dx;
    if (p.dx > right) right = p.dx;
    if (p.dy < top) top = p.dy;
    if (p.dy > bottom) bottom = p.dy;
  }
  final w = (right - left).abs() < 1e-6 ? 1.0 : right - left;
  final h = (bottom - top).abs() < 1e-6 ? 1.0 : bottom - top;
  return Matrix4.identity()
    ..scaleByDouble(width / w, height / h, 1, 1)
    ..translateByDouble(-left, -top, 0, 1);
}

/// 부분 피벗을 쓴 가우스 소거법. 특이행렬이면 null.
List<double>? _solve(List<List<double>> a, List<double> b) {
  const n = 8;
  for (var col = 0; col < n; col++) {
    var pivot = col;
    for (var row = col + 1; row < n; row++) {
      if (a[row][col].abs() > a[pivot][col].abs()) pivot = row;
    }
    if (a[pivot][col].abs() < 1e-12) return null;
    if (pivot != col) {
      final tmpRow = a[pivot];
      a[pivot] = a[col];
      a[col] = tmpRow;
      final tmpVal = b[pivot];
      b[pivot] = b[col];
      b[col] = tmpVal;
    }
    final diag = a[col][col];
    for (var row = col + 1; row < n; row++) {
      final factor = a[row][col] / diag;
      if (factor == 0) continue;
      for (var k = col; k < n; k++) {
        a[row][k] -= factor * a[col][k];
      }
      b[row] -= factor * b[col];
    }
  }

  final x = List<double>.filled(n, 0);
  for (var row = n - 1; row >= 0; row--) {
    var sum = b[row];
    for (var k = row + 1; k < n; k++) {
      sum -= a[row][k] * x[k];
    }
    x[row] = sum / a[row][row];
  }
  return x;
}
