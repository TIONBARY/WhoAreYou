import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import '../models/business_card.dart';
import '../models/card_folder.dart';
import '../utils/card_reader.dart';
import '../utils/contact_guess.dart';
import '../utils/contact_launcher.dart';
import '../utils/image_store.dart';
import '../widgets/card_3d.dart';
import '../widgets/card_face.dart';
import '../widgets/folder_picker.dart';
import 'card_edit_screen.dart';

/// 명함 상세. 돌려볼 수 있는 3D 명함 한 장이 전부다.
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
  CardFolder? _folder;
  CardSide _side = CardSide.front;
  bool _loading = true;
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final card = await _repo.findById(widget.cardId);
    final folder = card?.folderId == null ? null : await _repo.findFolder(card!.folderId!);
    if (!mounted) return;
    setState(() {
      _card = card;
      _folder = folder;
      _loading = false;
    });
  }

  /// 폴더를 바로 옮긴다. 수정 화면까지 안 들어가도 되게.
  Future<void> _moveFolder() async {
    final card = _card;
    if (card == null) return;
    final choice = await showFolderPicker(context, selectedId: card.folderId);
    if (choice == null) return;
    await _repo.moveToFolder(card.id!, choice.folderId);
    await _load();
  }

  /// 명함 사진에서 이름·번호를 읽어 기기 연락처에 넘긴다.
  Future<void> _saveToContacts() async {
    final card = _card;
    if (card == null || !card.hasPhoto) return;

    setState(() => _reading = true);
    final guess = await CardReader.readCard(card);
    if (!mounted) return;
    setState(() => _reading = false);

    if (guess.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('명함에서 이름과 번호를 못 읽었습니다')),
      );
      return;
    }

    final confirmed = await _confirmSheet(guess);
    if (confirmed != true || !mounted) return;

    final opened = await ContactLauncher.insert(name: guess.name, phone: guess.phone);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('연락처 앱을 열 수 없습니다')),
      );
    }
  }

  /// 읽은 값을 확인받는 안내창.
  ///
  /// 다이얼로그가 아니라 하단 시트인 이유는 **명함을 가리지 않기 위해서다.**
  /// 화면 가운데 뜨면 사진이 덮여서 맞는지 대조할 수가 없다. 낮게 깔아 둘 것.
  Future<bool?> _confirmSheet(ContactGuess guess) {
    final theme = Theme.of(context);
    return showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '명함에서 이렇게 읽었습니다',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Text(
                '${guess.name ?? '이름 못 읽음'}  ·  ${guess.phone ?? '번호 못 읽음'}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                guess.isComplete
                    ? '이대로 연락처에 등록할까요?'
                    : '못 읽은 값은 연락처 화면에서 직접 채우면 됩니다.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetContext, false),
                      child: const Text('취소'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheetContext, true),
                      child: const Text('확인'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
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
        content: const Text('이 명함을 삭제할까요?\n촬영한 사진도 함께 지워집니다.'),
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
        title: const Text('명함'),
        actions: [
          IconButton(
            onPressed: _toggleFavorite,
            tooltip: card.favorite ? '즐겨찾기 해제' : '즐겨찾기',
            icon: Icon(
              card.favorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: card.favorite ? const Color(0xFFF5A524) : null,
            ),
          ),
          IconButton(onPressed: _edit, tooltip: '사진 수정', icon: const Icon(Icons.edit_outlined)),
          IconButton(
            onPressed: _confirmDelete,
            tooltip: '삭제',
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _viewer(theme, card),
                ),
              ),
            ),
            _contactButton(card),
            const SizedBox(height: 12),
            _folderChip(theme),
            const SizedBox(height: 10),
            _metaLine(theme, card),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _viewer(ThemeData theme, BusinessCard card) {
    return Column(
      mainAxisSize: MainAxisSize.min,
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
          textAlign: TextAlign.center,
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

  Widget _contactButton(BusinessCard card) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.tonalIcon(
          onPressed: _reading || !card.hasPhoto ? null : _saveToContacts,
          icon: _reading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.person_add_alt_1_outlined, size: 20),
          label: Text(_reading ? '명함 읽는 중...' : '연락처에 저장'),
        ),
      ),
    );
  }

  /// 지금 담긴 폴더. 눌러서 바로 옮긴다.
  Widget _folderChip(ThemeData theme) {
    final folder = _folder;
    final color = folder?.swatch ?? theme.colorScheme.onSurfaceVariant;
    return Center(
      child: ActionChip(
        avatar: Icon(
          folder == null ? Icons.inbox_outlined : Icons.folder_rounded,
          size: 18,
          color: color,
        ),
        label: Text(folder?.name ?? '미분류'),
        onPressed: _moveFolder,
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
