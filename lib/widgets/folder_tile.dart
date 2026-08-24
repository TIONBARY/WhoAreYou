import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import 'card_face.dart';

/// 카테고리 화면의 폴더 한 칸.
///
/// 폴더 안에 든 명함 몇 장을 겹쳐 보여준다. 이름이 없는 앱이라 안에 뭐가 들었는지는
/// 결국 사진으로 짐작하게 되고, 그래서 아이콘보다 실물 미리보기가 낫다.
class FolderTile extends StatelessWidget {
  const FolderTile({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final FolderSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = Color(summary.color);

    return Material(
      color: tint.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _cover(tint)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    summary.isUnfiled ? Icons.inbox_rounded : Icons.folder_rounded,
                    size: 16,
                    color: tint,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      summary.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${summary.cardCount}장',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 안에 든 명함을 살짝 어긋나게 겹쳐 쌓는다. 비어 있으면 빈 자리만 표시.
  Widget _cover(Color tint) {
    if (summary.cover.isEmpty) {
      return Center(
        child: Icon(
          Icons.folder_open_rounded,
          size: 30,
          color: tint.withValues(alpha: 0.35),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth * 0.82;
        final height = width / kCardAspectRatio;
        // 뒤에 깔릴 것부터 그린다. 맨 위가 가장 최근 명함이다.
        final layers = summary.cover.take(3).toList().reversed.toList();
        final depth = layers.length - 1;

        return Stack(
          alignment: Alignment.center,
          children: [
            for (var i = 0; i < layers.length; i++)
              Transform.translate(
                offset: Offset((depth - i) * -5.0, (depth - i) * -5.0),
                child: Transform.rotate(
                  angle: (depth - i) * -0.045,
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 8,
                            offset: const Offset(2, 3),
                          ),
                        ],
                      ),
                      child: CardFace(
                        card: layers[i],
                        side: CardSide.front,
                        radius: 7,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 카테고리 화면 맨 끝의 '새 폴더' 칸.
class NewFolderTile extends StatelessWidget {
  const NewFolderTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.colorScheme.outlineVariant, width: 1.2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.create_new_folder_outlined,
                  size: 26, color: theme.colorScheme.outline),
              const SizedBox(height: 8),
              Text(
                '새 폴더',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
