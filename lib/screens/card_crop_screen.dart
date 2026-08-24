import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/card_crop.dart';
import '../utils/card_detector.dart';
import '../widgets/card_face.dart';
import '../widgets/cropped_photo.dart';

/// 찍은 사진에서 명함 영역을 잡는 화면.
///
/// 열자마자 자동으로 네 모서리를 찾아 올려 주고, 어긋난 건 코너를 끌어 고친다.
/// 아래 미리보기가 실제 저장될 모습이라 여기서 맞으면 카드에서도 맞다.
/// 확정하면 잘린 사진이 아니라 [CardCrop](정규화된 네 모서리)을 돌려준다.
class CardCropScreen extends StatefulWidget {
  const CardCropScreen({
    super.key,
    required this.imagePath,
    required this.side,
    this.initialCrop,
  });

  final String imagePath;
  final CardSide side;

  /// 이미 잡아 둔 영역이 있으면 그걸 띄운다(영역만 다시 잡을 때).
  final CardCrop? initialCrop;

  @override
  State<CardCropScreen> createState() => _CardCropScreenState();
}

class _CardCropScreenState extends State<CardCropScreen> {
  /// 코너를 잡았다고 볼 손가락 거리.
  static const double _grabRadius = 46;

  Size _imageSize = const Size(3, 4);
  CardCrop? _crop;
  bool _busy = true;

  int? _activeCorner;
  bool _movingAll = false;
  Offset? _touch;
  Offset _dragStart = Offset.zero;
  CardCrop _dragOrigin = CardCrop.full;

  /// 사진이 실제로 그려진 영역. 빌드할 때 채워서 제스처 좌표 변환에 쓴다.
  Rect _view = Rect.zero;

  String get _label => widget.side == CardSide.front ? '앞면' : '뒷면';

  @override
  void initState() {
    super.initState();
    _detect(useInitial: true);
  }

