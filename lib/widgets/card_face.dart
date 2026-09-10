import 'dart:io';

import 'package:flutter/material.dart';

import '../models/business_card.dart';
import '../models/card_crop.dart';
import 'cropped_photo.dart';
import 'designed_back.dart';

/// 명함 규격 90x50mm 비율.
const double kCardAspectRatio = 90 / 50;

enum CardSide { front, back }

/// 명함 한 면.
///
/// 이 앱은 명함을 사진으로만 담는다. 사진이 있으면 잡아 둔 영역만 펴서 그린다.
/// 사진이 없는 뒷면은 그려 둔 뒷면([BusinessCard.backDesign])이 있으면 그걸,
/// 없으면 카드 색으로 채운 빈 면을 그린다.
class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required this.card,
    required this.side,
    this.radius = 16,
  });

  final BusinessCard card;
  final CardSide side;
  final double radius;

  bool get _hasPhoto =>
      side == CardSide.front ? _fileReady(card.frontImagePath) : _fileReady(card.backImagePath);

  static bool _fileReady(String? path) =>
      path != null && path.isNotEmpty && File(path).existsSync();

  /// 사진 안에서 명함이 차지하는 영역. null이면 영역을 안 잡은 옛 사진이다.
  CardCrop? get _crop => side == CardSide.front ? card.frontCrop : card.backCrop;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
          final scale = width / 360.0;
          if (_hasPhoto) {
            final path = side == CardSide.front ? card.frontImagePath! : card.backImagePath!;
            return CroppedPhoto(
              file: File(path),
              crop: _crop,
              // 파일이 사라져도 카드 모양은 유지된다.
              errorBuilder: (_) => _fallback(scale),
            );
          }
          return _fallback(scale);
        },
      ),
    );
  }

  /// 사진이 없을 때(또는 파일이 사라졌을 때) 그릴 면.
  /// 뒷면에 한해 그려 둔 뒷면이 빈 면을 대신한다.
  Widget _fallback(double scale) {
    final design = card.backDesign;
    if (side == CardSide.back && design != null) {
      return DesignedBack(card: card, design: design, scale: scale);
    }
    return _BlankFace(color: card.color, scale: scale);
  }
}

/// 사진도 그려 둔 뒷면도 없는 면. 카드 색으로 채우고 아주 옅게 무늬만 넣는다.
/// **여기에 글자를 넣지 말 것.** 이 앱은 명함 텍스트를 들고 있지 않다.
/// 글자가 나가는 곳은 [DesignedBack] 하나뿐이고, 거기 글자는 사용자가 확인한 회사명이다.
class _BlankFace extends StatelessWidget {
  const _BlankFace({required this.color, required this.scale});

  final Color color;

  /// 카드 폭 360을 1로 본 배율. 썸네일과 상세 뷰가 같은 그림이 되게 한다.
  final double scale;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(color, Colors.white, 0.10)!,
            Color.lerp(color, Colors.black, 0.18)!,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.badge_outlined,
          size: 34 * scale,
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
    );
  }
}
