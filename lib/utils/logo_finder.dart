import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// 앞면에서 로고를 찾은 결과.
class LogoFind {
  const LogoFind({this.logo, required this.background});

  /// 명함 좌표계(0~1)에서 로고가 차지하는 사각형. 못 찾으면 null.
  final Rect? logo;

  /// 명함 바탕색(ARGB). 로고를 못 찾아도 이 값은 쓸모가 있다. 뒷면 바탕에 그대로 쓴다.
  final int background;

  bool get found => logo != null;
}

/// 반듯하게 편 앞면 그림에서 **회사 로고로 보이는 덩어리**를 찾는다.
///
/// 외부 비전 라이브러리 없이 순수 Dart다. 하는 일은 단순하다.
/// 바탕색을 정하고, 바탕과 다른 픽셀(잉크)을 모으고, **글자로 읽힌 자리를 빼고**,
/// 남은 잉크 중 가장 큰 덩어리를 로고로 본다.
///
/// 글자 자리를 빼는 게 핵심이라 OCR 결과(텍스트 박스)가 반드시 있어야 쓸모가 있다.
/// 그게 없으면 회사명 글자가 통째로 로고로 잡힌다.
class LogoFinder {
  LogoFinder._();

  /// 계산에 쓸 긴 변 길이. 로고 덩어리를 가리는 데는 이 정도로 충분하다.
  static const int _workLong = 360;

  /// 로고 덩어리가 차지해도 되는 넓이 범위(명함 넓이 대비).
  /// 너무 작으면 얼룩이고, 너무 크면 배경 무늬나 테두리다.
  static const double _minArea = 0.002;
  static const double _maxArea = 0.35;

  /// [imagePath]는 [CardSnapshot]이 만든 **이미 펴진** 명함 그림이어야 한다.
  /// [textBoxes]는 같은 그림에서 읽힌 글자 자리(0~1로 정규화).
  static Future<LogoFind> find(String imagePath, List<Rect> textBoxes) async {
    try {
      return findBytes(await File(imagePath).readAsBytes(), textBoxes);
    } on FileSystemException {
      return const LogoFind(background: 0xFFFFFFFF);
    }
  }

  static Future<LogoFind> findBytes(Uint8List bytes, List<Rect> textBoxes) async {
    final ui.Image image;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: _targetSize,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      codec.dispose();
    } on Exception {
      return const LogoFind(background: 0xFFFFFFFF);
    }

    final width = image.width;
    final height = image.height;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null || width < 8 || height < 8) {
      return const LogoFind(background: 0xFFFFFFFF);
    }

    final flatBoxes = <double>[
      for (final box in textBoxes) ...[box.left, box.top, box.right, box.bottom],
    ];

    final result = await compute(
      _findLogoTask,
      (data.buffer.asUint8List(), width, height, flatBoxes),
      debugLabel: 'logo-find',
    );

    final background = result.$2;
    final rect = result.$1;
    return LogoFind(
      logo: rect == null
          ? null
          : Rect.fromLTRB(rect[0], rect[1], rect[2], rect[3]),
      background: background,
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
}

