import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/business_card.dart';
import 'card_face.dart';

/// 3D 명함 뷰어.
///
/// 손가락으로 좌우로 끌면 Y축으로 돌아가고, 위아래로 끌면 살짝 기운다.
/// 손을 떼면 관성만큼 더 돌다가 앞/뒤 중 가까운 면으로 스르륵 붙는다.
/// 두께(옆면), 각도에 따라 움직이는 광택, 바닥 그림자까지 있어서 실제 카드처럼 보인다.
class Card3DView extends StatefulWidget {
  const Card3DView({
    super.key,
    required this.card,
    this.interactive = true,
    this.showShadow = true,
    this.radius = 18,
    this.introHint = false,
    this.initialRotationY = 0,
    this.initialRotationX = 0,
    this.onSideChanged,
  });

  final BusinessCard card;

  /// false면 제스처를 받지 않는다(리스트 썸네일 등).
  final bool interactive;
  final bool showShadow;
  final double radius;

  /// 처음 열릴 때 살짝 흔들어 "돌릴 수 있다"는 걸 알려준다.
  final bool introHint;

  /// 처음 보여줄 각도(라디안). 기울여 놓은 채로 세워 둘 때 쓴다.
  final double initialRotationY;
  final double initialRotationX;

  /// 보이는 면이 바뀔 때 호출된다.
  final ValueChanged<CardSide>? onSideChanged;

  @override
  State<Card3DView> createState() => Card3DViewState();
}

class Card3DViewState extends State<Card3DView> with SingleTickerProviderStateMixin {
  /// 원근 강도. 값이 클수록 과장된 원근이 된다.
  static const double _perspective = 0.0011;

  /// 카드 두께(카드 폭 대비 비율).
  static const double _thicknessRatio = 0.011;

  /// 옆면을 몇 겹으로 쌓아 두께를 표현할지.
  static const int _edgeLayers = 7;

  late double _rotY = widget.initialRotationY;
  late double _rotX = widget.initialRotationX;
  bool _dragging = false;

  late final AnimationController _anim;
  Animation<double>? _animY;
  Animation<double>? _animX;

