import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/card_repository.dart';
import '../models/back_design.dart';
import '../models/business_card.dart';
import '../models/card_crop.dart';
import '../models/card_folder.dart';
import '../theme/app_theme.dart';
import '../utils/back_designer.dart';
import '../utils/image_store.dart';
import '../widgets/card_3d.dart';
import '../widgets/card_face.dart';
import '../widgets/cropped_photo.dart';
import '../widgets/designed_back.dart';
import '../widgets/folder_picker.dart';
import 'card_crop_screen.dart';

/// 명함 등록/수정 화면.
///
/// 입력하는 건 사진 두 장(앞·뒤)과 카드 색뿐이다. 이름·연락처 같은 텍스트는 받지 않는다.
/// 위쪽 3D 미리보기가 그때그때 바뀌어서 저장 전에 결과를 그대로 볼 수 있다.
class CardEditScreen extends StatefulWidget {
  const CardEditScreen({super.key, this.card});

  /// null이면 신규 등록.
  final BusinessCard? card;

  @override
  State<CardEditScreen> createState() => _CardEditScreenState();
}

class _CardEditScreenState extends State<CardEditScreen> {
  final _repo = CardRepository.instance;
  final _picker = ImagePicker();

  String? _frontPath;
  String? _backPath;
  CardCrop? _frontCrop;
  CardCrop? _backCrop;

  /// 뒷면 사진이 없을 때 대신 그려 줄 뒷면. null이면 카드 색 빈 면이 나온다.
  BackDesign? _backDesign;

  late int _accent;
  late bool _favorite;

  /// 앞면을 읽어 뒷면을 짓는 중.
  bool _designing = false;

  /// 담을 폴더. null이면 미분류.
  int? _folderId;
  List<CardFolder> _folders = [];

  /// 저장이 끝나면 지울 예전 사진(교체·삭제된 것).
  final _pendingDelete = <String>{};

  /// 저장하지 않고 나가면 지울 새 사진.
  final _pendingCleanup = <String>{};

  bool _saving = false;

  bool get _isNew => widget.card?.id == null;

  @override
  void initState() {
    super.initState();
    final card = widget.card;
    _frontPath = card?.frontImagePath;
    _backPath = card?.backImagePath;
    _frontCrop = card?.frontCrop;
    _backCrop = card?.backCrop;
    _backDesign = card?.backDesign;
    _accent = card?.accentColor ?? AppTheme.accentPalette.first;
    _favorite = card?.favorite ?? false;
    _folderId = card?.folderId;
    _loadFolders();
  }

  Future<void> _loadFolders() async {
    final folders = await _repo.folders();
    if (!mounted) return;
    setState(() {
      _folders = folders;
      // 고르고 있던 폴더가 그새 지워졌으면 미분류로 되돌린다.
      if (_folderId != null && !folders.any((f) => f.id == _folderId)) {
        _folderId = null;
      }
    });
  }

  /// 지금 상태로 만든 임시 카드. 미리보기 전용.
  BusinessCard get _preview {
    final base = widget.card ?? BusinessCard.empty();
    return base.copyWith(
      frontImagePath: _frontPath,
      backImagePath: _backPath,
      frontCrop: _frontCrop,
      backCrop: _backCrop,
      clearFront: _frontPath == null,
      clearBack: _backPath == null,
      backDesign: _backDesign,
      clearBackDesign: _backDesign == null,
      accentColor: _accent,
      folderId: _folderId,
      clearFolder: _folderId == null,
      favorite: _favorite,
    );
  }

