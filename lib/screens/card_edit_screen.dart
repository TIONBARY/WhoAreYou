import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/card_repository.dart';
import '../models/business_card.dart';
import '../theme/app_theme.dart';
import '../utils/image_store.dart';
import '../widgets/card_3d.dart';
import '../widgets/card_face.dart';

/// 명함 등록/수정 화면.
/// 위쪽 3D 미리보기가 입력하는 대로 즉시 바뀌어서, 저장 전에 결과를 그대로 볼 수 있다.
class CardEditScreen extends StatefulWidget {
  const CardEditScreen({super.key, this.card});

  /// null이면 신규 등록.
  final BusinessCard? card;

  @override
  State<CardEditScreen> createState() => _CardEditScreenState();
}

class _CardEditScreenState extends State<CardEditScreen> {
  final _repo = CardRepository.instance;
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final Map<String, TextEditingController> _fields;
  String? _frontPath;
  String? _backPath;
  late int _accent;
  late bool _favorite;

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
    _fields = {
      for (final key in const [
        'name',
        'company',
        'department',
        'jobTitle',
        'mobile',
        'phone',
        'fax',
        'email',
        'website',
        'address',
        'tags',
        'memo',
      ])
        key: TextEditingController(),
    };
    if (card != null) {
      _fields['name']!.text = card.name;
      _fields['company']!.text = card.company;
      _fields['department']!.text = card.department;
      _fields['jobTitle']!.text = card.jobTitle;
      _fields['mobile']!.text = card.mobile;
      _fields['phone']!.text = card.phone;
      _fields['fax']!.text = card.fax;
      _fields['email']!.text = card.email;
      _fields['website']!.text = card.website;
      _fields['address']!.text = card.address;
      _fields['tags']!.text = card.tags.join(', ');
      _fields['memo']!.text = card.memo;
    }
    _frontPath = card?.frontImagePath;
    _backPath = card?.backImagePath;
    _accent = card?.accentColor ?? AppTheme.accentPalette.first;
    _favorite = card?.favorite ?? false;
  }

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String key) => _fields[key]!.text.trim();

  /// 지금 입력값으로 만든 임시 카드. 미리보기 전용.
  BusinessCard get _preview {
    final base = widget.card ?? BusinessCard.empty();
    return base.copyWith(
      name: _v('name'),
      company: _v('company'),
      department: _v('department'),
      jobTitle: _v('jobTitle'),
      mobile: _v('mobile'),
      phone: _v('phone'),
      fax: _v('fax'),
      email: _v('email'),
      website: _v('website'),
      address: _v('address'),
      memo: _v('memo'),
      tags: _parseTags(),
      accentColor: _accent,
      favorite: _favorite,
      frontImagePath: _frontPath,
      backImagePath: _backPath,
      clearFront: _frontPath == null,
      clearBack: _backPath == null,
    );
  }

  List<String> _parseTags() => _v('tags')
      .split(RegExp(r'[,\s]+'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Future<void> _pickImage(CardSide side, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        imageQuality: 88,
      );
      if (picked == null) return;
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
        } else {
          _backPath = stored;
        }
      });
    } on Exception catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('사진을 가져오지 못했습니다: $e')));
    }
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
      } else {
        _backPath = null;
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

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_v('name').isEmpty && _v('company').isEmpty && _frontPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이름이나 회사, 또는 앞면 사진 중 하나는 있어야 합니다')),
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
        body: Form(
          key: _formKey,
          onChanged: () => setState(() {}),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
            children: [
              // 입력하는 대로 바뀌는 실물 미리보기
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
              const SizedBox(height: 26),
              _sectionTitle(theme, '기본 정보'),
              const SizedBox(height: 10),
              _text('name', '이름', icon: Icons.person_outline),
              _text('company', '회사', icon: Icons.business_outlined),
              Row(
                children: [
                  Expanded(child: _text('department', '부서')),
                  const SizedBox(width: 12),
                  Expanded(child: _text('jobTitle', '직책')),
                ],
              ),
              const SizedBox(height: 16),
              _sectionTitle(theme, '연락처'),
              const SizedBox(height: 10),
              _text('mobile', '휴대폰', icon: Icons.smartphone, keyboard: TextInputType.phone),
              _text('phone', '전화', icon: Icons.call_outlined, keyboard: TextInputType.phone),
              _text('fax', '팩스', icon: Icons.print_outlined, keyboard: TextInputType.phone),
              _text(
                'email',
                '이메일',
                icon: Icons.alternate_email,
                keyboard: TextInputType.emailAddress,
                validator: (value) {
                  final v = (value ?? '').trim();
                  if (v.isEmpty) return null;
                  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)
                      ? null
                      : '이메일 형식이 아닙니다';
                },
              ),
              _text('website', '웹사이트', icon: Icons.language, keyboard: TextInputType.url),
              _text('address', '주소', icon: Icons.location_on_outlined, maxLines: 2),
              const SizedBox(height: 16),
              _sectionTitle(theme, '분류'),
              const SizedBox(height: 10),
              _text('tags', '태그 (쉼표로 구분)', icon: Icons.sell_outlined),
              _text('memo', '메모', icon: Icons.sticky_note_2_outlined, maxLines: 4),
              const SizedBox(height: 18),
              _sectionTitle(theme, '카드 색상'),
              Text(
                '사진이 없을 때 그려지는 명함과 태그 색에 쓰입니다.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
              ),
              const SizedBox(height: 12),
              _colorPicker(),
            ],
          ),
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

    return GestureDetector(
      onTap: () => _showImageSheet(side),
      child: AspectRatio(
        aspectRatio: kCardAspectRatio,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasPhoto ? Colors.transparent : theme.colorScheme.outlineVariant,
              width: 1.2,
            ),
          ),
          child: hasPhoto
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(File(path), fit: BoxFit.cover),
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          label,
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo_outlined,
                        color: theme.colorScheme.outline, size: 22),
                    const SizedBox(height: 6),
                    Text(
                      '$label 촬영',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _text(
    String key,
    String label, {
    IconData? icon,
    TextInputType? keyboard,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _fields[key],
        keyboardType: keyboard,
        maxLines: maxLines,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
        ),
      ),
    );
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
            child: selected
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                : null,
          ),
        );
      }).toList(),
    );
  }
}
