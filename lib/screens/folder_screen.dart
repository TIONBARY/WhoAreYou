import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import '../models/business_card.dart';
import '../models/card_folder.dart';
import '../widgets/card_grid.dart';
import '../widgets/folder_picker.dart';
import 'card_detail_screen.dart';

/// 폴더 하나에 담긴 명함들. [folder]가 null이면 미분류 칸이다.
class FolderScreen extends StatefulWidget {
  const FolderScreen({super.key, required this.folder});

  final CardFolder? folder;

  @override
  State<FolderScreen> createState() => _FolderScreenState();
}

class _FolderScreenState extends State<FolderScreen> {
  final _repo = CardRepository.instance;

  late CardFolder? _folder = widget.folder;
  List<BusinessCard> _cards = [];
  bool _loading = true;

  bool get _isUnfiled => _folder == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cards = await _repo.fetch(
      folderId: _folder?.id,
      unfiledOnly: _isUnfiled,
    );
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
    });
  }

  Future<void> _openDetail(BusinessCard card) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardDetailScreen(cardId: card.id!)),
    );
    await _load();
  }

  Future<void> _toggleFavorite(BusinessCard card) async {
    await _repo.toggleFavorite(card);
    await _load();
  }

  Future<void> _rename() async {
    final folder = _folder;
    if (folder == null) return;
    final edited = await showFolderDialog(context, initial: folder);
    if (edited == null) return;
    final saved = await _repo.saveFolder(edited);
    if (!mounted) return;
    setState(() => _folder = saved);
  }

  Future<void> _confirmDelete() async {
    final folder = _folder;
    if (folder == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('폴더 삭제'),
        content: Text(
          '\'${folder.name}\' 폴더를 지울까요?\n'
          '안에 있던 명함 ${_cards.length}장은 지워지지 않고 미분류로 이동합니다.',
        ),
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

    await _repo.deleteFolder(folder.id!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final folder = _folder;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(
              _isUnfiled ? Icons.inbox_rounded : Icons.folder_rounded,
              size: 20,
              color: folder?.swatch ?? theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                folder?.name ?? '미분류',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (!_isUnfiled)
            PopupMenuButton<String>(
              tooltip: '폴더 관리',
              onSelected: (value) {
                if (value == 'rename') _rename();
                if (value == 'delete') _confirmDelete();
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('이름·색 변경')),
                const PopupMenuItem(value: 'delete', child: Text('폴더 삭제')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _cards.isEmpty
              ? _emptyState(theme)
              : CardGrid(
                  cards: _cards,
                  onOpen: _openDetail,
                  onToggleFavorite: _toggleFavorite,
                  onRefresh: _load,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open_rounded, size: 56, color: theme.colorScheme.outlineVariant),
            const SizedBox(height: 16),
            Text('이 폴더에 담긴 명함이 없습니다', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              '명함을 열어 폴더를 바꾸면 여기로 들어옵니다.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
