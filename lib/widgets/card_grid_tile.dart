import 'package:flutter/material.dart';

import '../models/business_card.dart';
import 'card_face.dart';

/// 목록 한 칸. 살짝 기울인 미니 명함 한 장이 전부다.
///
/// 이름이 없으니 사진이 곧 이름이다. 카드를 최대한 크게, 그림자를 줘서
/// 목록에서도 실물 명함을 훑는 느낌이 나게 한다.
class CardGridTile extends StatelessWidget {
  const CardGridTile({
    super.key,
    required this.card,
    required this.onTap,
    this.onToggleFavorite,
  });

  final BusinessCard card;
  final VoidCallback onTap;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
              child: Center(
                child: AspectRatio(
                  aspectRatio: kCardAspectRatio,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..rotateY(-0.26)
                      ..rotateX(0.07),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 14,
                            offset: const Offset(4, 7),
                          ),
                        ],
                      ),
                      child: CardFace(card: card, side: CardSide.front, radius: 9),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: IconButton(
                onPressed: onToggleFavorite,
                tooltip: card.favorite ? '즐겨찾기 해제' : '즐겨찾기',
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(),
                icon: Icon(
                  card.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 20,
                  color: card.favorite ? const Color(0xFFF5A524) : theme.colorScheme.outline,
                ),
              ),
            ),
            // 뒤에도 사진이 있으면 돌려볼 게 있다는 표시.
            if (card.hasBack)
              Positioned(
                left: 12,
                bottom: 8,
                child: Icon(
                  Icons.flip_to_back_rounded,
                  size: 14,
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
