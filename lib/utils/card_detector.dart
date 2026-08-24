import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/card_crop.dart';

/// 사진에서 명함 사각형을 찾은 결과.
class CardDetection {
  const CardDetection({
    required this.imageSize,
    required this.crop,
    required this.detected,
  });

  /// 검출에 쓴(축소된) 이미지 크기. 화면 배치용 비율로만 의미가 있다.
  final Size imageSize;

  final CardCrop crop;

  /// false면 명함을 못 찾아서 기본 사각형을 돌려준 것.
  final bool detected;
}

/// 사진 속 명함의 네 모서리를 찾는다.
///
/// 외부 비전 라이브러리 없이 순수 Dart로 처리한다.
/// 흑백 → 블러 → 소벨 에지 → 허프 직선 → 사각형 후보 채점 순서고,
/// 무거운 부분은 아이솔레이트로 넘겨서 화면이 멈추지 않게 한다.
class CardDetector {
  CardDetector._();

  /// 검출용으로 줄일 긴 변 길이. 이 정도면 명함 테두리는 충분히 살아 있고 계산도 가볍다.
  static const int _workLong = 640;

  static const int _thetaBins = 180;

  /// 명함 규격 비율. 후보를 고를 때 이 값에 가까울수록 점수를 준다.
  static const double _targetAspect = 90 / 50;