  Future<void> _pickImage(CardSide side, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;

      // 사진을 보관하기 전에 명함 영역부터 잡는다.
      // 여기서 취소하면 앱 폴더에 아무것도 안 남는다.
      final crop = await _openCropper(picked.path, side, null);
      if (crop == null) return;

      final stored = await ImageStore.persist(
        picked.path,
        suffix: side == CardSide.front ? 'front' : 'back',
      );
      if (!mounted) return;
      setState(() {
        _pendingCleanup.add(stored);
        final old = side == CardSide.front ? _frontPath : _backPath;
        if (old != null && old.isNotEmpty) {
          // 새로 찍기 전 사진은 저장이 확정될 때 지운다.
          if (_pendingCleanup.remove(old)) {
            ImageStore.remove(old);
          } else {
            _pendingDelete.add(old);
          }
        }
        if (side == CardSide.front) {
          _frontPath = stored;
          _frontCrop = crop;
        } else {
          _backPath = stored;
          _backCrop = crop;
        }
      });
    } on Exception catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('사진을 가져오지 못했습니다: $e')));
    }
  }

  /// 명함 영역을 잡는 화면을 띄운다. 취소하면 null.
  Future<CardCrop?> _openCropper(String path, CardSide side, CardCrop? initial) {
    return Navigator.of(context).push<CardCrop>(
      MaterialPageRoute(
        builder: (_) => CardCropScreen(imagePath: path, side: side, initialCrop: initial),
      ),
    );
  }

  /// 이미 넣어 둔 사진의 영역만 다시 잡는다. 사진 파일은 그대로 둔다.
  Future<void> _recrop(CardSide side) async {
    final path = side == CardSide.front ? _frontPath : _backPath;
    if (path == null || path.isEmpty) return;
    final crop = await _openCropper(
      path,
      side,
      side == CardSide.front ? _frontCrop : _backCrop,
    );
    if (crop == null || !mounted) return;
    setState(() {
      if (side == CardSide.front) {
        _frontCrop = crop;
      } else {
        _backCrop = crop;
      }
    });
  }

  void _removeImage(CardSide side) {
    setState(() {
      final path = side == CardSide.front ? _frontPath : _backPath;
      if (path != null && path.isNotEmpty) {
        if (_pendingCleanup.remove(path)) {
          ImageStore.remove(path);
        } else {
          _pendingDelete.add(path);
        }
      }
      if (side == CardSide.front) {
        _frontPath = null;
        _frontCrop = null;
      } else {
        _backPath = null;
        _backCrop = null;
      }
    });
  }

  Future<void> _showImageSheet(CardSide side) async {
    final hasImage = side == CardSide.front ? _frontPath != null : _backPath != null;
    final label = side == CardSide.front ? '앞면' : '뒷면';
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text('$label 사진', style: const TextStyle(fontWeight: FontWeight.w700)),
              dense: true,
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('카메라로 촬영'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickImage(side, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('갤러리에서 선택'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickImage(side, ImageSource.gallery);
              },
            ),
            if (hasImage)
              ListTile(
                leading: const Icon(Icons.crop_rounded),
                title: const Text('명함 영역 다시 잡기'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _recrop(side);
                },
              ),
            // 문자로 받은 명함처럼 앞면만 있는 경우를 위한 길.
            if (side == CardSide.back && _frontPath != null)
              ListTile(
                leading: const Icon(Icons.auto_awesome_outlined),
                title: Text(_backDesign == null ? '앞면으로 뒷면 만들기' : '뒷면 다시 만들기'),
                subtitle: const Text('앞면에서 회사 로고와 상호를 찾아 뒷면을 그립니다'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _designBack();
                },
              ),
            if (side == CardSide.back && _backDesign != null)
              ListTile(
                leading: const Icon(Icons.auto_delete_outlined),
                title: const Text('그려 둔 뒷면 지우기'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _backDesign = null);
                },
              ),
            if (hasImage)
              ListTile(
                leading: Icon(Icons.delete_outline_rounded,
                    color: Theme.of(sheetContext).colorScheme.error),
                title: Text('사진 삭제',
                    style: TextStyle(color: Theme.of(sheetContext).colorScheme.error)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _removeImage(side);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// 앞면을 읽어 뒷면을 짓는다.
  ///
  /// 문자로 받은 명함은 앞면 한 장뿐인 경우가 많은데, 그 앞면에는 대개 회사 로고와
  /// 상호가 같이 찍혀 있다. 그 둘을 떠다 뒷면을 만들면 돌려볼 만한 카드가 된다.
  Future<void> _designBack() async {
    final front = _frontPath;
    if (front == null || _designing) return;

    setState(() => _designing = true);
    BackDesign? made;
    try {
      made = await BackDesigner.fromPhoto(front, _frontCrop);
    } finally {
      if (mounted) setState(() => _designing = false);
    }
    if (!mounted) return;

    if (made == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('앞면에서 회사 로고도 상호도 못 찾았습니다')),
      );
      return;
    }

    final confirmed = await _designSheet(made);
    if (confirmed == null || !mounted) return;
    setState(() => _backDesign = confirmed);
  }

  /// 지어 낸 뒷면을 보여 주고 고치게 한다.
  ///
  /// **회사명은 추측이다.** 사용자 눈을 거치지 않고 카드에 앉히면 엉뚱한 상호가 박힌 채
  /// 돌아다니게 된다. 연락처 등록의 확인 시트와 같은 이유로 여기도 하단 시트다.
  Future<BackDesign?> _designSheet(BackDesign made) async {
    var draft = made;
    final controller = TextEditingController(text: made.company);
    try {
      return await showModalBottomSheet<BackDesign>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  4,
                  24,
                  20 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '앞면을 읽어 이렇게 만들었습니다',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) => AspectRatio(
                          aspectRatio: kCardAspectRatio,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: DesignedBack(
                              card: _preview.copyWith(backDesign: draft),
                              design: draft,
                              scale: constraints.maxWidth / 360.0,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: controller,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: '회사명',
                          hintText: '뒷면에 앉힐 이름',
                        ),
                        onChanged: (value) =>
                            setSheetState(() => draft = draft.copyWith(company: value)),
                      ),
                      if (made.logo != null) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final entry in const {
                              BackLayout.centered: '로고 + 상호',
                              BackLayout.logoOnly: '로고만',
                              BackLayout.nameOnly: '상호만',
                            }.entries)
                              ChoiceChip(
                                label: Text(entry.value),
                                selected: draft.layout == entry.key,
                                onSelected: (_) => setSheetState(
                                  () => draft = draft.copyWith(layout: entry.key),
                                ),
                              ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 12),
                        Text(
                          '로고는 못 찾았습니다. 상호만 앉힙니다.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: theme.colorScheme.outline),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('취소'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: draft.isEmpty
                                  ? null
                                  : () => Navigator.pop(context, draft),
                              child: const Text('이 뒷면 쓰기'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _save() async {
    if (_frontPath == null && _backPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('명함 사진을 한 장 이상 넣어 주세요')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final saved = await _repo.save(_preview);
      for (final path in _pendingDelete) {
        await ImageStore.remove(path);
      }
      _pendingDelete.clear();
      _pendingCleanup.clear();
      if (!mounted) return;
      Navigator.of(context).pop(_isNew ? saved : null);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// 저장 없이 나갈 때 새로 복사해 둔 사진 파일을 치운다.
  Future<void> _cleanupOnLeave() async {
    for (final path in _pendingCleanup) {
      await ImageStore.remove(path);
    }
    _pendingCleanup.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _cleanupOnLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isNew ? '명함 등록' : '명함 수정'),
          actions: [
            IconButton(
              tooltip: _favorite ? '즐겨찾기 해제' : '즐겨찾기',
              onPressed: () => setState(() => _favorite = !_favorite),
              icon: Icon(
                _favorite ? Icons.star_rounded : Icons.star_border_rounded,
                color: _favorite ? const Color(0xFFF5A524) : null,
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            // 넣는 대로 바뀌는 실물 미리보기
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Card3DView(card: _preview),
            ),
            Center(
              child: Text(
                '미리보기 · 드래그해서 돌려보세요',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
              ),
            ),
            const SizedBox(height: 22),
            _sectionTitle(theme, '명함 사진'),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _photoSlot(theme, CardSide.front)),
                const SizedBox(width: 12),
                Expanded(child: _photoSlot(theme, CardSide.back)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '탭해서 촬영하거나 갤러리에서 고르면 명함 영역을 잡는 화면이 열립니다.\n'
              '뒷면 사진이 없으면 앞면의 로고와 상호로 뒷면을 만들어 드립니다.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 26),
            _sectionTitle(theme, '분류'),
            Text(
              '폴더에 담아 두면 카테고리 보기에서 모아 볼 수 있습니다.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 12),
            _folderChips(theme),
            const SizedBox(height: 26),
            _sectionTitle(theme, '카드 색상'),
            Text(
              '사진이 없는 면과 카드 옆면(두께) 색에 쓰입니다.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 12),
            _colorPicker(),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.check_rounded),
            label: Text(_saving ? '저장 중...' : '저장'),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(ThemeData theme, String text) => Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );

  Widget _photoSlot(ThemeData theme, CardSide side) {
    final path = side == CardSide.front ? _frontPath : _backPath;
    final label = side == CardSide.front ? '앞면' : '뒷면';
    final hasPhoto = path != null && path.isNotEmpty && File(path).existsSync();
    // 그려 둔 뒷면도 채워진 슬롯으로 친다. 점선 테두리가 남아 있으면 빈 칸으로 보인다.
    final filled = hasPhoto || (side == CardSide.back && _backDesign != null);

    return GestureDetector(
      onTap: () => _showImageSheet(side),
      child: AspectRatio(
        aspectRatio: kCardAspectRatio,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: filled ? Colors.transparent : theme.colorScheme.outlineVariant,
              width: 1.2,
            ),
          ),
          child: hasPhoto
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CroppedPhoto(
                        file: File(path),
                        crop: side == CardSide.front ? _frontCrop : _backCrop,
                      ),
                    ),
                    Positioned(left: 6, bottom: 6, child: _slotBadge(label)),
                  ],
                )
              : _emptySlot(theme, side, label),
        ),
      ),
    );
  }

  Widget _slotBadge(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
      );

  /// 사진이 없는 슬롯. 뒷면은 그려 둔 뒷면이 있으면 사진 대신 그걸 보여 준다.
  Widget _emptySlot(ThemeData theme, CardSide side, String label) {
    if (side == CardSide.back) {
      if (_designing) {
        return const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      final design = _backDesign;
      if (design != null) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: LayoutBuilder(
                builder: (context, constraints) => DesignedBack(
                  card: _preview,
                  design: design,
                  scale: constraints.maxWidth / 360.0,
                ),
              ),
            ),
            Positioned(left: 6, bottom: 6, child: _slotBadge('자동 뒷면')),
          ],
        );
      }
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo_outlined, color: theme.colorScheme.outline, size: 22),
        const SizedBox(height: 6),
        Text(
          '$label 촬영',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _folderChips(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          avatar: const Icon(Icons.inbox_outlined, size: 18),
          label: const Text('미분류'),
          selected: _folderId == null,
          onSelected: (_) => setState(() => _folderId = null),
        ),
        for (final folder in _folders)
          ChoiceChip(
            avatar: Icon(Icons.folder_rounded, size: 18, color: folder.swatch),
            label: Text(folder.name),
            selected: _folderId == folder.id,
            onSelected: (_) => setState(() => _folderId = folder.id),
          ),
        ActionChip(
          avatar: const Icon(Icons.add_rounded, size: 18),
          label: const Text('새 폴더'),
          onPressed: _createFolder,
        ),
      ],
    );
  }

  Future<void> _createFolder() async {
    final folder = await showFolderDialog(context);
    if (folder == null) return;
    final saved = await _repo.saveFolder(folder);
    if (!mounted) return;
    await _loadFolders();
    if (!mounted) return;
    setState(() => _folderId = saved.id);
  }

  Widget _colorPicker() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: AppTheme.accentPalette.map((value) {
        final selected = _accent == value;
        return GestureDetector(
          onTap: () => setState(() => _accent = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Color(value),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? Colors.white : Colors.transparent,
                width: 3,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Color(value).withValues(alpha: 0.5),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
          ),
        );
      }).toList(),
    );
  }
}
