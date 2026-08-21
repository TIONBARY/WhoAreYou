import 'dart:io';

import 'package:flutter/material.dart';

import '../models/business_card.dart';

/// 명함 규격 90x50mm 비율.
const double kCardAspectRatio = 90 / 50;

enum CardSide { front, back }

/// 명함 한 면. 사진이 있으면 사진을, 없으면 입력값으로 명함을 그려준다.
/// 폰트 크기를 카드 실제 폭에 비례시켜서 썸네일이든 상세 뷰든 같은 그림이 나오게 했다.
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
            return Image.file(
              File(path),
              fit: BoxFit.cover,
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              errorBuilder: (_, _, _) => _Designed(card: card, side: side, scale: scale),
            );
          }
          return _Designed(card: card, side: side, scale: scale);
        },
      ),
    );
  }
}

/// 사진 없이 입력값만으로 그리는 기본 명함 디자인.
class _Designed extends StatelessWidget {
  const _Designed({required this.card, required this.side, required this.scale});

  final BusinessCard card;
  final CardSide side;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return side == CardSide.front ? _buildFront() : _buildBack();
  }

  Widget _buildFront() {
    final accent = card.color;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFF1F3F7)],
        ),
      ),
      child: Row(
        children: [
          Container(width: 8 * scale, color: accent),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20 * scale, 18 * scale, 18 * scale, 16 * scale),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (card.company.trim().isNotEmpty)
                    Text(
                      card.company,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12 * scale,
                        letterSpacing: 1.6 * scale,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  SizedBox(height: 8 * scale),
                  Text(
                    card.displayName.isEmpty ? '이름 없음' : card.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 30 * scale,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8 * scale,
                      color: const Color(0xFF14161A),
                    ),
                  ),
                  if (card.department.trim().isNotEmpty || card.jobTitle.trim().isNotEmpty) ...[
                    SizedBox(height: 5 * scale),
                    Text(
                      [card.department, card.jobTitle]
                          .where((e) => e.trim().isNotEmpty)
                          .join(' / '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13 * scale,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF5B6270),
                      ),
                    ),
                  ],
                  SizedBox(height: 11 * scale),
                  Container(
                    width: 44 * scale,
                    height: 2 * scale,
                    color: accent.withValues(alpha: 0.55),
                  ),
                  SizedBox(height: 11 * scale),
                  ..._contactLines().map(
                    (line) => Padding(
                      padding: EdgeInsets.only(bottom: 3 * scale),
                      child: Row(
                        children: [
                          Icon(line.icon, size: 11 * scale, color: accent.withValues(alpha: 0.8)),
                          SizedBox(width: 6 * scale),
                          Expanded(
                            child: Text(
                              line.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11 * scale,
                                color: const Color(0xFF4A505C),
                                letterSpacing: -0.2 * scale,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 명함 앞면에 넣을 연락처 줄. 자리가 좁아 최대 3줄까지만.
  List<_ContactLine> _contactLines() {
    final lines = <_ContactLine>[];
    if (card.mobile.trim().isNotEmpty) lines.add(_ContactLine(Icons.smartphone, card.mobile));
    if (card.phone.trim().isNotEmpty) lines.add(_ContactLine(Icons.call_outlined, card.phone));
    if (card.email.trim().isNotEmpty) lines.add(_ContactLine(Icons.alternate_email, card.email));
    if (card.website.trim().isNotEmpty) lines.add(_ContactLine(Icons.language, card.website));
    return lines.take(3).toList();
  }

  Widget _buildBack() {
    final accent = card.color;
    final label = card.company.trim().isNotEmpty ? card.company : card.displayName;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent, Color.lerp(accent, Colors.black, 0.42)!],
        ),
      ),
      child: Stack(
        children: [
          // 은은한 대각 광택 띠
          Positioned(
            right: -60 * scale,
            top: -60 * scale,
            child: Transform.rotate(
              angle: 0.6,
              child: Container(
                width: 120 * scale,
                height: 320 * scale,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 46 * scale,
                  height: 46 * scale,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.6),
                      width: 1.4 * scale,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    card.initials,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18 * scale,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(height: 14 * scale),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24 * scale),
                  child: Text(
                    label.isEmpty ? 'WHO ARE YOU' : label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16 * scale,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2 * scale,
                    ),
                  ),
                ),
                if (card.address.trim().isNotEmpty) ...[
                  SizedBox(height: 8 * scale),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 30 * scale),
                    child: Text(
                      card.address,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 10 * scale,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactLine {
  const _ContactLine(this.icon, this.text);
  final IconData icon;
  final String text;
}
