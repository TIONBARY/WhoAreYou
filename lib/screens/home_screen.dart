import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import '../models/business_card.dart';
import '../widgets/card_list_tile.dart';
import 'card_detail_screen.dart';
import 'card_edit_screen.dart';

/// 명함 목록 화면. 검색 / 즐겨찾기 / 태그 필터 / 정렬을 한 화면에서 처리한다.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = CardRepository.instance;
  final _searchController = TextEditingController();

  List<BusinessCard> _cards = [];
  List<String> _tags = [];
  String _query = '';
  bool _favoritesOnly = false;
  String? _tag;
  CardSort _sort = CardSort.recent;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cards = await _repo.fetch(
      query: _query,
      favoritesOnly: _favoritesOnly,
      tag: _tag,
      sort: _sort,
    );
    final tags = await _repo.allTags();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _tags = tags;
      // 태그가 사라졌으면 필터도 풀어준다.
      if (_tag != null && !tags.contains(_tag)) _tag = null;
      _loading = false;
    });
  }

  Future<void> _openDetail(BusinessCard card) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardDetailScreen(cardId: card.id!)),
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
            _searchBar(theme),
            _filterBar(theme),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _cards.isEmpty
                      ? _emptyState(theme)
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _cards.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, i) {
                              final card = _cards[i];
                              return CardListTile(
                                card: card,
                                onTap: () => _openDetail(card),
                                onToggleFavorite: () => _toggleFavorite(card),
                              );
                            },
                          ),
                        ),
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

  Widget _header(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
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
                '명함 ${_cards.length}장',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const Spacer(),
          PopupMenuButton<CardSort>(
            tooltip: '정렬',
            icon: const Icon(Icons.swap_vert_rounded),
            initialValue: _sort,
            onSelected: (value) {
              setState(() => _sort = value);
              _load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: CardSort.recent, child: Text('최근 등록·수정순')),
              PopupMenuItem(value: CardSort.name, child: Text('이름순')),
              PopupMenuItem(value: CardSort.company, child: Text('회사순')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _searchBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: '이름, 회사, 전화번호, 메모 검색',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                    _load();
                  },
                ),
        ),
        onChanged: (value) {
          setState(() => _query = value);
          _load();
        },
      ),
    );
  }

  Widget _filterBar(ThemeData theme) {
    if (_tags.isEmpty && !_favoritesOnly && _cards.isEmpty && _query.isEmpty) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          FilterChip(
            label: const Text('즐겨찾기'),
            avatar: Icon(
              _favoritesOnly ? Icons.star_rounded : Icons.star_border_rounded,
              size: 18,
            ),
            selected: _favoritesOnly,
            onSelected: (v) {
              setState(() => _favoritesOnly = v);
              _load();
            },
          ),
          for (final tag in _tags) ...[
            const SizedBox(width: 8),
            FilterChip(
              label: Text(tag),
              selected: _tag == tag,
              onSelected: (v) {
                setState(() => _tag = v ? tag : null);
                _load();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    final filtered = _query.isNotEmpty || _favoritesOnly || _tag != null;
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
                    filtered ? Icons.search_off_rounded : Icons.badge_outlined,
                    size: 56,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    filtered ? '조건에 맞는 명함이 없습니다' : '등록된 명함이 없습니다',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    filtered
                        ? '검색어나 필터를 바꿔 보세요.'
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
