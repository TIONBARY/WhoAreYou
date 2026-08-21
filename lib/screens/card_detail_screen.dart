import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/card_repository.dart';
import '../models/business_card.dart';
import '../utils/image_store.dart';
import '../widgets/card_3d.dart';
import '../widgets/card_face.dart';
import 'card_edit_screen.dart';

/// 명함 상세. 위쪽은 돌려볼 수 있는 3D 명함, 아래쪽은 연락처 정보.
class CardDetailScreen extends StatefulWidget {
  const CardDetailScreen({super.key, required this.cardId});

  final int cardId;

  @override
  State<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends State<CardDetailScreen> {
  final _repo = CardRepository.instance;
  final _viewerKey = GlobalKey<Card3DViewState>();

  BusinessCard? _card;
  CardSide _side = CardSide.front;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final card = await _repo.findById(widget.cardId);
    if (!mounted) return;
    setState(() {
      _card = card;
      _loading = false;
    });
  }

  Future<void> _edit() async {
    final card = _card;
    if (card == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardEditScreen(card: card)),
    );
    await _load();
  }

  Future<void> _toggleFavorite() async {
    final card = _card;
    if (card == null) return;
    await _repo.toggleFavorite(card);
    await _load();
  }

  Future<void> _confirmDelete() async {
    final card = _card;
    if (card == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('명함 삭제'),
        content: Text('${card.displayName} 명함을 삭제할까요?\n촬영한 사진도 함께 지워집니다.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('취소')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await ImageStore.remove(card.frontImagePath);
    await ImageStore.remove(card.backImagePath);
    await _repo.delete(card.id!);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _launch(Uri uri, String failMessage) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failMessage)));
    }
  }

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label 복사했습니다')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final card = _card;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (card == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('명함을 찾을 수 없습니다')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(card.displayName.isEmpty ? '명함' : card.displayName),
        actions: [
          IconButton(
            onPressed: _toggleFavorite,
            tooltip: card.favorite ? '즐겨찾기 해제' : '즐겨찾기',
            icon: Icon(
              card.favorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: card.favorite ? const Color(0xFFF5A524) : null,
            ),
          ),
          IconButton(onPressed: _edit, tooltip: '수정', icon: const Icon(Icons.edit_outlined)),
          IconButton(
            onPressed: _confirmDelete,
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          _viewer(theme, card),
          const SizedBox(height: 22),
          _infoCard(theme, card),
          if (card.tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            _tagsCard(theme, card),
          ],
          if (card.memo.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            _memoCard(theme, card),
          ],
          const SizedBox(height: 16),
          _metaLine(theme, card),
        ],
      ),
    );
  }

  Widget _viewer(ThemeData theme, BusinessCard card) {
    return Column(
      children: [
        // 카드가 기울 때 잘리지 않도록 위아래 여유를 준다.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Card3DView(
            key: _viewerKey,
            card: card,
            introHint: true,
            onSideChanged: (side) => setState(() => _side = side),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _sideDot(theme, '앞면', _side == CardSide.front),
            const SizedBox(width: 10),
            _sideDot(theme, '뒷면', _side == CardSide.back),
            const SizedBox(width: 14),
            TextButton.icon(
              onPressed: () => _viewerKey.currentState?.flip(),
              icon: const Icon(Icons.flip_camera_android_outlined, size: 18),
              label: const Text('뒤집기'),
            ),
          ],
        ),
        Text(
          '드래그하면 명함이 돌아갑니다 · 두 번 탭하면 뒤집힙니다',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
        ),
      ],
    );
  }

  Widget _sideDot(ThemeData theme, String label, bool active) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: active ? theme.colorScheme.primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: active ? theme.colorScheme.primary : theme.colorScheme.outline,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }

  Widget _infoCard(ThemeData theme, BusinessCard card) {
    final rows = <Widget>[];

    void add(IconData icon, String label, String value, {VoidCallback? onTap}) {
      if (value.trim().isEmpty) return;
      if (rows.isNotEmpty) rows.add(const Divider(height: 1, indent: 56));
      rows.add(_InfoRow(
        icon: icon,
        label: label,
        value: value,
        onTap: onTap,
        onLongPress: () => _copy(label, value),
      ));
    }

    add(Icons.business_outlined, '회사', card.company);
    add(Icons.badge_outlined, '직책',
        [card.department, card.jobTitle].where((e) => e.trim().isNotEmpty).join(' / '));
    add(Icons.smartphone, '휴대폰', card.mobile,
        onTap: () => _launch(Uri(scheme: 'tel', path: card.mobile), '전화 앱을 열 수 없습니다'));
    add(Icons.call_outlined, '전화', card.phone,
        onTap: () => _launch(Uri(scheme: 'tel', path: card.phone), '전화 앱을 열 수 없습니다'));
    add(Icons.print_outlined, '팩스', card.fax);
    add(Icons.alternate_email, '이메일', card.email,
        onTap: () => _launch(Uri(scheme: 'mailto', path: card.email), '메일 앱을 열 수 없습니다'));
    add(Icons.language, '웹사이트', card.website, onTap: () {
      final raw = card.website.trim();
      final url = raw.startsWith('http') ? raw : 'https://$raw';
      _launch(Uri.parse(url), '브라우저를 열 수 없습니다');
    });
    add(Icons.location_on_outlined, '주소', card.address,
        onTap: () => _copy('주소', card.address));

    if (rows.isEmpty) {
      return _SectionCard(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            '아직 입력된 연락처 정보가 없습니다.\n오른쪽 위 연필 버튼으로 채워 넣으세요.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ),
      );
    }
    return _SectionCard(child: Column(children: rows));
  }

  Widget _tagsCard(ThemeData theme, BusinessCard card) {
    return _SectionCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: card.tags
              .map((t) => Chip(
                    label: Text(t),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: card.color.withValues(alpha: 0.35)),
                    backgroundColor: card.color.withValues(alpha: 0.10),
                    labelStyle: TextStyle(color: card.color, fontWeight: FontWeight.w600),
                  ))
              .toList(),
        ),
      ),
    );
  }

  Widget _memoCard(ThemeData theme, BusinessCard card) {
    return _SectionCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.sticky_note_2_outlined,
                    size: 16, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text('메모',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(card.memo, style: theme.textTheme.bodyMedium?.copyWith(height: 1.55)),
          ],
        ),
      ),
    );
  }

  Widget _metaLine(ThemeData theme, BusinessCard card) {
    String fmt(DateTime d) =>
        '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
    return Center(
      child: Text(
        '등록 ${fmt(card.createdAt)} · 수정 ${fmt(card.updatedAt)}',
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  Text(value, style: theme.textTheme.bodyLarge),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: theme.colorScheme.outlineVariant),
          ],
        ),
      ),
    );
  }
}