/// 아이솔레이트에서 도는 본체. `(로고 사각형, 바탕색)`을 돌려준다.
(List<double>?, int) _findLogoTask((Uint8List, int, int, List<double>) input) {
  final (pixels, width, height, flatBoxes) = input;

  final background = _estimateBackground(pixels, width, height);
  final bgR = (background >> 16) & 0xFF;
  final bgG = (background >> 8) & 0xFF;
  final bgB = background & 0xFF;

  // ── 격자로 뭉친다 ──────────────────────────────────────────────────────────
  // 픽셀 하나하나로 덩어리를 이으면 로고의 도형과 글자가 따로 놀아서 조각난다.
  // 몇 픽셀씩 묶어 셀로 보면 가까운 조각이 자연스럽게 한 덩어리가 된다.
  final cell = math.max(3, (width / 90).round());
  final cols = (width / cell).ceil();
  final rows = (height / cell).ceil();
  if (cols < 4 || rows < 4) return (null, background);

  final inkCount = Int32List(cols * rows);
  final cellArea = Int32List(cols * rows);

  for (var y = 0; y < height; y++) {
    final gy = y ~/ cell;
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      final gi = gy * cols + (x ~/ cell);
      cellArea[gi]++;
      // 알파가 거의 없으면 배경으로 친다.
      if (pixels[i + 3] < 32) continue;
      final dr = (pixels[i] - bgR).abs();
      final dg = (pixels[i + 1] - bgG).abs();
      final db = (pixels[i + 2] - bgB).abs();
      if (dr + dg + db > 105 || math.max(dr, math.max(dg, db)) > 52) {
        inkCount[gi]++;
      }
    }
  }

  final filled = List<bool>.filled(cols * rows, false);
  for (var i = 0; i < filled.length; i++) {
    final area = cellArea[i];
    if (area == 0) continue;
    filled[i] = inkCount[i] / area > 0.12;
  }

  // ── 글자로 읽힌 자리를 뺀다 ────────────────────────────────────────────────
  // 여기가 이 검출기의 전부라고 해도 된다. 안 빼면 회사명 글자가 로고로 잡힌다.
  for (var b = 0; b + 3 < flatBoxes.length; b += 4) {
    // 글자 획이 박스를 살짝 삐져나오는 일이 잦아서 넉넉히 잡는다.
    final left = ((flatBoxes[b] * width) / cell).floor() - 1;
    final top = ((flatBoxes[b + 1] * height) / cell).floor() - 1;
    final right = ((flatBoxes[b + 2] * width) / cell).ceil() + 1;
    final bottom = ((flatBoxes[b + 3] * height) / cell).ceil() + 1;
    for (var gy = math.max(0, top); gy < math.min(rows, bottom); gy++) {
      for (var gx = math.max(0, left); gx < math.min(cols, right); gx++) {
        filled[gy * cols + gx] = false;
      }
    }
  }

  // ── 덩어리 잇기 ────────────────────────────────────────────────────────────
  final seen = List<bool>.filled(cols * rows, false);
  final stack = <int>[];

  List<double>? best;
  var bestScore = 0.0;

  for (var start = 0; start < filled.length; start++) {
    if (!filled[start] || seen[start]) continue;

    seen[start] = true;
    stack.add(start);
    var count = 0;
    var minX = cols, maxX = -1, minY = rows, maxY = -1;

    while (stack.isNotEmpty) {
      final index = stack.removeLast();
      final gx = index % cols;
      final gy = index ~/ cols;
      count++;
      if (gx < minX) minX = gx;
      if (gx > maxX) maxX = gx;
      if (gy < minY) minY = gy;
      if (gy > maxY) maxY = gy;

      // 대각선까지 이웃으로 본다. 로고는 획이 비스듬히 이어지는 경우가 많다.
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          final nx = gx + dx;
          final ny = gy + dy;
          if (nx < 0 || ny < 0 || nx >= cols || ny >= rows) continue;
          final ni = ny * cols + nx;
          if (!filled[ni] || seen[ni]) continue;
          seen[ni] = true;
          stack.add(ni);
        }
      }
    }

    final boxW = (maxX - minX + 1) / cols;
    final boxH = (maxY - minY + 1) / rows;
    final area = boxW * boxH;
    if (area < LogoFinder._minArea || area > LogoFinder._maxArea) continue;
    // 명함을 통째로 두른 테두리 장식.
    if (boxW > 0.9 && boxH > 0.9) continue;

    // 사각형을 얼마나 채우는지. 얇은 선이나 밑줄은 여기서 걸린다.
    final density = count / ((maxX - minX + 1) * (maxY - minY + 1));
    if (density < 0.12) continue;

    final aspect = boxW / boxH;
    if (aspect > 9 || aspect < 1 / 9) continue;

    // 로고는 대체로 정사각형에서 가로로 조금 긴 정도다. 거기에 점수를 더 준다.
    final shape = aspect >= 0.7 && aspect <= 3.2 ? 1.35 : 1.0;
    final score = count * shape;
    if (score > bestScore) {
      bestScore = score;
      best = [
        minX * cell / width,
        minY * cell / height,
        math.min(width, (maxX + 1) * cell) / width,
        math.min(height, (maxY + 1) * cell) / height,
      ];
    }
  }

  if (best == null) return (null, background);

  // 획이 잘리지 않게 조금 넉넉히 물린다.
  const pad = 0.012;
  return (
    [
      (best[0] - pad).clamp(0.0, 1.0),
      (best[1] - pad).clamp(0.0, 1.0),
      (best[2] + pad).clamp(0.0, 1.0),
      (best[3] + pad).clamp(0.0, 1.0),
    ],
    background,
  );
}

/// 명함 바탕색. 테두리 띠의 채널별 중앙값으로 잡는다.
///
/// 평균이 아니라 중앙값인 이유는, 테두리에 로고나 색 띠가 걸쳐 있어도
/// 그쪽으로 끌려가지 않기 때문이다.
int _estimateBackground(Uint8List pixels, int width, int height) {
  final band = math.max(2, (math.min(width, height) * 0.05).round());
  final reds = <int>[];
  final greens = <int>[];
  final blues = <int>[];

  void sample(int x, int y) {
    final i = (y * width + x) * 4;
    if (pixels[i + 3] < 32) return;
    reds.add(pixels[i]);
    greens.add(pixels[i + 1]);
    blues.add(pixels[i + 2]);
  }

  // 위·아래 띠와 좌·우 띠. 큰 그림에서도 표본이 너무 많아지지 않게 건너뛰며 훑는다.
  final step = math.max(1, width ~/ 120);
  for (var y = 0; y < band; y++) {
    for (var x = 0; x < width; x += step) {
      sample(x, y);
      sample(x, height - 1 - y);
    }
  }
  for (var x = 0; x < band; x++) {
    for (var y = 0; y < height; y += step) {
      sample(x, y);
      sample(width - 1 - x, y);
    }
  }
  if (reds.isEmpty) return 0xFFFFFFFF;

  int median(List<int> values) {
    values.sort();
    return values[values.length ~/ 2];
  }

  return 0xFF000000 | (median(reds) << 16) | (median(greens) << 8) | median(blues);
}
