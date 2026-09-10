import 'dart:io';

import 'package:flutter/material.dart';

import '../models/back_design.dart';
import '../models/business_card.dart';
import 'cropped_photo.dart';

/// 사진이 없는 뒷면을 [BackDesign] 대로 그린다.
///
/// **뒷면 이미지 파일은 없다.** 앞면 사진에서 로고 자리만 떠다 확대해 얹고 회사명을 쓴다.
/// 그래서 앞면 사진이 사라지면 로고도 같이 사라지고 회사명만 남는다.
///
/// 명함 면에 글자를 그리는 유일한 곳이다. 사진이 있는 면에는 여전히 아무것도 안 쓴다.
class DesignedBack extends StatelessWidget {
  const DesignedBack({
    super.key,
    required this.card,
    required this.design,
    required this.scale,
  });

  final BusinessCard card;
  final BackDesign design;

  /// 카드 폭 360을 1로 본 배율. 썸네일과 상세 뷰가 같은 그림이 되게 한다.
  final double scale;

  bool get _logoReady {
    if (!design.hasLogo) return false;
    final path = card.frontImagePath;
    return path != null && path.isNotEmpty && File(path).existsSync();
  }

  @override
  Widget build(BuildContext context) {
    final fg = design.foregroundColor;
    final showLogo = _logoReady;
    final showName = design.hasCompany;

    return DecoratedBox(
      decoration: BoxDecoration(
        // 단색이면 인쇄물처럼 밋밋해서, 같은 색에서 아주 살짝만 기울인다.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(design.backgroundColor, Colors.white, 0.05)!,
            Color.lerp(design.backgroundColor, Colors.black, 0.06)!,
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 26 * scale, vertical: 18 * scale),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (showLogo)
              Flexible(
                child: _LogoView(
                  card: card,
                  rect: design.logo!,
                  maxHeight: (showName ? 0.42 : 0.62) * 200 * scale,
                ),
              ),
            if (showLogo && showName) SizedBox(height: 14 * scale),
            if (showName) ...[
              Text(
                design.company,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: (showLogo ? 19 : 24) * scale,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4 * scale,
                  height: 1.2,
                ),
              ),
              if (design.tagline != null && design.tagline!.isNotEmpty) ...[
                SizedBox(height: 6 * scale),
                Text(
                  design.tagline!,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.55),
                    fontSize: 9.5 * scale,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 1.4 * scale,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// 앞면 사진에서 로고 자리만 확대해 그린다.
///
/// 잘라 낸 이미지를 따로 만들지 않는다. 앞면을 통째로 그리되 로고가 화면을 채우도록
/// 키워서 밀어 넣고 나머지를 잘라 낸다. [CroppedPhoto]가 명함을 펴는 것과 같은 방식이다.
class _LogoView extends StatelessWidget {
  const _LogoView({
    required this.card,
    required this.rect,
    required this.maxHeight,
  });

  final BusinessCard card;

  /// 명함 좌표계(0~1)에서 로고가 차지하는 사각형.
  final Rect rect;

  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 200.0;
        final limitHeight = constraints.maxHeight.isFinite
            ? (constraints.maxHeight < maxHeight ? constraints.maxHeight : maxHeight)
            : maxHeight;

        // 명함 좌표는 가로세로 축척이 달라서(90:50) 실제 비율로 되돌려야 안 찌그러진다.
        final aspect = (rect.width / rect.height) * (90 / 50);

        var width = boxWidth * 0.62;
        var height = width / aspect;
        if (height > limitHeight) {
          height = limitHeight;
          width = height * aspect;
        }
        if (width > boxWidth) {
          width = boxWidth;
          height = width / aspect;
        }
        if (width <= 0 || height <= 0) return const SizedBox.shrink();

        // 로고가 이만큼일 때 명함 한 장은 이만큼이다.
        final cardWidth = width / rect.width;
        final cardHeight = height / rect.height;

        return SizedBox(
          width: width,
          height: height,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: Offset(-rect.left * cardWidth, -rect.top * cardHeight),
                child: SizedBox(
                  width: cardWidth,
                  height: cardHeight,
                  child: CroppedPhoto(
                    file: File(card.frontImagePath!),
                    crop: card.frontCrop,
                    errorBuilder: (_) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