  late CardSide _lastSide =
      math.cos(widget.initialRotationY) >= 0 ? CardSide.front : CardSide.back;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))
      ..addListener(() {
        setState(() {
          if (_animY != null) _rotY = _animY!.value;
          if (_animX != null) _rotX = _animX!.value;
        });
        _notifySide();
      });
    if (widget.introHint) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _playIntro());
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _notifySide() {
    final side = math.cos(_rotY) >= 0 ? CardSide.front : CardSide.back;
    if (side != _lastSide) {
      _lastSide = side;
      widget.onSideChanged?.call(side);
    }
  }

  Future<void> _playIntro() async {
    if (!mounted) return;
    await _animateTo(rotY: -0.28, rotX: 0.14, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    if (!mounted) return;
    await _animateTo(rotY: 0, rotX: 0, duration: const Duration(milliseconds: 620), curve: Curves.elasticOut);
  }

  Future<void> _animateTo({
    required double rotY,
    required double rotX,
    Duration duration = const Duration(milliseconds: 520),
    Curve curve = Curves.easeOutCubic,
  }) {
    _anim.stop();
    _animY = Tween<double>(begin: _rotY, end: rotY).animate(CurvedAnimation(parent: _anim, curve: curve));
    _animX = Tween<double>(begin: _rotX, end: rotX).animate(CurvedAnimation(parent: _anim, curve: curve));
    _anim.duration = duration;
    return _anim.forward(from: 0);
  }

  /// 가까운 앞/뒤 면으로 스냅. [extra]만큼 더 돌린 위치를 기준으로 계산한다.
  void _settle({double extra = 0}) {
    final target = (( _rotY + extra) / math.pi).roundToDouble() * math.pi;
    final distance = (target - _rotY).abs();
    final ms = (320 + distance * 190).clamp(320.0, 1100.0).toInt();
    _animateTo(rotY: target, rotX: 0, duration: Duration(milliseconds: ms), curve: Curves.easeOutCubic);
  }

  /// 바깥에서 부르는 뒤집기 버튼용.
  void flip() {
    final target = _rotY + math.pi;
    _animateTo(
      rotY: (target / math.pi).roundToDouble() * math.pi,
      rotX: 0,
      duration: const Duration(milliseconds: 620),
      curve: Curves.easeInOutCubic,
    );
  }

  void reset() => _animateTo(rotY: 0, rotX: 0);

  void _onPanDown(DragDownDetails _) {
    _anim.stop();
    _dragging = true;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      // Flutter는 +z가 화면 안쪽이라, 오른쪽으로 밀었을 때 오른쪽 모서리가 뒤로 넘어가려면
      // 회전각을 빼야 한다. 실제 카드를 손으로 밀어 돌리는 것과 같은 방향이 된다.
      _rotY -= details.delta.dx * 0.011;
      _rotX = (_rotX + details.delta.dy * 0.008).clamp(-0.5, 0.5);
    });
    _notifySide();
  }

  void _onPanEnd(DragEndDetails details) {
    _dragging = false;
    // 튕긴 속도만큼 더 돌아간 지점을 기준으로 가까운 면에 붙인다.
    final vx = details.velocity.pixelsPerSecond.dx;
    _settle(extra: (-vx * 0.00085).clamp(-math.pi * 1.5, math.pi * 1.5));
  }

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final height = width / kCardAspectRatio;
        return SizedBox(
          width: width,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (widget.showShadow) _shadow(width, height),
              _card(width, height),
            ],
          ),
        );
      },
    );

    if (!widget.interactive) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: _onPanDown,
      onPanUpdate: _onPanUpdate,
      onPanEnd: _onPanEnd,
      onPanCancel: () {
        _dragging = false;
        _settle();
      },
      onDoubleTap: flip,
      child: content,
    );
  }

  /// 카드가 기운 방향으로 따라 움직이는 바닥 그림자.
  Widget _shadow(double width, double height) {
    final cos = math.cos(_rotY).abs();
    final sin = math.sin(_rotY);
    return Positioned(
      bottom: height * 0.04,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..translateByDouble(sin * width * 0.09, 0, 0, 1)
          ..scaleByDouble(0.60 + cos * 0.32, 1, 1, 1),
        child: Container(
          width: width * 0.86,
          height: height * 0.10,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05 + cos * 0.07),
                blurRadius: 30 - _rotX.abs() * 12,
                spreadRadius: 2,
                offset: Offset(0, 10 + _rotX * 8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(double width, double height) {
    final thickness = width * _thicknessRatio;
    final half = thickness / 2;
    final showFront = math.cos(_rotY) >= 0;

    final transform = Matrix4.identity()
      ..setEntry(3, 2, _perspective)
      ..rotateX(_rotX)
      ..rotateY(_rotY);

    return Transform(
      alignment: Alignment.center,
      transform: transform,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ..._edgeSlab(width, height, thickness),
          _faceLayer(
            z: half,
            child: _face(showFront ? CardSide.front : CardSide.back, width, height, showFront),
            mirrored: !showFront,
          ),
        ],
      ),
    );
  }

  /// 옆면(종이 두께). 얇은 판을 여러 겹 겹쳐 실제 두께처럼 보이게 한다.
  List<Widget> _edgeSlab(double width, double height, double thickness) {
    final base = widget.card.hasFront || widget.card.hasBack
        ? const Color(0xFFE6E2DA)
        : Color.lerp(widget.card.color, const Color(0xFFEDEAE4), 0.72)!;
    // 정면에서 볼 때 옆면이 카드 면 밖으로 삐져나와 테두리처럼 보이지 않도록 살짝 안쪽으로 넣는다.
    const inset = 0.75;
    return List.generate(_edgeLayers, (i) {
      final t = i / (_edgeLayers - 1);
      final z = thickness / 2 - thickness * t;
      final shade = Color.lerp(base, Colors.black, 0.04 + t * 0.26)!;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()..translateByDouble(0, 0, z, 1),
        child: Container(
          width: width - inset * 2,
          height: height - inset * 2,
          decoration: BoxDecoration(
            color: shade,
            borderRadius: BorderRadius.circular(widget.radius - inset),
          ),
        ),
      );
    });
  }

  /// 카드 면을 두께의 절반만큼 앞으로 빼서 배치한다.
  /// 뒷면은 Y축으로 180도 돌려 글자가 거울처럼 뒤집히지 않게 한다.
  Widget _faceLayer({required double z, required Widget child, required bool mirrored}) {
    final m = Matrix4.identity();
    if (mirrored) m.rotateY(math.pi);
    m.multiply(Matrix4.translationValues(0, 0, z));
    return Transform(alignment: Alignment.center, transform: m, child: child);
  }

  Widget _face(CardSide side, double width, double height, bool front) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: CardFace(card: widget.card, side: side, radius: widget.radius),
          ),
          _gloss(front),
          // 종이 가장자리 하이라이트
          IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 기울인 각도를 따라 흐르는 광택. 각도가 클수록 세게 번쩍인다.
  Widget _gloss(bool front) {
    // 뒷면은 화면상 좌우가 반대라 광택 방향도 뒤집어 준다.
    final dirY = front ? math.sin(_rotY) : -math.sin(_rotY);
    final dirX = math.sin(_rotX);
    final intensity = (0.06 + math.sin(_rotY).abs() * 0.22 + _rotX.abs() * 0.20).clamp(0.0, 0.34);
    return IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-dirY * 1.6, -dirX * 1.6 - 0.6),
            end: Alignment(dirY * 1.6, dirX * 1.6 + 0.6),
            colors: [
              Colors.white.withValues(alpha: intensity),
              Colors.white.withValues(alpha: intensity * 0.10),
              Colors.black.withValues(alpha: intensity * 0.34),
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }

  /// 지금 드래그 중인지(상세 화면에서 힌트 문구 감출 때 쓴다).
  bool get isDragging => _dragging;
}