  static Future<CardDetection> detectFile(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      return detectBytes(bytes);
    } on FileSystemException {
      return const CardDetection(
        imageSize: Size(_targetAspect, 1),
        crop: CardCrop.full,
        detected: false,
      );
    }
  }

  static Future<CardDetection> detectBytes(Uint8List bytes) async {
    final ui.Image image;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: _targetSize,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      // buffer는 코덱을 만들 때 넘어간다. 여기서 또 dispose하면 assert에 걸린다.
      codec.dispose();
    } on Exception {
      return const CardDetection(
        imageSize: Size(_targetAspect, 1),
        crop: CardCrop.full,
        detected: false,
      );
    }

    final width = image.width;
    final height = image.height;
    final size = Size(width.toDouble(), height.toDouble());
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) {
      return CardDetection(imageSize: size, crop: defaultCrop(size), detected: false);
    }

    final found = await compute(
      _findQuadTask,
      (data.buffer.asUint8List(), width, height),
      debugLabel: 'card-detect',
    );
    if (found == null) {
      return CardDetection(imageSize: size, crop: defaultCrop(size), detected: false);
    }

    return CardDetection(
      imageSize: size,
      crop: CardCrop.fromCorners([
        for (var i = 0; i < 8; i += 2) Offset(found[i] / width, found[i + 1] / height),
      ]),
      detected: true,
    );
  }

  /// 못 찾았을 때 쓰는 기본 영역. 가운데에 명함 비율로 놓는다.
  static CardCrop defaultCrop(Size size) {
    final imageAspect = size.width / size.height;
    // 정규화 좌표에서의 가로/세로 비 = 실제 명함 비율 / 이미지 비율
    final k = _targetAspect / imageAspect;
    double w, h;
    if (k >= 1) {
      w = 0.86;
      h = w / k;
    } else {
      h = 0.86;
      w = h * k;
    }
    final left = (1 - w) / 2;
    final top = (1 - h) / 2;
    return CardCrop(
      topLeft: Offset(left, top),
      topRight: Offset(left + w, top),
      bottomRight: Offset(left + w, top + h),
      bottomLeft: Offset(left, top + h),
    );
  }

  static ui.TargetImageSize _targetSize(int width, int height) {
    final long = math.max(width, height);
    if (long <= _workLong) return ui.TargetImageSize(width: width, height: height);
    final scale = _workLong / long;
    return ui.TargetImageSize(
      width: math.max(1, (width * scale).round()),
      height: math.max(1, (height * scale).round()),
    );
  }

  // ── 여기서부터는 아이솔레이트에서 도는 순수 계산 ────────────────────────────

  /// 좌상·우상·우하·좌하 순서로 x,y 여덟 개. 못 찾으면 null.
  static Float64List? _findQuadTask((Uint8List, int, int) task) {
    final (rgba, width, height) = task;
    final gray = _grayscale(rgba, width, height);
    final blurred = _blur3(gray, width, height);
    final magnitude = _sobel(blurred, width, height);
    final threshold = _edgeThreshold(magnitude, width, height);

    final xs = <int>[];
    final ys = <int>[];
    for (var y = 1; y < height - 1; y++) {
      final row = y * width;
      for (var x = 1; x < width - 1; x++) {
        if (magnitude[row + x] >= threshold) {
          xs.add(x);
          ys.add(y);
        }
      }
    }
    if (xs.length < 200) return null;

    final peaks = _hough(xs, ys, width, height);
    if (peaks.length < 4) return null;
    final maxVotes = peaks.first.votes.toDouble();

    final verticals = <_Line>[];
    final horizontals = <_Line>[];
    final centerX = width / 2;
    final centerY = height / 2;
    for (final peak in peaks) {
      if (_isVertical(peak)) {
        if (verticals.length < 8 &&
            _accept(verticals, _lineX(peak, centerY), centerY, true, width * 0.04)) {
          verticals.add(_refine(peak, xs, ys));
        }
      } else if (_isHorizontal(peak)) {
        if (horizontals.length < 8 &&
            _accept(horizontals, _lineY(peak, centerX), centerX, false, height * 0.04)) {
          horizontals.add(_refine(peak, xs, ys));
        }
      }
    }
    if (verticals.length < 2 || horizontals.length < 2) return null;

    verticals.sort((a, b) => _lineX(a, centerY).compareTo(_lineX(b, centerY)));
    horizontals.sort((a, b) => _lineY(a, centerX).compareTo(_lineY(b, centerX)));

    var bestScore = -1.0;
    Float64List? best;
    final imageArea = width * height;

    for (var i = 0; i < verticals.length; i++) {
      for (var j = i + 1; j < verticals.length; j++) {
        if (_lineX(verticals[j], centerY) - _lineX(verticals[i], centerY) < width * 0.20) {
          continue;
        }
        for (var k = 0; k < horizontals.length; k++) {
          for (var l = k + 1; l < horizontals.length; l++) {
            if (_lineY(horizontals[l], centerX) - _lineY(horizontals[k], centerX) <
                height * 0.12) {
              continue;
            }
            final quad = _cornersOf(
              verticals[i],
              verticals[j],
              horizontals[k],
              horizontals[l],
            );
            if (quad == null) continue;

            var outside = false;
            for (final p in quad) {
              if (p.dx < -0.04 * width ||
                  p.dx > 1.04 * width ||
                  p.dy < -0.04 * height ||
                  p.dy > 1.04 * height) {
                outside = true;
                break;
              }
            }
            if (outside) continue;

            final fraction = _area(quad) / imageArea;
            if (fraction < 0.10 || fraction > 0.99) continue;

            final wTop = (quad[1] - quad[0]).distance;
            final wBottom = (quad[2] - quad[3]).distance;
            final hLeft = (quad[3] - quad[0]).distance;
            final hRight = (quad[2] - quad[1]).distance;
            // 원근이 아무리 심해도 마주 보는 변 길이가 배로 차이 나진 않는다.
            if (_ratio(wTop, wBottom) < 0.55 || _ratio(hLeft, hRight) < 0.55) continue;

            var corners = quad;
            var aspect = ((wTop + wBottom) / 2) / ((hLeft + hRight) / 2);
            if (aspect < 1) {
              // 명함을 세로로 세워 찍은 경우. 긴 변이 위로 오게 한 칸 돌린다.
              corners = [quad[3], quad[0], quad[1], quad[2]];
              aspect = 1 / aspect;
            }
            if (aspect < 1.15 || aspect > 3.0) continue;

            final votes = verticals[i].votes +
                verticals[j].votes +
                horizontals[k].votes +
                horizontals[l].votes;
            final voteScore = votes / (4 * maxVotes);
            final aspectScore = 1 - math.min(1.0, (aspect - _targetAspect).abs() / 0.9);
            final score = voteScore + aspectScore * 1.6 + fraction * 0.8;

            if (score > bestScore) {
              bestScore = score;
              best = Float64List.fromList([
                for (final p in corners) ...[p.dx, p.dy],
              ]);
            }
          }
        }
      }
    }
    return best;
  }

  static double _ratio(double a, double b) {
    final big = math.max(a, b);
    if (big <= 0) return 0;
    return math.min(a, b) / big;
  }

  static List<Offset>? _cornersOf(_Line left, _Line right, _Line top, _Line bottom) {
    final tl = _intersect(left, top);
    final tr = _intersect(right, top);
    final br = _intersect(right, bottom);
    final bl = _intersect(left, bottom);
    if (tl == null || tr == null || br == null || bl == null) return null;
    return [tl, tr, br, bl];
  }

  static double _area(List<Offset> quad) {
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = quad[i];
      final b = quad[(i + 1) % 4];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  static Offset? _intersect(_Line a, _Line b) {
    final ca = math.cos(a.theta), sa = math.sin(a.theta);
    final cb = math.cos(b.theta), sb = math.sin(b.theta);
    final det = ca * sb - sa * cb;
    if (det.abs() < 1e-6) return null;
    return Offset(
      (a.rho * sb - b.rho * sa) / det,
      (b.rho * ca - a.rho * cb) / det,
    );
  }

  /// 법선이 x축에 가까우면 화면상 세로선이다(±34°).
  static bool _isVertical(_Line line) => line.theta < 0.6 || line.theta > math.pi - 0.6;

  static bool _isHorizontal(_Line line) => (line.theta - math.pi / 2).abs() < 0.6;

  static double _lineX(_Line line, double y) =>
      (line.rho - y * math.sin(line.theta)) / math.cos(line.theta);

  static double _lineY(_Line line, double x) =>
      (line.rho - x * math.cos(line.theta)) / math.sin(line.theta);

  /// 이미 뽑아 둔 선과 너무 가까우면(같은 테두리를 두 번 잡은 것) 버린다.
  static bool _accept(
    List<_Line> kept,
    double position,
    double at,
    bool vertical,
    double minGap,
  ) {
    final gap = math.max(minGap, 12.0);
    for (final line in kept) {
      final other = vertical ? _lineX(line, at) : _lineY(line, at);
      if ((other - position).abs() < gap) return false;
    }
    return true;
  }

  /// 허프는 1도 단위라 긴 변에서는 10px쯤 어긋난다.
  /// 근처 에지 점들로 직선을 다시 맞춰 정밀도를 올린다.
  static _Line _refine(_Line line, List<int> xs, List<int> ys) {
    final c = math.cos(line.theta), s = math.sin(line.theta);
    var sumX = 0.0, sumY = 0.0, count = 0;
    for (var i = 0; i < xs.length; i++) {
      if ((xs[i] * c + ys[i] * s - line.rho).abs() <= 3) {
        sumX += xs[i];
        sumY += ys[i];
        count++;
      }
    }
    if (count < 30) return line;

    final meanX = sumX / count, meanY = sumY / count;
    var sxx = 0.0, sxy = 0.0, syy = 0.0;
    for (var i = 0; i < xs.length; i++) {
      if ((xs[i] * c + ys[i] * s - line.rho).abs() > 3) continue;
      final dx = xs[i] - meanX, dy = ys[i] - meanY;
      sxx += dx * dx;
      sxy += dx * dy;
      syy += dy * dy;
    }

    // 점들이 가장 길게 퍼진 방향이 직선의 방향, 그와 수직인 쪽이 법선이다.
    final axis = 0.5 * math.atan2(2 * sxy, sxx - syy);
    final nx = -math.sin(axis), ny = math.cos(axis);
    var theta = math.atan2(ny, nx);
    var rho = meanX * nx + meanY * ny;
    while (theta < 0) {
      theta += math.pi;
      rho = -rho;
    }
    while (theta >= math.pi) {
      theta -= math.pi;
      rho = -rho;
    }

    var delta = (theta - line.theta).abs();
    if (delta > math.pi / 2) delta = math.pi - delta;
    // 엉뚱한 방향으로 튀면 원래 값을 그대로 쓴다.
    if (delta > 0.25) return line;
    return _Line(rho, theta, line.votes);
  }

  static List<_Line> _hough(List<int> xs, List<int> ys, int width, int height) {
    final cosT = Float64List(_thetaBins);
    final sinT = Float64List(_thetaBins);
    for (var t = 0; t < _thetaBins; t++) {
      final angle = t * math.pi / _thetaBins;
      cosT[t] = math.cos(angle);
      sinT[t] = math.sin(angle);
    }

    final diagonal = math.sqrt(width * width + height * height).ceil();
    final rhoBins = 2 * diagonal + 1;
    final acc = Int32List(_thetaBins * rhoBins);
    for (var i = 0; i < xs.length; i++) {
      final x = xs[i].toDouble();
      final y = ys[i].toDouble();
      for (var t = 0; t < _thetaBins; t++) {
        acc[t * rhoBins + (x * cosT[t] + y * sinT[t]).round() + diagonal]++;
      }
    }

    final minVotes = math.max(30, (math.min(width, height) * 0.16).round());
    final peaks = <_Line>[];
    for (var t = 0; t < _thetaBins; t++) {
      final base = t * rhoBins;
      for (var r = 2; r < rhoBins - 2; r++) {
        final v = acc[base + r];
        if (v < minVotes) continue;
        if (v < acc[base + r - 1] ||
            v < acc[base + r + 1] ||
            v < acc[base + r - 2] ||
            v < acc[base + r + 2]) {
          continue;
        }
        if (t > 0 && v < acc[base - rhoBins + r]) continue;
        if (t < _thetaBins - 1 && v < acc[base + rhoBins + r]) continue;
        peaks.add(_Line((r - diagonal).toDouble(), t * math.pi / _thetaBins, v));
      }
    }
    peaks.sort((a, b) => b.votes.compareTo(a.votes));
    return peaks;
  }

  static int _edgeThreshold(Int32List magnitude, int width, int height) {
    final hist = Int32List(1024);
    for (final v in magnitude) {
      hist[v > 1023 ? 1023 : v]++;
    }
    // 에지가 너무 많으면 허프가 느려지고 잡선도 늘어난다. 센 쪽부터 잘라 쓴다.
    final target = math.min(28000, (width * height * 0.08).round());
    var count = 0;
    for (var v = 1023; v >= 0; v--) {
      count += hist[v];
      if (count >= target) return math.max(v, 45);
    }
    return 45;
  }

  static Int32List _grayscale(Uint8List rgba, int width, int height) {
    final out = Int32List(width * height);
    for (var i = 0, p = 0; i < out.length; i++, p += 4) {
      out[i] = (77 * rgba[p] + 150 * rgba[p + 1] + 29 * rgba[p + 2]) >> 8;
    }
    return out;
  }

  static Int32List _blur3(Int32List src, int width, int height) {
    final tmp = Int32List(width * height);
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        final left = src[row + (x > 0 ? x - 1 : 0)];
        final right = src[row + (x < width - 1 ? x + 1 : width - 1)];
        tmp[row + x] = (left + src[row + x] + right) ~/ 3;
      }
    }
    final out = Int32List(width * height);
    for (var y = 0; y < height; y++) {
      final up = (y > 0 ? y - 1 : 0) * width;
      final row = y * width;
      final down = (y < height - 1 ? y + 1 : height - 1) * width;
      for (var x = 0; x < width; x++) {
        out[row + x] = (tmp[up + x] + tmp[row + x] + tmp[down + x]) ~/ 3;
      }
    }
    return out;
  }

  static Int32List _sobel(Int32List src, int width, int height) {
    final out = Int32List(width * height);
    for (var y = 1; y < height - 1; y++) {
      final row = y * width;
      final up = row - width;
      final down = row + width;
      for (var x = 1; x < width - 1; x++) {
        final gx = -src[up + x - 1] +
            src[up + x + 1] -
            2 * src[row + x - 1] +
            2 * src[row + x + 1] -
            src[down + x - 1] +
            src[down + x + 1];
        final gy = -src[up + x - 1] -
            2 * src[up + x] -
            src[up + x + 1] +
            src[down + x - 1] +
            2 * src[down + x] +
            src[down + x + 1];
        out[row + x] = gx.abs() + gy.abs();
      }
    }
    return out;
  }
}

class _Line {
  const _Line(this.rho, this.theta, this.votes);

  final double rho;

  /// 법선 각도. 0~π 범위다.
  final double theta;

  final int votes;
}