  Future<void> _detect({bool useInitial = false}) async {
    setState(() => _busy = true);
    final result = await CardDetector.detectFile(widget.imagePath);
    if (!mounted) return;

    final keepInitial = useInitial && widget.initialCrop != null;
    setState(() {
      _imageSize = result.imageSize;
      _crop = keepInitial ? widget.initialCrop : result.crop;
      _busy = false;
    });

    if (!keepInitial && !result.detected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('명함 테두리를 못 찾았습니다. 모서리를 직접 맞춰 주세요')),
      );
    }
  }

  Offset _toView(Offset normalized) => Offset(
        _view.left + normalized.dx * _view.width,
        _view.top + normalized.dy * _view.height,
      );

  Offset _toNormalized(Offset point) => Offset(
        ((point.dx - _view.left) / _view.width).clamp(0.0, 1.0),
        ((point.dy - _view.top) / _view.height).clamp(0.0, 1.0),
      );

  void _onPanStart(DragStartDetails details) {
    final crop = _crop;
    if (crop == null || _view.isEmpty) return;
    final point = details.localPosition;

    var nearest = -1;
    var nearestDistance = _grabRadius;
    final corners = crop.corners;
    for (var i = 0; i < 4; i++) {
      final distance = (_toView(corners[i]) - point).distance;
      if (distance < nearestDistance) {
        nearest = i;
        nearestDistance = distance;
      }
    }

    setState(() {
      _dragStart = point;
      _dragOrigin = crop;
      _touch = point;
      if (nearest >= 0) {
        _activeCorner = nearest;
        _movingAll = false;
      } else {
        _activeCorner = null;
        // 사각형 안을 잡으면 네 점을 통째로 옮긴다.
        _movingAll = (Path()..addPolygon(corners.map(_toView).toList(), true)).contains(point);
      }
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_view.isEmpty) return;
    final point = details.localPosition;
    final index = _activeCorner;

    if (index != null) {
      final moved = _dragOrigin.withCorner(index, _toNormalized(point));
      // 나비넥타이가 되면 무시한다. 손가락은 계속 따라간다.
      if (moved.isSane) setState(() => _crop = moved);
      setState(() => _touch = point);
      return;
    }

    if (_movingAll) {
      final delta = point - _dragStart;
      final moved = _dragOrigin.translated(
        Offset(delta.dx / _view.width, delta.dy / _view.height),
      );
      if (moved.insideUnit) setState(() => _crop = moved);
      setState(() => _touch = point);
    }
  }

  void _endDrag() {
    setState(() {
      _activeCorner = null;
      _movingAll = false;
      _touch = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final crop = _crop;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('$_label 명함 영역'),
        leading: IconButton(
          tooltip: '취소',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          TextButton(
            onPressed: crop == null ? null : () => Navigator.of(context).pop(crop),
            child: const Text('완료', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _stage(crop)),
          _bottomBar(crop),
        ],
      ),
    );
  }

  Widget _stage(CardCrop? crop) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = Size(constraints.maxWidth, constraints.maxHeight);
        final fitted = applyBoxFit(BoxFit.contain, _imageSize, box);
        _view = Alignment.center.inscribe(fitted.destination, Offset.zero & box);

        return Stack(
          children: [
            Positioned.fromRect(
              rect: _view,
              child: Image.file(File(widget.imagePath), fit: BoxFit.fill),
            ),
            if (crop != null)
              Positioned.fill(
                child: CustomPaint(painter: _QuadPainter(view: _view, crop: crop)),
              ),
            if (crop != null)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: (_) => _endDrag(),
                  onPanCancel: _endDrag,
                ),
              ),
            if (_activeCorner != null && _touch != null) _magnifier(box, _touch!),
            if (_busy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(child: CircularProgressIndicator(color: Colors.white)),
                ),
              ),
          ],
        );
      },
    );
  }

  /// 손가락에 가린 코너를 볼 수 있게 위쪽에 확대경을 띄운다.
  Widget _magnifier(Size box, Offset touch) {
    const size = 112.0;
    const lift = 96.0;
    final maxLeft = math.max(8.0, box.width - size - 8);
    final maxTop = math.max(8.0, box.height - size - 8);
    final left = (touch.dx - size / 2).clamp(8.0, maxLeft).toDouble();
    final top = (touch.dy - size / 2 - lift).clamp(8.0, maxTop).toDouble();
    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        child: RawMagnifier(
          size: const Size(size, size),
          magnificationScale: 2.2,
          // 확대경이 손가락보다 위에 떠 있으니, 비추는 지점은 그만큼 아래로 내린다.
          focalPointOffset: Offset(touch.dx - (left + size / 2), touch.dy - (top + size / 2)),
          decoration: const MagnifierDecoration(
            shape: CircleBorder(side: BorderSide(color: Colors.white70, width: 2)),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(CardCrop? crop) {
    return Container(
      width: double.infinity,
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 132,
                  child: AspectRatio(
                    aspectRatio: kCardAspectRatio,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: crop == null
                          ? const ColoredBox(color: Colors.white10)
                          : CroppedPhoto(file: File(widget.imagePath), crop: crop),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    '이대로 명함이 만들어집니다.\n모서리를 끌어 테두리에 맞춰 주세요.',
                    style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.45),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _detect(),
                    icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                    label: const Text('자동 검출'),
                    style: _buttonStyle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => setState(() => _crop = CardCrop.full),
                    icon: const Icon(Icons.crop_free_rounded, size: 18),
                    label: const Text('사진 전체'),
                    style: _buttonStyle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static final ButtonStyle _buttonStyle = OutlinedButton.styleFrom(
    foregroundColor: Colors.white,
    side: const BorderSide(color: Colors.white24),
    padding: const EdgeInsets.symmetric(vertical: 12),
  );
}

/// 사진 위에 명함 영역을 그린다. 바깥은 어둡게 깔고 네 모서리에 핸들을 얹는다.
class _QuadPainter extends CustomPainter {
  const _QuadPainter({required this.view, required this.crop});

  final Rect view;
  final CardCrop crop;

  @override
  void paint(Canvas canvas, Size size) {
    final points = crop.corners
        .map((c) => Offset(view.left + c.dx * view.width, view.top + c.dy * view.height))
        .toList();
    final quad = Path()..addPolygon(points, true);

    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), quad),
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );

    // 삼분할 보조선. 명함 테두리에 맞췄는지 눈으로 재기 좋다.
    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    for (final t in const [1 / 3, 2 / 3]) {
      canvas.drawLine(
        Offset.lerp(points[0], points[3], t)!,
        Offset.lerp(points[1], points[2], t)!,
        guide,
      );
      canvas.drawLine(
        Offset.lerp(points[0], points[1], t)!,
        Offset.lerp(points[3], points[2], t)!,
        guide,
      );
    }

    canvas.drawPath(
      quad,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );

    final fill = Paint()..color = Colors.white;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.black.withValues(alpha: 0.45);
    for (final p in points) {
      canvas.drawCircle(p, 11, fill);
      canvas.drawCircle(p, 11, ring);
    }
  }

  @override
  bool shouldRepaint(_QuadPainter oldDelegate) =>
      oldDelegate.crop != crop || oldDelegate.view != view;
}
