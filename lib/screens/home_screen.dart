import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import '../models/business_card.dart';
import '../widgets/card_grid.dart';
import '../widgets/folder_picker.dart';
import '../widgets/folder_tile.dart';
import 'card_detail_screen.dart';
import 'card_edit_screen.dart';
import 'folder_screen.dart';

/// 보기 방식. 전체를 쭉 늘어놓거나, 만들어 둔 폴더로 나눠 본다.
enum HomeView { all, folders }

/// 명함 목록 화면.
///
/// 명함에 텍스트가 없으니 검색·정렬 기준도 없다. 항상 최근에 손댄 순이고,
/// 대신 폴더로 나눠 담을 수 있다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = CardRepository.instance;

  HomeView _view = HomeView.all;
  List<BusinessCard> _cards = [];
  List<FolderSummary> _folders = [];
  bool _favoritesOnly = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_view == HomeView.all) {
      final cards = await _repo.fetch(favoritesOnly: _favoritesOnly);
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _loading = false;
      });
    } else {
      final folders = await _repo.folderSummaries();
      if (!mounted) return;
      setState(() {
        _folders = folders;
        _loading = false;
      });
    }
  }

  void _switchView(HomeView view) {
    if (view == _view) return;
    setState(() {
      _view = view;
      _loading = true;
    });
    _load();
  }

  Future<void> _openDetail(BusinessCard card) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardDetailScreen(cardId: card.id!)),
    );
    await _load();
  }

  Future<void> _openFolder(FolderSummary summary) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FolderScreen(folder: summary.folder)),
    );
    await _load();
  }

  Future<void> _openNew() async {
    final saved = await Navigator.of(context).push<BusinessCard>(
      MaterialPageRoute(builder: (_) => const CardEditScreen()),
    );
    await _load();
    if (saved != null && mounted) {
      await _openDetail(saved);
    }
  }

  Future<void> _createFolder() async {
    final folder = await showFolderDialog(context);
    if (folder == null) return;
    await _repo.saveFolder(folder);
    await _load();
  }

  Future<void> _toggleFavorite(BusinessCard card) async {
    await _repo.toggleFavorite(card);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _header(theme),
            _viewSwitch(theme),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _view == HomeView.all
                      ? _allView(theme)
                      : _folderView(theme),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNew,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('명함 등록'),
      ),
    );
  }

  Widget _allView(ThemeData theme) {
    if (_cards.isEmpty) return _emptyCards(theme);
    return CardGrid(
      cards: _cards,
      onOpen: _openDetail,
      onToggleFavorite: _toggleFavorite,
      onRefresh: _load,
    );
  }

  Widget _folderView(ThemeData theme) {
    return RefreshIndicator(
      onRefresh: _load,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
        physics: const AlwaysScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.95,
        ),
        // 마지막 한 칸은 늘 '새 폴더'다.
        itemCount: _folders.length + 1,
        itemBuilder: (context, i) {
          if (i == _folders.length) return NewFolderTile(onTap: _createFolder);
          final summary = _folders[i];
          return FolderTile(summary: summary, onTap: () => _openFolder(summary));
        },
      ),
    );
  }

  Widget _header(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    'WAY',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.5,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Who Are You',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                _subtitle(),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const Spacer(),
          // 즐겨찾기 추리기는 전체 보기에서만 의미가 있다.
          if (_view == HomeView.all)
            IconButton(
              tooltip: _favoritesOnly ? '전체 보기' : '즐겨찾기만 보기',
              onPressed: () {
                setState(() => _favoritesOnly = !_favoritesOnly);
                _load();
              },
              icon: Icon(
                _favoritesOnly ? Icons.star_rounded : Icons.star_border_rounded,
                color: _favoritesOnly ? const Color(0xFFF5A524) : null,
              ),
            ),
        ],
      ),
    );
  }

  String _subtitle() {
    if (_view == HomeView.folders) {
      final folders = _folders.where((f) => !f.isUnfiled).length;
      return '폴더 $folders개';
    }
    return _favoritesOnly ? '즐겨찾기 ${_cards.length}장' : '명함 ${_cards.length}장';
  }

  Widget _viewSwitch(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: SegmentedButton<HomeView>(
        segments: const [
          ButtonSegment(
            value: HomeView.all,
            label: Text('전체'),
            icon: Icon(Icons.grid_view_rounded, size: 18),
          ),
          ButtonSegment(
            value: HomeView.folders,
            label: Text('카테고리'),
            icon: Icon(Icons.folder_rounded, size: 18),
          ),
        ],
        selected: {_view},
        showSelectedIcon: false,
        onSelectionChanged: (values) => _switchView(values.first),
      ),
    );
  }

  Widget _emptyCards(ThemeData theme) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _favoritesOnly ? Icons.star_border_rounded : Icons.badge_outlined,
                    size: 56,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _favoritesOnly ? '즐겨찾기한 명함이 없습니다' : '등록된 명함이 없습니다',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _favoritesOnly
                        ? '명함을 열어 별을 눌러 두면 여기 모입니다.'
                        : '아래 버튼으로 명함 앞뒤를 촬영하면\n실제 명함처럼 돌려볼 수 있습니다.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
