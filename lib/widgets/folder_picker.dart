import 'package:flutter/material.dart';

import '../data/card_repository.dart';
import '../models/card_folder.dart';
import '../theme/app_theme.dart';

/// 폴더 선택 결과. null을 돌려주면 '취소'라서, '미분류를 골랐다'와 구분하려고 감싼다.
class FolderChoice {
  const FolderChoice(this.folderId);

  /// null이면 미분류.
  final int? folderId;
}

/// 폴더를 만들거나 이름·색을 고치는 다이얼로그. 취소하면 null.
Future<CardFolder?> showFolderDialog(BuildContext context, {CardFolder? initial}) {
  return showDialog<CardFolder>(
    context: context,
    builder: (_) => _FolderDialog(initial: initial),
  );
}

/// 명함을 어느 폴더로 옮길지 고르는 시트. 취소하면 null.
Future<FolderChoice?> showFolderPicker(
  BuildContext context, {
  required int? selectedId,
}) async {
  final folders = await CardRepository.instance.folders();
  if (!context.mounted) return null;

  return showModalBottomSheet<FolderChoice>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text('폴더 선택', style: TextStyle(fontWeight: FontWeight.w700)),
            dense: true,
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                _pickerRow(
                  sheetContext,
                  icon: Icons.inbox_outlined,
                  color: const Color(0xFF64748B),
                  label: '미분류',
                  selected: selectedId == null,
                  value: const FolderChoice(null),
                ),
                for (final folder in folders)
                  _pickerRow(
                    sheetContext,
                    icon: Icons.folder_rounded,
                    color: folder.swatch,
                    label: folder.name,
                    selected: selectedId == folder.id,
                    value: FolderChoice(folder.id),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: const Text('새 폴더 만들기'),
            onTap: () async {
              final created = await showFolderDialog(sheetContext);
              if (created == null || !sheetContext.mounted) return;
              final saved = await CardRepository.instance.saveFolder(created);
              if (!sheetContext.mounted) return;
              Navigator.pop(sheetContext, FolderChoice(saved.id));
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Widget _pickerRow(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String label,
  required bool selected,
  required FolderChoice value,
}) {
  return ListTile(
    leading: Icon(icon, color: color),
    title: Text(label),
    trailing: selected
        ? Icon(Icons.check_rounded, color: Theme.of(context).colorScheme.primary)
        : null,
    onTap: () => Navigator.pop(context, value),
  );
}

class _FolderDialog extends StatefulWidget {
  const _FolderDialog({this.initial});

  final CardFolder? initial;

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initial?.name ?? '');
  late int _color = widget.initial?.color ?? AppTheme.accentPalette.first;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final base = widget.initial;
    Navigator.pop(
      context,
      base == null
          ? CardFolder(name: name, color: _color, createdAt: DateTime.now())
          : base.copyWith(name: name, color: _color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? '새 폴더' : '폴더 수정'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textInputAction: TextInputAction.done,
            maxLength: 20,
            decoration: const InputDecoration(
              labelText: '폴더 이름',
              hintText: '거래처, 협력사, 동창회…',
            ),
            onSubmitted: (_) => _submit(),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AppTheme.accentPalette.map((value) {
              final selected = _color == value;
              return GestureDetector(
                onTap: () => setState(() => _color = value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 30,
                  height: 30,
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
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
        FilledButton(
          onPressed: _name.text.trim().isEmpty ? null : _submit,
          child: Text(widget.initial == null ? '만들기' : '저장'),
        ),
      ],
    );
  }
}
