import 'package:flutter/material.dart';

import '../models/business_card.dart';
import 'card_grid_tile.dart';

/// 명함을 2열로 늘어놓는 격자. 홈과 폴더 화면이 같이 쓴다.
class CardGrid extends StatelessWidget {
  const CardGrid({
    super.key,
    required this.cards,
    required this.onOpen,
    this.onToggleFavorite,
    this.onRefresh,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 96),
  });

  final List<BusinessCard> cards;
  final ValueChanged<BusinessCard> onOpen;
  final ValueChanged<BusinessCard>? onToggleFavorite;
  final Future<void> Function()? onRefresh;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final grid = GridView.builder(
      padding: padding,
      physics: const AlwaysScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.15,
      ),
      itemCount: cards.length,
      itemBuilder: (context, i) {
        final card = cards[i];
        return CardGridTile(
          card: card,
          onTap: () => onOpen(card),
          onToggleFavorite:
              onToggleFavorite == null ? null : () => onToggleFavorite!(card),
        );
      },
    );

    if (onRefresh == null) return grid;
    return RefreshIndicator(onRefresh: onRefresh!, child: grid);
  }
}
