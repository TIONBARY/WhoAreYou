import 'dart:io';

import 'package:flutter/material.dart';

import '../models/card_crop.dart';
import '../utils/quad_transform.dart';

/// 명함 사진을 [crop] 영역만 잘라 반듯하게 펴서 그린다.
///
/// 사진을 실제로 잘라 다시 저장하지 않는다. 원본을 정사각형 가상 캔버스에 깔고
/// 투영 변환으로 명함 네 모서리를 화면 사각형에 맞추는 방식이라, 재인코딩에 따른
/// 화질·용량 손해가 없고 나중에 영역만 다시 잡는 것도 된다.
///
/// [crop]이 null이면 예전에 저장한 사진이라는 뜻이라 그냥 꽉 채워 그린다.
class CroppedPhoto extends StatelessWidget {
  const CroppedPhoto({
    super.key,
    required this.file,
    required this.crop,
    this.errorBuilder,
  });

  final File file;
  final CardCrop? crop;
  final Widget Function(BuildContext context)? errorBuilder;

  /// 원본을 깔아 두는 가상 캔버스 한 변. 정규화 좌표(0~1)에 이 값을 곱해서 쓴다.
  static const double _canvas = 1000;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final height = constraints.maxHeight.isFinite ? constraints.maxHeight : width / 2;
        final area = crop;

        if (area == null || area.isFull) {
          return _image(context, width: width, height: height, fit: BoxFit.cover, scale: 1);
        }

        final matrix = quadToRect(
          area.corners.map((c) => c * _canvas).toList(),
          width,
          height,
        );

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
              child: Transform(
                transform: matrix,
                child: SizedBox(
                  width: _canvas,
                  height: _canvas,
                  // BoxFit.fill로 늘려 깔면 이미지 픽셀 좌표가 그대로 정규화 좌표가 된다.
                  // 위 행렬이 같은 좌표계를 쓰므로 늘린 만큼은 되돌아온다.
                  child: _image(
                    context,
                    width: _canvas,
                    height: _canvas,
                    fit: BoxFit.fill,
                    scale: 1 / area.widthFraction,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _image(
    BuildContext context, {
    required double width,
    required double height,
    required BoxFit fit,
    required double scale,
  }) {
    return Image.file(
      file,
      width: width,
      height: height,
      fit: fit,
      filterQuality: FilterQuality.medium,
      // 명함이 사진의 일부만 차지하므로 그 비율만큼 더 크게 디코딩해야 글자가 안 뭉갠다.
      cacheWidth: _decodeWidth(context, width, scale),
      errorBuilder: (context, _, _) => errorBuilder?.call(context) ?? const SizedBox.shrink(),
    );
  }

  /// 화면에 실제로 필요한 만큼만 디코딩한다. 목록 썸네일까지 원본을 통째로 물고 있으면
  /// 이미지 캐시가 금방 터진다.
  static int _decodeWidth(BuildContext context, double displayWidth, double scale) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final needed = displayWidth * scale * dpr;
    // 캐시 항목이 잘게 쪼개지지 않게 256 단위로 올림한다.
    final bucket = (needed / 256).ceil() * 256;
    return bucket.clamp(256, 4096);
  }
}
